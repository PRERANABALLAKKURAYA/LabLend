# Viva notes - what every database object does

## Triggers (9)
| Trigger | Fires | Does |
|---|---|---|
| trg_student_create_profile | AFTER INSERT Students | creates the Student_Profile row (keeps 1:1) |
| trg_borrow_validate | BEFORE INSERT Borrow_Records | rejects: unknown/BLOCKED student, borrow limit, insufficient stock, loan longer than category maximum. Uses `SELECT ... FOR UPDATE` to lock the stock row |
| trg_borrow_reduce_stock | AFTER INSERT Borrow_Records | available_qty -= quantity |
| trg_return_validate | BEFORE INSERT Returns | rejects double return, damaged > borrowed, return before borrow |
| trg_return_restock | AFTER INSERT Returns | borrow -> RETURNED; good units back to stock, damaged units to damaged_qty |
| trg_return_calc_fines | AFTER INSERT Returns | LATE fine = days late x fine_per_day; DAMAGE fine = damaged units x unit_cost |
| trg_fine_block_student | AFTER INSERT Fines | unpaid total > Rs.500 -> account BLOCKED |
| trg_fine_unblock_student | AFTER UPDATE Fines | fine paid and unpaid total <= Rs.500 -> ACTIVE again |
| trg_equipment_low_stock | AFTER UPDATE Equipment | stock <= 20% -> warning in Audit_Log |

BEFORE triggers *validate* (they can stop the statement with `SIGNAL`); AFTER triggers *propagate* effects to other tables.

## Procedures / function
* **sp_issue_equipment**, **sp_return_equipment**: wrapped in `START TRANSACTION ... COMMIT`, with an `EXIT HANDLER FOR SQLEXCEPTION` that does `ROLLBACK` and `RESIGNAL` (so a trigger's rejection undoes everything).
* **sp_pay_fine**: checks the fine, marks it PAID (which fires the unblock trigger).
* **sp_mark_overdue** (OUT parameter): flags late borrows OVERDUE.
* **sp_lab_inventory_report** (IN parameter, NULL = all): 3-table JOIN + CASE labels.
* **sp_student_statement**: returns two result sets.
* **fn_unpaid_total**: function used by two triggers and a procedure.

## Likely questions
* **Why triggers instead of doing this in Python?** Rules hold for *every* client (Workbench, another app), not just our website; one place to maintain.
* **What is ACID here?** Atomicity: issue/return run in a transaction, a rejection rolls everything back. Consistency: CHECK constraints + triggers keep `total = available + borrowed + damaged`. Isolation: `FOR UPDATE` row lock stops two students taking the last unit. Durability: InnoDB redo log.
* **How is M:N implemented?** Students and Equipment are M:N; resolved by Borrow_Records with two FKs (plus quantity and dates as relationship attributes).
* **How is 1:1 implemented?** Primary key that is also a foreign key (Student_Profile) or a UNIQUE foreign key (Returns.borrow_id).
* **WHERE vs HAVING?** WHERE filters rows before grouping; HAVING filters groups after aggregation (Q4, Q5, Q7, Q10).
* **Correlated subquery?** Q6 (NOT EXISTS) - the inner query uses the outer row's student_id.
* **What do the indexes do?** `idx_borrow_status_due` speeds up the overdue search; foreign-key columns are indexed automatically by InnoDB. Show with EXPLAIN in the Queries tab.
* **Why ON DELETE CASCADE only on Student_Profile?** A profile has no meaning without its student; history tables (borrows, fines) must never vanish silently.
* **What if two people return the same item?** `UNIQUE(borrow_id)` and trg_return_validate both stop it.
