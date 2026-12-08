"""Plain-English descriptions shown in the Query Inspector and Code tab."""

ACTIONS = {
 "issue": {
  "title": "Issue equipment",
  "routine": "sp_issue_equipment",
  "steps": [
   "START TRANSACTION",
   "INSERT a row into Borrow_Records (borrow_date = today, due_date = today + N days)",
   "BEFORE INSERT trigger trg_borrow_validate: student exists and is ACTIVE, borrow limit not reached, enough stock, due date within the category's maximum",
   "AFTER INSERT trigger trg_borrow_reduce_stock: Equipment.available_qty is reduced",
   "If stock falls to 20% or less, trg_equipment_low_stock writes a warning",
   "COMMIT  (if any trigger rejects, the exit handler does ROLLBACK and nothing is saved)"],
 },
 "return": {
  "title": "Return equipment",
  "routine": "sp_return_equipment",
  "steps": [
   "START TRANSACTION",
   "INSERT a row into Returns (return date defaults to today)",
   "BEFORE INSERT trigger trg_return_validate: borrow exists, not already returned, damaged <= borrowed, date sane",
   "AFTER INSERT trigger trg_return_restock: borrow marked RETURNED, good units go back to available_qty, damaged units go to damaged_qty",
   "AFTER INSERT trigger trg_return_calc_fines: LATE fine (days x category rate) and DAMAGE fine (units x unit cost) are inserted into Fines",
   "AFTER INSERT trigger trg_fine_block_student: if the student's unpaid fines exceed Rs.500, the account is BLOCKED",
   "COMMIT"],
 },
 "pay": {
  "title": "Pay a fine",
  "routine": "sp_pay_fine",
  "steps": [
   "Check the fine exists and is still UNPAID (otherwise SIGNAL an error)",
   "UPDATE Fines SET status = 'PAID'",
   "AFTER UPDATE trigger trg_fine_unblock_student: if unpaid fines are now Rs.500 or less, the student is set back to ACTIVE"],
 },
 "overdue": {
  "title": "Mark overdue",
  "routine": "sp_mark_overdue",
  "steps": [
   "UPDATE Borrow_Records SET status = 'OVERDUE' WHERE status = 'BORROWED' AND due_date < CURDATE()",
   "ROW_COUNT() tells how many rows changed and is returned in the OUT parameter",
   "A line is written to Audit_Log"],
 },
 "student": {
  "title": "Add a student",
  "routine": "trg_student_create_profile",
  "steps": [
   "Plain INSERT into Students (no procedure needed)",
   "AFTER INSERT trigger trg_student_create_profile creates the matching Student_Profile row, keeping the 1:1 relationship intact"],
 },
 "lab_report": {
  "title": "Lab inventory report",
  "routine": "sp_lab_inventory_report",
  "steps": [
   "SELECT with a 3-table JOIN: Labs, Equipment, Categories",
   "WHERE p_lab_id IS NULL OR lab matches (NULL means all labs)",
   "CASE expression labels each item OUT OF STOCK / LOW / OK"],
 },
 "statement": {
  "title": "Student statement",
  "routine": "sp_student_statement",
  "steps": [
   "Result set 1: student, status, limit and unpaid total (uses function fn_unpaid_total)",
   "Result set 2: every item this student still holds, with days left"],
 },
 "query": {"title": "Run query", "routine": "", "steps": []},
 "console": {"title": "SQL console (read-only)", "routine": "", "steps": []},
}

CODE_NOTES = {
 "fn_unpaid_total": "Function: returns a student's total unpaid fines. Reused by the fine triggers and by sp_student_statement.",
 "trg_student_create_profile": "AFTER INSERT on Students: auto-creates the Student_Profile row (keeps 1:1).",
 "trg_borrow_validate": "BEFORE INSERT on Borrow_Records: blocks blocked students, over-limit borrowing, insufficient stock and too-long loans.",
 "trg_borrow_reduce_stock": "AFTER INSERT on Borrow_Records: reduces Equipment.available_qty.",
 "trg_return_validate": "BEFORE INSERT on Returns: rejects double returns and impossible damaged quantities.",
 "trg_return_restock": "AFTER INSERT on Returns: closes the borrow, restocks good units, records damaged units.",
 "trg_return_calc_fines": "AFTER INSERT on Returns: creates the LATE and DAMAGE fines.",
 "trg_fine_block_student": "AFTER INSERT on Fines: blocks the student when unpaid fines exceed Rs.500.",
 "trg_fine_unblock_student": "AFTER UPDATE on Fines: unblocks the student when dues fall to Rs.500 or less.",
 "trg_equipment_low_stock": "AFTER UPDATE on Equipment: logs a warning when stock reaches 20% or less.",
 "sp_issue_equipment": "Procedure: issues equipment inside a transaction; the validation trigger can reject it.",
 "sp_return_equipment": "Procedure: records a return inside a transaction; triggers update stock and fines.",
 "sp_pay_fine": "Procedure: marks a fine paid (and may unblock the student via trigger).",
 "sp_mark_overdue": "Procedure: flags late borrows as OVERDUE and returns how many.",
 "sp_lab_inventory_report": "Procedure: lab-wise stock report with LOW / OUT OF STOCK labels.",
 "sp_student_statement": "Procedure: returns two result sets (dues and items held).",
 "v_active_borrows": "View: all items currently out, with days left.",
 "v_lab_inventory": "View: per-lab totals (total / available / borrowed / damaged).",
 "v_student_dues": "View: each student's unpaid total and account status.",
}
