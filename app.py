"""LabLend web app: a thin Flask layer over MySQL.
Every button calls a stored procedure / query in the database; the response also carries
the exact SQL, the triggers that fired (from Audit_Log) and a before/after diff of the tables."""
import datetime
import decimal
import re

import mysql.connector
from flask import Flask, jsonify, render_template, request
from flask.json.provider import DefaultJSONProvider

import config
from app_meta import ACTIONS, CODE_NOTES
from queries import QUERIES


class Provider(DefaultJSONProvider):
    @staticmethod
    def default(o):
        if isinstance(o, decimal.Decimal):
            return float(o)
        if isinstance(o, (datetime.date, datetime.datetime)):
            return o.isoformat(sep=" ") if isinstance(o, datetime.datetime) else o.isoformat()
        if isinstance(o, datetime.timedelta):
            return str(o)
        return DefaultJSONProvider.default(o)


app = Flask(__name__)
app.json = Provider(app)

TABLES = ["Students", "Student_Profile", "Labs", "Categories", "Equipment",
          "Borrow_Records", "Returns", "Fines", "Audit_Log"]
PK = {"Students": "student_id", "Student_Profile": "student_id", "Labs": "lab_id",
      "Categories": "category_id", "Equipment": "equipment_id", "Borrow_Records": "borrow_id",
      "Returns": "return_id", "Fines": "fine_id", "Audit_Log": "log_id"}
DIFF_TABLES = ["Students", "Student_Profile", "Equipment", "Borrow_Records", "Returns", "Fines"]


def conn():
    return mysql.connector.connect(host=config.DB_HOST, port=config.DB_PORT, user=config.DB_USER,
                                   password=config.DB_PASSWORD, database=config.DB_NAME, autocommit=True)


def fetch(cur, sql, params=None):
    cur.execute(sql, params or ())
    return cur.fetchall()


def snapshot(cur):
    return {t: {r[PK[t]]: r for r in fetch(cur, f"SELECT * FROM {t}")} for t in DIFF_TABLES}


def diff(before, after):
    out = []
    for t in DIFF_TABLES:
        b, a = before[t], after[t]
        ins = [a[k] for k in a if k not in b]
        upd = []
        for k in a:
            if k in b and a[k] != b[k]:
                ch = {c: [b[k][c], a[k][c]] for c in a[k] if a[k][c] != b[k][c]}
                upd.append({"id": k, "changes": ch})
        if ins or upd:
            out.append({"table": t, "pk": PK[t], "inserted": ins, "updated": upd})
    return out


def rs_to_dicts(cur):
    sets = []
    for res in cur.stored_results():
        cols = res.column_names
        rows = res.fetchall()
        rows = [r if isinstance(r, dict) else dict(zip(cols, r)) for r in rows]   # dict or tuple cursor
        sets.append({"columns": list(cols), "rows": rows})
    return sets


def run_action(kind, sql_text, work, title=None, steps=None):
    """Run `work(cur)` and wrap the outcome with SQL text, steps, trigger log and a table diff."""
    c = conn()
    cur = c.cursor(dictionary=True)
    before = snapshot(cur)
    last = fetch(cur, "SELECT COALESCE(MAX(log_id),0) AS m FROM Audit_Log")[0]["m"]
    meta = ACTIONS[kind]
    resp = {"ok": True, "title": title or meta["title"], "routine": meta["routine"],
            "sql": sql_text, "steps": steps if steps is not None else meta["steps"]}
    try:
        resp.update(work(cur) or {})
    except mysql.connector.Error as e:
        resp.update(ok=False, error=e.msg, errno=e.errno)
    resp["diff"] = diff(before, snapshot(cur))
    resp["triggers"] = fetch(cur, "SELECT * FROM Audit_Log WHERE log_id > %s ORDER BY log_id", (last,))
    c.close()
    return resp


