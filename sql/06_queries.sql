-- =====================================================================
--  The 10 complex queries (generated from queries.py)
-- =====================================================================
USE lablend;

-- Q1. Overdue equipment  [3-table JOIN, WHERE with DATEDIFF]
-- Which items are overdue, who holds them, and for how many days?
SELECT br.borrow_id, s.usn, s.name AS student, e.name AS equipment,
       br.quantity, br.due_date,
       DATEDIFF(CURDATE(), br.due_date) AS days_overdue
FROM Borrow_Records br
JOIN Students  s ON s.student_id   = br.student_id
JOIN Equipment e ON e.equipment_id = br.equipment_id
WHERE br.status <> 'RETURNED'
  AND br.due_date < CURDATE()
ORDER BY days_overdue DESC;

-- Q2. Frequently borrowed components (Top 5)  [JOIN + GROUP BY + aggregates + LIMIT]
-- Which 5 items are borrowed most often?
SELECT e.equipment_id, e.name,
       COUNT(br.borrow_id) AS times_borrowed,
       SUM(br.quantity)    AS total_units
FROM Equipment e
JOIN Borrow_Records br ON br.equipment_id = e.equipment_id
GROUP BY e.equipment_id, e.name
ORDER BY times_borrowed DESC, total_units DESC
LIMIT 5;

-- Q3. Damaged equipment and loss value  [3-table JOIN, GROUP BY, computed column]
-- Which equipment gets damaged, how many units, and what is the loss?
SELECT e.name AS equipment,
       COUNT(*)                     AS damage_incidents,
       SUM(r.damaged_qty)           AS units_damaged,
       SUM(r.damaged_qty * e.unit_cost) AS loss_value
FROM Returns r
JOIN Borrow_Records br ON br.borrow_id    = r.borrow_id
JOIN Equipment      e  ON e.equipment_id  = br.equipment_id
WHERE r.damaged_qty > 0
GROUP BY e.equipment_id, e.name
ORDER BY loss_value DESC;

-- Q4. Lab-wise inventory summary  [JOIN + GROUP BY + HAVING, derived values]
-- For each lab: total, available, borrowed and damaged units.
SELECT l.lab_name,
       COUNT(e.equipment_id)  AS item_types,
       SUM(e.total_qty)       AS total_units,
       SUM(e.available_qty)   AS available_units,
       SUM(e.total_qty - e.available_qty - e.damaged_qty) AS borrowed_units,
       SUM(e.damaged_qty)     AS damaged_units
FROM Labs l
JOIN Equipment e ON e.lab_id = l.lab_id
GROUP BY l.lab_id, l.lab_name
HAVING COUNT(e.equipment_id) >= 3
ORDER BY total_units DESC;

-- Q5. Students with unpaid fines above Rs.50  [JOIN + WHERE + GROUP BY + HAVING]
-- Who owes more than Rs.50 in unpaid fines?
SELECT s.usn, s.name,
       COUNT(f.fine_id) AS unpaid_fines,
       SUM(f.amount)    AS total_due
FROM Students s
JOIN Fines f ON f.student_id = s.student_id
WHERE f.status = 'UNPAID'
GROUP BY s.student_id, s.usn, s.name
HAVING SUM(f.amount) > 50
ORDER BY total_due DESC;

-- Q6. Students who never borrowed anything  [Correlated subquery with NOT EXISTS]
-- Which registered students have never borrowed equipment?
SELECT s.usn, s.name, s.department
FROM Students s
WHERE NOT EXISTS (
    SELECT 1
    FROM Borrow_Records br
    WHERE br.student_id = s.student_id
);

-- Q7. Items borrowed more than the average item  [Nested subquery inside HAVING (with a derived table)]
-- Which items are borrowed more often than the average item?
SELECT e.name, COUNT(*) AS times_borrowed
FROM Equipment e
JOIN Borrow_Records br ON br.equipment_id = e.equipment_id
GROUP BY e.equipment_id, e.name
HAVING COUNT(*) > (
    SELECT AVG(cnt)
    FROM (SELECT COUNT(*) AS cnt
          FROM Borrow_Records
          GROUP BY equipment_id) AS per_item
)
ORDER BY times_borrowed DESC;

-- Q8. Students who returned late  [3-table JOIN comparing two date columns]
-- Who returned equipment after the due date, and by how many days?
SELECT s.usn, s.name, br.borrow_id, br.due_date, r.return_date,
       DATEDIFF(r.return_date, br.due_date) AS days_late
FROM Students s
JOIN Borrow_Records br ON br.student_id = s.student_id
JOIN Returns        r  ON r.borrow_id   = br.borrow_id
WHERE r.return_date > br.due_date
ORDER BY days_late DESC, s.name;

-- Q9. Low-availability equipment  [3-table JOIN with a calculated percentage in WHERE]
-- Which items have less than 70% of their stock available?
SELECT e.name, c.category_name, l.lab_name,
       e.available_qty, e.total_qty,
       ROUND(100 * e.available_qty / e.total_qty, 1) AS pct_available
FROM Equipment e
JOIN Categories c ON c.category_id = e.category_id
JOIN Labs       l ON l.lab_id      = e.lab_id
WHERE e.available_qty / e.total_qty < 0.7
ORDER BY pct_available;

-- Q10. Students holding items from 2+ labs  [3-table JOIN, COUNT(DISTINCT), HAVING]
-- Which students currently hold equipment from more than one lab?
SELECT s.usn, s.name,
       COUNT(DISTINCT e.lab_id) AS labs_involved,
       SUM(br.quantity)         AS units_held
FROM Students s
JOIN Borrow_Records br ON br.student_id   = s.student_id
JOIN Equipment      e  ON e.equipment_id  = br.equipment_id
WHERE br.status <> 'RETURNED'
GROUP BY s.student_id, s.usn, s.name
HAVING COUNT(DISTINCT e.lab_id) >= 2;
