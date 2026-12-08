-- =====================================================================
--  File 4 of 5 : STORED PROCEDURES
-- =====================================================================
USE lablend;
DELIMITER $$

-- ---------------------------------------------------------------------
-- PROCEDURE 1 : issue equipment to a student (transaction + trigger validation)
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_issue_equipment(
    IN  p_student   INT,
    IN  p_equipment INT,
    IN  p_qty       INT,
    IN  p_days      INT,
    OUT p_borrow_id INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;                       -- pass the trigger's error message to the caller
    END;

    START TRANSACTION;
        INSERT INTO Borrow_Records (student_id, equipment_id, quantity, borrow_date, due_date)
        VALUES (p_student, p_equipment, p_qty, CURDATE(), DATE_ADD(CURDATE(), INTERVAL p_days DAY));
        SET p_borrow_id = LAST_INSERT_ID();
    COMMIT;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE 2 : return equipment (records condition; triggers do the rest)
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_return_equipment(
    IN p_borrow_id   INT,
    IN p_damaged_qty INT,
    IN p_remarks     VARCHAR(100),
    IN p_return_date DATE)              -- NULL means "today"
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        INSERT INTO Returns (borrow_id, return_date, damaged_qty, remarks)
        VALUES (p_borrow_id, COALESCE(p_return_date, CURDATE()), p_damaged_qty, p_remarks);
    COMMIT;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE 3 : pay a fine
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_pay_fine(IN p_fine_id INT)
BEGIN
    DECLARE v_status VARCHAR(10);

    SELECT status INTO v_status FROM Fines WHERE fine_id = p_fine_id;
    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'sp_pay_fine: fine does not exist';
    END IF;
    IF v_status = 'PAID' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'sp_pay_fine: this fine is already paid';
    END IF;

    UPDATE Fines SET status = 'PAID', paid_on = NOW() WHERE fine_id = p_fine_id;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE 4 : mark all late, unreturned borrows as OVERDUE
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_mark_overdue(OUT p_count INT)
BEGIN
    UPDATE Borrow_Records SET status = 'OVERDUE'
    WHERE status = 'BORROWED' AND due_date < CURDATE();
    SET p_count = ROW_COUNT();

    INSERT INTO Audit_Log (trigger_name, table_name, message)
    VALUES ('sp_mark_overdue', 'Borrow_Records',
            CONCAT(p_count, ' borrow record(s) marked OVERDUE'));
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE 5 : lab inventory report (NULL = all labs)
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_lab_inventory_report(IN p_lab_id INT)
BEGIN
    SELECT l.lab_name, e.name AS equipment, c.category_name,
           e.total_qty, e.available_qty,
           (e.total_qty - e.available_qty - e.damaged_qty) AS borrowed_qty,
           e.damaged_qty,
           CASE WHEN e.available_qty = 0                   THEN 'OUT OF STOCK'
                WHEN e.available_qty <= 0.2 * e.total_qty  THEN 'LOW'
                ELSE 'OK' END AS stock_status
    FROM Labs l
    JOIN Equipment  e ON e.lab_id      = l.lab_id
    JOIN Categories c ON c.category_id = e.category_id
    WHERE p_lab_id IS NULL OR l.lab_id = p_lab_id
    ORDER BY l.lab_name, e.name;
END$$

-- ---------------------------------------------------------------------
-- PROCEDURE 6 : student statement (two result sets: dues, then items held)
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_student_statement(IN p_student INT)
BEGIN
    SELECT s.usn, s.name, p.account_status, p.borrow_limit,
           fn_unpaid_total(s.student_id) AS unpaid_fines
    FROM Students s JOIN Student_Profile p ON p.student_id = s.student_id
    WHERE s.student_id = p_student;

    SELECT br.borrow_id, e.name AS equipment, br.quantity, br.borrow_date, br.due_date,
           br.status, DATEDIFF(br.due_date, CURDATE()) AS days_left
    FROM Borrow_Records br JOIN Equipment e ON e.equipment_id = br.equipment_id
    WHERE br.student_id = p_student AND br.status <> 'RETURNED'
    ORDER BY br.due_date;
END$$

DELIMITER ;
