"""End-to-end test of the API (run after setup_db.py; it resets the DB at the end)."""
import json, subprocess, sys
from app import app
c = app.test_client()
fails = []
def check(name, cond, extra=""):
    print(("PASS " if cond else "FAIL ") + name, extra if not cond else "")
    if not cond: fails.append(name)
def post(path, **j): return c.post(path, json=j).get_json()

# 1 issue ok -> stock reduces, trigger logs
r = post("/api/issue", student_id=13, equipment_id=10, quantity=2, days=7)
check("issue succeeds", r["ok"], r.get("error"))
check("issue inserted Borrow_Records row", any(d["table"]=="Borrow_Records" and d["inserted"] for d in r["diff"]))
eq = [d for d in r["diff"] if d["table"]=="Equipment"][0]["updated"][0]["changes"]["available_qty"]
check("stock 18 -> 16", eq == [18,16], eq)
check("trigger logged", any(t["trigger_name"]=="trg_borrow_reduce_stock" for t in r["triggers"]))
bid = int(r["message"].split("#")[1].split()[0].rstrip("."))

# 2 rejections by trg_borrow_validate
r = post("/api/issue", student_id=14, equipment_id=6, quantity=5, days=3)
check("insufficient stock rejected", (not r["ok"]) and "insufficient stock" in r["error"], r)
check("rejection leaves no diff", r["diff"] == [])
r = post("/api/issue", student_id=6, equipment_id=3, quantity=1, days=3)
check("blocked student rejected", (not r["ok"]) and "BLOCKED" in r["error"], r)
r = post("/api/issue", student_id=14, equipment_id=4, quantity=1, days=9)
check("too many days rejected", (not r["ok"]) and "max days" in r["error"], r)
r = post("/api/issue", student_id=99, equipment_id=4, quantity=1, days=3)
check("unknown student rejected", (not r["ok"]) and "does not exist" in r["error"], r)
# limit: student 14 default limit 3
for i in range(3): post("/api/issue", student_id=14, equipment_id=19, quantity=1, days=3)
r = post("/api/issue", student_id=14, equipment_id=19, quantity=1, days=3)
check("borrow limit rejected", (not r["ok"]) and "limit" in r["error"], r)

# 3 return late + damaged -> 2 fines, restock
r = post("/api/return", borrow_id=21, damaged_qty=1, remarks="probe broken")   # oscilloscope, 4 days overdue, cost 15000
check("return ok", r["ok"], r.get("error"))
fines = [d for d in r["diff"] if d["table"]=="Fines"][0]["inserted"]
check("two fines created", sorted(f["fine_type"] for f in fines)==["DAMAGE","LATE"], fines)
check("late fine = 4 days x 25", any(f["fine_type"]=="LATE" and f["amount"]==100 for f in fines))
check("damage fine = 15000", any(f["fine_type"]=="DAMAGE" and f["amount"]==15000 for f in fines))
prof = [d for d in r["diff"] if d["table"]=="Student_Profile"]
check("student 2 auto-blocked", prof and prof[0]["updated"][0]["changes"]["account_status"]==["ACTIVE","BLOCKED"])
check("double return rejected", not post("/api/return", borrow_id=21, damaged_qty=0)["ok"])
check("damaged > borrowed rejected", "exceed" in post("/api/return", borrow_id=bid, damaged_qty=9).get("error",""))
check("bad date rejected", not post("/api/return", borrow_id=bid, damaged_qty=0, return_date="12/05/2026")["ok"])

# 4 pay -> unblock
fid = max(f["fine_id"] for f in fines if f["fine_type"]=="DAMAGE")
r = post("/api/pay", fine_id=fid)
check("pay ok + unblock trigger", r["ok"] and any(t["trigger_name"]=="trg_fine_unblock_student" for t in r["triggers"]), r)
check("pay twice rejected", not post("/api/pay", fine_id=fid)["ok"])