def call_out(cur, call_sql, params, out_var):
    """Run CALL ... @out_var and read the OUT parameter back with SELECT (same SQL the UI displays)."""
    cur.execute(call_sql, params)
    while cur.nextset():
        pass
    cur.execute(f"SELECT {out_var} AS v")
    return cur.fetchone()["v"]


def sql_str(v):
    if v is None or v == "":
        return "NULL"
    if isinstance(v, (int, float)):
        return str(v)
    return "'" + str(v).replace("'", "''") + "'"


def to_int(v, name):
    try:
        return int(v)
    except (TypeError, ValueError):
        raise ValueError(f"{name} must be a number")


@app.errorhandler(ValueError)
def bad_input(e):
    return jsonify(ok=False, error=str(e), title="Invalid input", sql="", steps=[], diff=[], triggers=[]), 200


@app.route("/")
def index():
    return render_template("index.html")


# ------------------------------------------------------------------ state for dropdowns
@app.get("/api/state")
def state():
    c = conn()
    cur = c.cursor(dictionary=True)
    d = {
      "students": fetch(cur, """SELECT s.student_id, s.usn, s.name, p.account_status, p.borrow_limit,
            (SELECT COUNT(*) FROM Borrow_Records b WHERE b.student_id=s.student_id AND b.status<>'RETURNED') AS holding
            FROM Students s JOIN Student_Profile p ON p.student_id=s.student_id ORDER BY s.student_id"""),
      "equipment": fetch(cur, "SELECT equipment_id, name, available_qty, total_qty FROM Equipment ORDER BY name"),
      "active": fetch(cur, """SELECT br.borrow_id, s.name AS student, e.name AS equipment, br.quantity,
            br.due_date, br.status, DATEDIFF(CURDATE(), br.due_date) AS days_over
            FROM Borrow_Records br JOIN Students s ON s.student_id=br.student_id
            JOIN Equipment e ON e.equipment_id=br.equipment_id
            WHERE br.status<>'RETURNED' ORDER BY br.due_date"""),
      "fines": fetch(cur, """SELECT f.fine_id, s.name AS student, f.fine_type, f.amount
            FROM Fines f JOIN Students s ON s.student_id=f.student_id
            WHERE f.status='UNPAID' ORDER BY f.fine_id"""),
      "labs": fetch(cur, "SELECT lab_id, lab_name FROM Labs ORDER BY lab_id"),
    }
    d["stats"] = fetch(cur, """SELECT
        (SELECT COUNT(*) FROM Borrow_Records WHERE status<>'RETURNED') AS active_borrows,
        (SELECT COUNT(*) FROM Borrow_Records WHERE status<>'RETURNED' AND due_date<CURDATE()) AS overdue,
        (SELECT COALESCE(SUM(amount),0) FROM Fines WHERE status='UNPAID') AS unpaid_total,
        (SELECT COUNT(*) FROM Student_Profile WHERE account_status='BLOCKED') AS blocked,
        (SELECT COUNT(*) FROM Equipment WHERE available_qty<=0.2*total_qty) AS low_stock,
        (SELECT COUNT(*) FROM Students) AS students""")[0]
    c.close()
    return jsonify(d)


# ------------------------------------------------------------------ actions (stored procedures)
@app.post("/api/issue")
def issue():
    j = request.get_json()
    s, e, q, d = (to_int(j.get(k), k) for k in ("student_id", "equipment_id", "quantity", "days"))
    text = f"CALL sp_issue_equipment({s}, {e}, {q}, {d}, @new_borrow_id);\nSELECT @new_borrow_id;"

    def work(cur):
        new_id = call_out(cur, "CALL sp_issue_equipment(%s, %s, %s, %s, @new_borrow_id)",
                          (s, e, q, d), "@new_borrow_id")
        return {"message": f"Borrow record #{new_id} created."}
    return jsonify(run_action("issue", text, work))


