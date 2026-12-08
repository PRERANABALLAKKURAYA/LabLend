-- =====================================================================
--  File 2 of 5 : INDEXES + VIEWS
-- =====================================================================
USE lablend;

-- Indexes (foreign-key columns are already indexed automatically by InnoDB)
CREATE INDEX idx_borrow_status_due ON Borrow_Records(status, due_date);   -- overdue search
CREATE INDEX idx_borrow_due        ON Borrow_Records(due_date);
CREATE INDEX idx_equipment_name    ON Equipment(name);                    -- search by name
CREATE INDEX idx_fines_status      ON Fines(status);                      -- unpaid fine lookups
CREATE INDEX idx_students_dept     ON Students(department);

-- View 1 : everything currently out with students
CREATE VIEW v_active_borrows AS
SELECT br.borrow_id, s.usn, s.name AS student, e.name AS equipment, br.quantity,
       br.borrow_date, br.due_date, br.status,
       DATEDIFF(br.due_date, CURDATE()) AS days_left
FROM Borrow_Records br
JOIN Students  s ON s.student_id   = br.student_id
JOIN Equipment e ON e.equipment_id = br.equipment_id
WHERE br.status <> 'RETURNED';

-- View 2 : lab-wise inventory
CREATE VIEW v_lab_inventory AS
SELECT l.lab_id, l.lab_name,
       COUNT(e.equipment_id) AS item_types,
       SUM(e.total_qty)      AS total_units,
       SUM(e.available_qty)  AS available_units,
       SUM(e.damaged_qty)    AS damaged_units,
       SUM(e.total_qty - e.available_qty - e.damaged_qty) AS borrowed_units
FROM Labs l JOIN Equipment e ON e.lab_id = l.lab_id
GROUP BY l.lab_id, l.lab_name;

-- View 3 : outstanding dues per student
CREATE VIEW v_student_dues AS
SELECT s.student_id, s.usn, s.name, p.account_status,
       COALESCE(SUM(CASE WHEN f.status='UNPAID' THEN f.amount END),0) AS unpaid_total
FROM Students s
JOIN Student_Profile p ON p.student_id = s.student_id
LEFT JOIN Fines f      ON f.student_id = s.student_id
GROUP BY s.student_id, s.usn, s.name, p.account_status;
