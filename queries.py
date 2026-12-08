"""The 10 complex SQL queries of the project.
Single source of truth: the web app, sql/06_queries.sql and docs/QUERIES.md all come from here
(run  python export_docs.py  after editing)."""

QUERIES = [
 {
  "id": 1, "title": "Overdue equipment",
  "concept": "3-table JOIN, WHERE with DATEDIFF",
  "tables": ["Borrow_Records", "Students", "Equipment"],
  "question": "Which items are overdue, who holds them, and for how many days?",
  "sql": """SELECT br.borrow_id, s.usn, s.name AS student, e.name AS equipment,
       br.quantity, br.due_date,
       DATEDIFF(CURDATE(), br.due_date) AS days_overdue
FROM Borrow_Records br
JOIN Students  s ON s.student_id   = br.student_id
JOIN Equipment e ON e.equipment_id = br.equipment_id
WHERE br.status <> 'RETURNED'
  AND br.due_date < CURDATE()
ORDER BY days_overdue DESC;""",
  "explain": [
   "Borrow_Records is the main table; each row is one borrow.",
   "JOIN Students and JOIN Equipment replace the ids with the student's and item's names.",
   "WHERE keeps only records not yet returned whose due_date is before today.",
   "DATEDIFF(CURDATE(), due_date) counts the days late; ORDER BY shows the worst first."],
 },
 {
  "id": 2, "title": "Frequently borrowed components (Top 5)",
  "concept": "JOIN + GROUP BY + aggregates + LIMIT",
  "tables": ["Equipment", "Borrow_Records"],
  "question": "Which 5 items are borrowed most often?",
  "sql": """SELECT e.equipment_id, e.name,
       COUNT(br.borrow_id) AS times_borrowed,
       SUM(br.quantity)    AS total_units
FROM Equipment e
JOIN Borrow_Records br ON br.equipment_id = e.equipment_id
GROUP BY e.equipment_id, e.name
ORDER BY times_borrowed DESC, total_units DESC
LIMIT 5;""",
  "explain": [
   "JOIN pairs every equipment with each of its borrow records.",
   "GROUP BY collapses those pairs into one row per equipment.",
   "COUNT counts how many borrows; SUM adds up the quantities.",
   "ORDER BY ... DESC with LIMIT 5 keeps the five most popular items."],
 },
 {
  "id": 3, "title": "Damaged equipment and loss value",
  "concept": "3-table JOIN, GROUP BY, computed column",
  "tables": ["Returns", "Borrow_Records", "Equipment"],
  "question": "Which equipment gets damaged, how many units, and what is the loss?",
  "sql": """SELECT e.name AS equipment,
       COUNT(*)                     AS damage_incidents,
       SUM(r.damaged_qty)           AS units_damaged,
       SUM(r.damaged_qty * e.unit_cost) AS loss_value
FROM Returns r
JOIN Borrow_Records br ON br.borrow_id    = r.borrow_id
JOIN Equipment      e  ON e.equipment_id  = br.equipment_id
WHERE r.damaged_qty > 0
GROUP BY e.equipment_id, e.name
ORDER BY loss_value DESC;""",
  "explain": [
   "Returns holds the damaged quantity; Borrow_Records links a return to its equipment.",
   "WHERE damaged_qty > 0 keeps only returns where something broke.",
   "GROUP BY equipment, then COUNT incidents and SUM units.",
   "damaged_qty x unit_cost gives the money lost; biggest loss first."],
 },
 {
  "id": 4, "title": "Lab-wise inventory summary",
  "concept": "JOIN + GROUP BY + HAVING, derived values",
  "tables": ["Labs", "Equipment"],
  "question": "For each lab: total, available, borrowed and damaged units.",
  "sql": """SELECT l.lab_name,
       COUNT(e.equipment_id)  AS item_types,
       SUM(e.total_qty)       AS total_units,
       SUM(e.available_qty)   AS available_units,
       SUM(e.total_qty - e.available_qty - e.damaged_qty) AS borrowed_units,
       SUM(e.damaged_qty)     AS damaged_units
FROM Labs l
JOIN Equipment e ON e.lab_id = l.lab_id
GROUP BY l.lab_id, l.lab_name
HAVING COUNT(e.equipment_id) >= 3
ORDER BY total_units DESC;""",
  "explain": [
   "Every equipment row is joined to its lab.",
   "GROUP BY lab gives one summary row per lab.",
   "borrowed = total - available - damaged (the stock identity the triggers keep true).",
   "HAVING filters groups (not rows): only labs with 3 or more item types."],
 },
 {
  "id": 5, "title": "Students with unpaid fines above Rs.50",
  "concept": "JOIN + WHERE + GROUP BY + HAVING",
  "tables": ["Students", "Fines"],
  "question": "Who owes more than Rs.50 in unpaid fines?",
  "sql": """SELECT s.usn, s.name,
       COUNT(f.fine_id) AS unpaid_fines,
       SUM(f.amount)    AS total_due
FROM Students s
JOIN Fines f ON f.student_id = s.student_id
WHERE f.status = 'UNPAID'
GROUP BY s.student_id, s.usn, s.name
HAVING SUM(f.amount) > 50
ORDER BY total_due DESC;""",
  "explain": [
   "WHERE removes paid fines BEFORE grouping (row filter).",
   "GROUP BY student, SUM adds that student's unpaid amounts.",
   "HAVING SUM(amount) > 50 removes students below the limit AFTER grouping (group filter)."],
 },
 {
  "id": 6, "title": "Students who never borrowed anything",
  "concept": "Correlated subquery with NOT EXISTS",
  "tables": ["Students", "Borrow_Records"],
  "question": "Which registered students have never borrowed equipment?",
  "sql": """SELECT s.usn, s.name, s.department
FROM Students s
WHERE NOT EXISTS (
    SELECT 1
    FROM Borrow_Records br
    WHERE br.student_id = s.student_id
);""",
  "explain": [
   "For each student the inner query looks for at least one borrow record.",
   "It is correlated: br.student_id = s.student_id refers to the outer row.",
   "NOT EXISTS is true only when the inner query finds nothing, i.e. never borrowed."],
 },
 {
  "id": 7, "title": "Items borrowed more than the average item",
  "concept": "Nested subquery inside HAVING (with a derived table)",
  "tables": ["Equipment", "Borrow_Records"],
  "question": "Which items are borrowed more often than the average item?",
  "sql": """SELECT e.name, COUNT(*) AS times_borrowed
FROM Equipment e
JOIN Borrow_Records br ON br.equipment_id = e.equipment_id
GROUP BY e.equipment_id, e.name
HAVING COUNT(*) > (
    SELECT AVG(cnt)
    FROM (SELECT COUNT(*) AS cnt
          FROM Borrow_Records
          GROUP BY equipment_id) AS per_item
)
ORDER BY times_borrowed DESC;""",
  "explain": [
   "Innermost query: number of borrows per equipment (a derived table named per_item).",
   "Middle query: AVG of those counts = the average borrows per item.",
   "Outer query compares each item's count with that average inside HAVING."],
 },
 {
  "id": 8, "title": "Students who returned late",
  "concept": "3-table JOIN comparing two date columns",
  "tables": ["Students", "Borrow_Records", "Returns"],
  "question": "Who returned equipment after the due date, and by how many days?",
  "sql": """SELECT s.usn, s.name, br.borrow_id, br.due_date, r.return_date,
       DATEDIFF(r.return_date, br.due_date) AS days_late
FROM Students s
JOIN Borrow_Records br ON br.student_id = s.student_id
JOIN Returns        r  ON r.borrow_id   = br.borrow_id
WHERE r.return_date > br.due_date
ORDER BY days_late DESC, s.name;""",
  "explain": [
   "Chain of joins: Student -> their borrow -> the return of that borrow.",
   "WHERE compares two columns of different tables: return_date > due_date.",
   "DATEDIFF gives how many days late; the longest delay is listed first."],
 },
 {
  "id": 9, "title": "Low-availability equipment",
  "concept": "3-table JOIN with a calculated percentage in WHERE",
  "tables": ["Equipment", "Categories", "Labs"],
  "question": "Which items have less than 70% of their stock available?",
  "sql": """SELECT e.name, c.category_name, l.lab_name,
       e.available_qty, e.total_qty,
       ROUND(100 * e.available_qty / e.total_qty, 1) AS pct_available
FROM Equipment e
JOIN Categories c ON c.category_id = e.category_id
JOIN Labs       l ON l.lab_id      = e.lab_id
WHERE e.available_qty / e.total_qty < 0.7
ORDER BY pct_available;""",
  "explain": [
   "Equipment is joined to Categories and Labs to show readable names.",
   "available_qty / total_qty is the fraction still on the shelf.",
   "WHERE keeps items below 70%; ROUND formats the percentage; scarcest first."],
 },
 {
  "id": 10, "title": "Students holding items from 2+ labs",
  "concept": "3-table JOIN, COUNT(DISTINCT), HAVING",
  "tables": ["Students", "Borrow_Records", "Equipment"],
  "question": "Which students currently hold equipment from more than one lab?",
  "sql": """SELECT s.usn, s.name,
       COUNT(DISTINCT e.lab_id) AS labs_involved,
       SUM(br.quantity)         AS units_held
FROM Students s
JOIN Borrow_Records br ON br.student_id   = s.student_id
JOIN Equipment      e  ON e.equipment_id  = br.equipment_id
WHERE br.status <> 'RETURNED'
GROUP BY s.student_id, s.usn, s.name
HAVING COUNT(DISTINCT e.lab_id) >= 2;""",
  "explain": [
   "WHERE keeps only items still out (not RETURNED).",
   "Joining to Equipment tells us which lab each item belongs to.",
   "COUNT(DISTINCT lab_id) counts different labs, ignoring repeats.",
   "HAVING >= 2 keeps students who hold items from at least two labs."],
 },
]