# 5 low stock trigger: oscilloscope total 3 (one damaged now). issue 2 -> available 0
r = post("/api/issue", student_id=13, equipment_id=6, quantity=2, days=3)
check("low stock warning", any(t["trigger_name"]=="trg_equipment_low_stock" for t in r["triggers"]), r)

# 6 mark overdue, add student, reports, queries, console
check("mark overdue", post("/api/overdue")["ok"])
r = post("/api/student", usn="1SI23CS099", name="Test User", email="t@x.in", department="CSE", semester=5)
check("add student auto profile", r["ok"] and any(d["table"]=="Student_Profile" and d["inserted"] for d in r["diff"]), r)
check("duplicate student rejected", not post("/api/student", usn="1SI23CS099", name="T", email="t2@x.in", department="CSE")["ok"])
r = post("/api/lab_report", lab_id="all"); check("lab report rows", r["ok"] and len(r["results"][0]["rows"])>10)
r = post("/api/statement", student_id=2); check("statement 2 result sets", r["ok"] and len(r["results"])==2)
for q in range(1,11):
    r = post(f"/api/query/{q}", explain=True)
    check(f"query {q} runs with EXPLAIN", r["ok"] and r["explain"]["rows"], r.get("error"))
# content checks (not just ok=True): rows must hold real values, not column names
r1=post("/api/query/1"); row=r1["results"][0]["rows"][0]
check("Q1 row has real values", isinstance(row["days_overdue"], int) and row["days_overdue"]>0, row)
check("Q1 sorted worst first", [x["days_overdue"] for x in r1["results"][0]["rows"]]==sorted([x["days_overdue"] for x in r1["results"][0]["rows"]], reverse=True))
rq=post("/api/query/2", explain=True); check("Q2 top-5 are 5 named items", len(rq["results"][0]["rows"])==5 and all(isinstance(x["name"],str) and x["name"]!="name" for x in rq["results"][0]["rows"]))
check("EXPLAIN rows are real", rq["explain"]["rows"][0]["select_type"] not in (None,"select_type"), rq["explain"]["rows"][0])
check("Q6 lists the brand-new student only (13/14 borrowed earlier in this test)", {x["usn"] for x in post("/api/query/6")["results"][0]["rows"]} == {"1SI23CS099"})
lr=post("/api/lab_report", lab_id="all")["results"][0]["rows"][0]; check("lab report row is a dict of values", lr["stock_status"] in ("OK","LOW","OUT OF STOCK"), lr)
st=post("/api/statement", student_id=2)["results"]; check("statement values", st[0]["rows"][0]["usn"]=="1SI23CS002", st[0])
check("console select ok", post("/api/console", sql="SELECT COUNT(*) AS n FROM Students")["ok"])
check("console blocks DELETE", not post("/api/console", sql="DELETE FROM Students")["ok"])
check("console blocks multi-statement", not post("/api/console", sql="SELECT 1; DROP TABLE Fines")["ok"])
# 7 misc endpoints
check("state", c.get("/api/state").get_json()["stats"]["students"]>=14)
check("code list >= 19", len(c.get("/api/code").get_json())>=19)
check("source trigger", "CREATE" in c.get("/api/source/trigger/trg_borrow_validate").get_json()["source"].upper())
check("source procedure", "CREATE" in c.get("/api/source/procedure/sp_issue_equipment").get_json()["source"].upper())
check("source view", "SELECT" in c.get("/api/source/view/v_lab_inventory").get_json()["source"].upper())
check("table endpoint", len(c.get("/api/table/Equipment").get_json()["rows"])==22)
check("table whitelist", c.get("/api/table/mysql.user").status_code==404)
check("schema", len(c.get("/api/schema").get_json()["fks"])==8)
print("\n", "ALL PASSED" if not fails else f"{len(fails)} FAILED: {fails}")
subprocess.run([sys.executable, "setup_db.py"], capture_output=True)   # reset DB
sys.exit(1 if fails else 0)
