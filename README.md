# LabLend - Laboratory Equipment Borrowing & Inventory System
DBMS Micro Project (ABL-2, 2026-27). Students borrow lab components; the database tracks availability,
returns, damage and penalties. **All business logic lives inside MySQL** (triggers + stored procedures);
the web page only calls them and shows what the database did.

| Requirement in the brief | What we have |
|---|---|
| >= 6 tables | **9** tables: Students, Student_Profile, Labs, Categories, Equipment, Borrow_Records, Returns, Fines, Audit_Log |
| 1:1, 1:N and M:N | 1:1 Students-Student_Profile and Borrow_Records-Returns; 1:N Labs-Equipment, Categories-Equipment, Students-Borrow_Records, Returns-Fines; **M:N Students-Equipment via Borrow_Records** |
| 6-10 complex queries on 2-3 tables | **10** queries (JOIN, GROUP BY/HAVING, NOT EXISTS, nested subquery, derived table) - `docs/QUERIES.md` |
| >= 2 triggers | **9** triggers |
| >= 2 stored procedures | **6** procedures + 1 function + 3 views + 5 indexes |
| Report: ER, schema, normalization to 2NF | `static/er_diagram.png`, `docs/NORMALIZATION.md` |

## 1. Install (once)
1. **MySQL Server 8.x** (+ MySQL Workbench) - remember the root password.
2. **Python 3.10+** (tick "Add to PATH").
3. In a terminal inside this folder: `pip install -r requirements.txt`

## 2. Run
In PowerShell, set the password you chose for the local MySQL `root` account, then run:
```powershell
$env:LABLEND_DB_PASSWORD = "your_actual_mysql_root_password"
python setup_db.py
python app.py
```
Open http://127.0.0.1:5000. The environment variable applies only to this PowerShell
window. `setup_db.py` creates database `lablend` with all tables, triggers, and data;
re-running it resets the database.
Re-run `python setup_db.py` before every presentation so the dates (overdue items) are fresh.

*Prefer Workbench?* Open and run `sql/01_schema.sql` ... `sql/05_sample_data.sql` in order (Workbench understands `DELIMITER`).

## 3. Files
```
sql/01_schema.sql         tables, keys, CHECK constraints
sql/02_views_indexes.sql  3 views, 5 indexes
sql/03_triggers.sql       fn_unpaid_total + 9 triggers
sql/04_procedures.sql     6 stored procedures
sql/05_sample_data.sql    14 students, 22 equipment items, 32 borrows (loaded THROUGH the triggers)
sql/06_queries.sql        the 10 queries (generated)
queries.py                queries + plain-English explanations (shown in the UI)
app.py, app_meta.py       Flask backend
templates/, static/       frontend (HTML/CSS/JS, no build step)
docs/                     QUERIES.md, NORMALIZATION.md, VIVA_NOTES.md, er.mmd
test_api.py               50+ automated checks (python test_api.py; it resets the DB afterwards)
```

## 4. Demo script for the presentation (about 8 minutes)
Keep the **Query Inspector** (right panel) visible the whole time.

1. **Tables tab** -> show `Equipment`: note Arduino `available_qty`.
2. **Operations -> Issue**: Aarav borrows 2 Arduino. Inspector shows the `CALL`, trigger `trg_borrow_validate` passed, `trg_borrow_reduce_stock` fired, and `available_qty` changed. Back on Tables, the number really changed.
3. **Rejection #1**: issue **Sneha Patil** anything -> rejected by `trg_borrow_validate` (BLOCKED), "No table was modified" (ROLLBACK).
4. **Rejection #2**: Oscilloscope, quantity 5 -> insufficient stock.
5. **Return** the overdue Oscilloscope (#21) with *damaged qty 1* -> two fines are auto-created (LATE + DAMAGE Rs.15000), student auto-**BLOCKED** (`trg_fine_block_student`).
6. **Pay fine** the damage fine -> student auto-**UNBLOCKED**.
7. **Add student** -> `Student_Profile` row appears by itself (1:1 trigger).
8. **Queries tab**: run Q1, Q7; tick **EXPLAIN** to show the optimizer plan and index usage.
9. **DB Code tab**: click `trg_borrow_validate` to show the source read live from MySQL.
10. **SQL Console**: answer any "show me..." question live.

## 5. Troubleshooting
* `Access denied` -> set `$env:LABLEND_DB_PASSWORD` to the password for your MySQL
  `root` account in the same PowerShell window where you run the app.
* `Can't connect to MySQL` -> start the MySQL service (Windows: Services -> MySQL80).
* `You do not have the SUPER privilege and binary logging is enabled` -> run setup with the root user, or run `SET GLOBAL log_bin_trust_function_creators = 1;` once in Workbench.