@app.post("/api/return")
def do_return():
    j = request.get_json()
    b, dmg = to_int(j.get("borrow_id"), "borrow_id"), to_int(j.get("damaged_qty") or 0, "damaged_qty")
    remarks = (j.get("remarks") or "").strip()[:100] or None
    rdate = (j.get("return_date") or "").strip() or None
    if rdate and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", rdate):
        raise ValueError("return date must look like YYYY-MM-DD")
    text = f"CALL sp_return_equipment({b}, {dmg}, {sql_str(remarks)}, {sql_str(rdate)});"

    def work(cur):
        cur.callproc("sp_return_equipment", (b, dmg, remarks, rdate))
        return {"message": f"Borrow #{b} returned."}
    return jsonify(run_action("return", text, work))


@app.post("/api/pay")
def pay():
    f = to_int(request.get_json().get("fine_id"), "fine_id")

    def work(cur):
        cur.callproc("sp_pay_fine", (f,))
        return {"message": f"Fine #{f} paid."}
    return jsonify(run_action("pay", f"CALL sp_pay_fine({f});", work))


@app.post("/api/overdue")
def overdue():
    def work(cur):
        n = call_out(cur, "CALL sp_mark_overdue(@n)", (), "@n")
        return {"message": f"{n} record(s) marked OVERDUE."}
    return jsonify(run_action("overdue", "CALL sp_mark_overdue(@n);\nSELECT @n;", work))


@app.post("/api/student")
def add_student():
    j = request.get_json()
    vals = [(j.get(k) or "").strip() for k in ("usn", "name", "email", "department")]
    if not all(vals):
        raise ValueError("USN, name, email and department are required")
    sem = to_int(j.get("semester") or 5, "semester")
    text = ("INSERT INTO Students (usn, name, email, department, semester)\n"
            f"VALUES ({', '.join(sql_str(v) for v in vals)}, {sem});")

    def work(cur):
        cur.execute("INSERT INTO Students (usn, name, email, department, semester) VALUES (%s,%s,%s,%s,%s)",
                    (*vals, sem))
        return {"message": f"Student {vals[1]} added."}
    return jsonify(run_action("student", text, work))


@app.post("/api/lab_report")
def lab_report():
    lab = request.get_json().get("lab_id")
    lab = None if lab in (None, "", "all") else to_int(lab, "lab_id")

    def work(cur):
        cur.callproc("sp_lab_inventory_report", (lab,))
        return {"results": rs_to_dicts(cur), "message": "Read-only report."}
    return jsonify(run_action("lab_report", f"CALL sp_lab_inventory_report({sql_str(lab)});", work))


@app.post("/api/statement")
def statement():
    s = to_int(request.get_json().get("student_id"), "student_id")

    def work(cur):
        cur.callproc("sp_student_statement", (s,))
        return {"results": rs_to_dicts(cur), "message": "Read-only report."}
    return jsonify(run_action("statement", f"CALL sp_student_statement({s});", work))


# ------------------------------------------------------------------ queries / tables / code
def result_payload(cur, sql, explain):
    """cur is a dictionary cursor, so rows already come back as dicts."""
    cur.execute(sql)
    cols = [d[0] for d in cur.description]
    rows = cur.fetchmany(500)
    cur.fetchall()
    out = {"results": [{"columns": cols, "rows": rows}], "message": f"{len(rows)} row(s)."}
    if explain:
        cur.execute("EXPLAIN " + sql)
        ec = [d[0] for d in cur.description]
        out["explain"] = {"columns": ec, "rows": cur.fetchall()}
    return out


@app.get("/api/queries")
def queries():
    return jsonify(QUERIES)


@app.post("/api/query/<int:qid>")
def run_query(qid):
    q = next((x for x in QUERIES if x["id"] == qid), None)
    if not q:
        return jsonify(ok=False, error="No such query"), 404
    explain = bool(request.get_json(silent=True, force=True).get("explain"))
    resp = run_action("query", q["sql"], lambda cur: result_payload(cur, q["sql"], explain),
                      title=f"Query {qid}: {q['title']}", steps=q["explain"])
    return jsonify(resp)


READONLY = re.compile(r"^\s*(select|show|describe|desc|explain|with)\b", re.I)


@app.post("/api/console")
def console():
    sql = (request.get_json().get("sql") or "").strip().rstrip(";").strip()
    if not sql or ";" in sql or not READONLY.match(sql):
        return jsonify(ok=False, title="SQL console (read-only)", sql=sql, steps=[], diff=[], triggers=[],
                       error="Only a single SELECT / SHOW / DESCRIBE / EXPLAIN statement is allowed here."), 200
    return jsonify(run_action("console", sql + ";", lambda cur: result_payload(cur, sql, False)))


@app.get("/api/table/<name>")
def table(name):
    if name not in TABLES:
        return jsonify(error="unknown table"), 404
    c = conn()
    cur = c.cursor()
    order = PK[name] + (" DESC" if name == "Audit_Log" else "")
    cur.execute(f"SELECT * FROM {name} ORDER BY {order} LIMIT 500")
    cols = [d[0] for d in cur.description]
    rows = [dict(zip(cols, r)) for r in cur.fetchall()]
    c.close()
    return jsonify({"columns": cols, "rows": rows})


@app.get("/api/code")
def code_list():
    c = conn()
    cur = c.cursor(dictionary=True)
    items = []
    for r in fetch(cur, """SELECT TRIGGER_NAME AS name, EVENT_OBJECT_TABLE AS tbl,
                 ACTION_TIMING AS timing, EVENT_MANIPULATION AS ev
                 FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA=DATABASE() ORDER BY name"""):
        items.append({"type": "trigger", "name": r["name"], "info": f"{r['timing']} {r['ev']} ON {r['tbl']}"})
    for r in fetch(cur, """SELECT ROUTINE_NAME AS name, ROUTINE_TYPE AS t FROM information_schema.ROUTINES
                 WHERE ROUTINE_SCHEMA=DATABASE() ORDER BY t DESC, name"""):
        items.append({"type": r["t"].lower(), "name": r["name"], "info": r["t"]})
    for r in fetch(cur, """SELECT TABLE_NAME AS name FROM information_schema.VIEWS
                 WHERE TABLE_SCHEMA=DATABASE() ORDER BY name"""):
        items.append({"type": "view", "name": r["name"], "info": "VIEW"})
    for it in items:
        it["note"] = CODE_NOTES.get(it["name"], "")
    c.close()
    return jsonify(items)


@app.get("/api/source/<kind>/<name>")
def source(kind, name):
    idx = {"trigger": 2, "procedure": 2, "function": 2, "view": 1}
    if kind not in idx or not re.fullmatch(r"[A-Za-z0-9_]+", name):
        return jsonify(error="bad request"), 400
    c = conn()
    cur = c.cursor()
    cur.execute(f"SHOW CREATE {kind.upper()} {name}")
    row = cur.fetchone()
    c.close()
    return jsonify({"name": name, "source": row[idx[kind]] if row else ""})


@app.get("/api/schema")
def schema():
    c = conn()
    cur = c.cursor(dictionary=True)
    cols = fetch(cur, """SELECT TABLE_NAME AS t, COLUMN_NAME AS c, COLUMN_TYPE AS ty, COLUMN_KEY AS k
                FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN
                (SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_TYPE='BASE TABLE')
                ORDER BY TABLE_NAME, ORDINAL_POSITION""")
    fks = fetch(cur, """SELECT TABLE_NAME AS t, COLUMN_NAME AS c, REFERENCED_TABLE_NAME AS rt, REFERENCED_COLUMN_NAME AS rc
                FROM information_schema.KEY_COLUMN_USAGE
                WHERE TABLE_SCHEMA=DATABASE() AND REFERENCED_TABLE_NAME IS NOT NULL""")
    c.close()
    return jsonify({"columns": cols, "fks": fks})


if __name__ == "__main__":
    print("LabLend running at http://127.0.0.1:5000")
    app.run(debug=False, port=5000)
