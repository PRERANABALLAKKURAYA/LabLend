-- =====================================================================
--  File 3 of 5 : FUNCTION + TRIGGERS
--  (run with the root user; if the client complains about DELIMITER,
--   use MySQL Workbench or the supplied setup_db.py)
-- =====================================================================
USE lablend;
DELIMITER $$

-- ---------------------------------------------------------------------
-- fn_unpaid_total : total unpaid fine of a student (used by fine triggers)
-- ---------------------------------------------------------------------
CREATE FUNCTION fn_unpaid_total(p_student INT) RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(10,2);
    SELECT COALESCE(SUM(amount), 0) INTO v_total
    FROM Fines WHERE student_id = p_student AND status = 'UNPAID';
    RETURN v_total;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 1 : every new student automatically gets a profile row (keeps 1:1)
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_student_create_profile
AFTER INSERT ON Students FOR EACH ROW
BEGIN
    INSERT INTO Student_Profile (student_id) VALUES (NEW.student_id);
    INSERT INTO Audit_Log (trigger_name, table_name, message)
    VALUES ('trg_student_create_profile', 'Student_Profile',
            CONCAT('Profile row auto-created for student ', NEW.usn));
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 2 : validate a borrow request BEFORE it is stored
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_borrow_validate
BEFORE INSERT ON Borrow_Records FOR EACH ROW
BEGIN
    DECLARE v_status  VARCHAR(10);
    DECLARE v_limit   INT;
    DECLARE v_active  INT;
    DECLARE v_avail   INT;
    DECLARE v_maxdays INT;

    SELECT account_status, borrow_limit INTO v_status, v_limit
    FROM Student_Profile WHERE student_id = NEW.student_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_borrow_validate: student does not exist';
    END IF;
    IF v_status = 'BLOCKED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_borrow_validate: student is BLOCKED because of unpaid fines';
    END IF;

    SELECT COUNT(*) INTO v_active FROM Borrow_Records
    WHERE student_id = NEW.student_id AND status <> 'RETURNED';
    IF v_active >= v_limit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_borrow_validate: borrow limit reached, return something first';
    END IF;

    -- FOR UPDATE locks the stock row, so two students cannot grab the last unit together
    SELECT e.available_qty, c.max_borrow_days INTO v_avail, v_maxdays
    FROM Equipment e JOIN Categories c ON c.category_id = e.category_id
    WHERE e.equipment_id = NEW.equipment_id FOR UPDATE;

    IF v_avail IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_borrow_validate: equipment does not exist';
    END IF;
    IF v_avail < NEW.quantity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_borrow_validate: insufficient stock available';
    END IF;
    IF DATEDIFF(NEW.due_date, NEW.borrow_date) > v_maxdays THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_borrow_validate: due date exceeds max days allowed for this category';
    END IF;

    SET NEW.status = 'BORROWED';
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 3 : after a borrow is stored, reduce available stock
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_borrow_reduce_stock
AFTER INSERT ON Borrow_Records FOR EACH ROW
BEGIN
    UPDATE Equipment SET available_qty = available_qty - NEW.quantity
    WHERE equipment_id = NEW.equipment_id;

    INSERT INTO Audit_Log (trigger_name, table_name, message)
    VALUES ('trg_borrow_reduce_stock', 'Equipment',
            CONCAT('Stock reduced by ', NEW.quantity, ' for equipment #', NEW.equipment_id,
                   ' (borrow #', NEW.borrow_id, ')'));
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 4 : validate a return BEFORE it is stored
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_return_validate
BEFORE INSERT ON Returns FOR EACH ROW
BEGIN
    DECLARE v_qty    INT;
    DECLARE v_bdate  DATE;
    DECLARE v_status VARCHAR(10);

    SELECT quantity, borrow_date, status INTO v_qty, v_bdate, v_status
    FROM Borrow_Records WHERE borrow_id = NEW.borrow_id;

    IF v_qty IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_return_validate: borrow record does not exist';
    END IF;
    IF v_status = 'RETURNED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_return_validate: this borrow was already returned';
    END IF;
    IF NEW.damaged_qty > v_qty THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_return_validate: damaged quantity cannot exceed borrowed quantity';
    END IF;
    IF NEW.return_date < v_bdate THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'trg_return_validate: return date is before the borrow date';
    END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 5 : after a return, close the borrow and put good units back in stock
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_return_restock
AFTER INSERT ON Returns FOR EACH ROW
BEGIN
    DECLARE v_qty INT;
    DECLARE v_eq  INT;

    SELECT quantity, equipment_id INTO v_qty, v_eq
    FROM Borrow_Records WHERE borrow_id = NEW.borrow_id;

    UPDATE Borrow_Records SET status = 'RETURNED' WHERE borrow_id = NEW.borrow_id;

    UPDATE Equipment
    SET available_qty = available_qty + (v_qty - NEW.damaged_qty),
        damaged_qty   = damaged_qty + NEW.damaged_qty
    WHERE equipment_id = v_eq;

    INSERT INTO Audit_Log (trigger_name, table_name, message)
    VALUES ('trg_return_restock', 'Equipment',
            CONCAT(v_qty - NEW.damaged_qty, ' unit(s) back in stock, ', NEW.damaged_qty,
                   ' marked damaged (equipment #', v_eq, ')'));
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 6 : after a return, calculate LATE and DAMAGE fines automatically
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_return_calc_fines
AFTER INSERT ON Returns FOR EACH ROW
BEGIN
    DECLARE v_student INT;
    DECLARE v_due     DATE;
    DECLARE v_cost    DECIMAL(8,2);
    DECLARE v_rate    DECIMAL(6,2);
    DECLARE v_days    INT;

    SELECT br.student_id, br.due_date, e.unit_cost, c.fine_per_day
    INTO   v_student, v_due, v_cost, v_rate
    FROM Borrow_Records br
    JOIN Equipment  e ON e.equipment_id = br.equipment_id
    JOIN Categories c ON c.category_id  = e.category_id
    WHERE br.borrow_id = NEW.borrow_id;

    IF NEW.return_date > v_due THEN
        SET v_days = DATEDIFF(NEW.return_date, v_due);
        INSERT INTO Fines (return_id, student_id, fine_type, amount)
        VALUES (NEW.return_id, v_student, 'LATE', v_days * v_rate);
        INSERT INTO Audit_Log (trigger_name, table_name, message)
        VALUES ('trg_return_calc_fines', 'Fines',
                CONCAT('LATE fine: ', v_days, ' day(s) x Rs.', v_rate, ' = Rs.', v_days * v_rate));
    END IF;

    IF NEW.damaged_qty > 0 THEN
        INSERT INTO Fines (return_id, student_id, fine_type, amount)
        VALUES (NEW.return_id, v_student, 'DAMAGE', NEW.damaged_qty * v_cost);
        INSERT INTO Audit_Log (trigger_name, table_name, message)
        VALUES ('trg_return_calc_fines', 'Fines',
                CONCAT('DAMAGE fine: ', NEW.damaged_qty, ' unit(s) x Rs.', v_cost, ' = Rs.', NEW.damaged_qty * v_cost));
    END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 7 : block a student whose unpaid fines cross Rs.500
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_fine_block_student
AFTER INSERT ON Fines FOR EACH ROW
BEGIN
    IF fn_unpaid_total(NEW.student_id) > 500 THEN
        UPDATE Student_Profile SET account_status = 'BLOCKED'
        WHERE student_id = NEW.student_id AND account_status = 'ACTIVE';
        IF ROW_COUNT() > 0 THEN
            INSERT INTO Audit_Log (trigger_name, table_name, message)
            VALUES ('trg_fine_block_student', 'Student_Profile',
                    CONCAT('Student #', NEW.student_id, ' BLOCKED: unpaid fines = Rs.',
                           fn_unpaid_total(NEW.student_id)));
        END IF;
    END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 8 : unblock the student once unpaid fines drop to Rs.500 or less
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_fine_unblock_student
AFTER UPDATE ON Fines FOR EACH ROW
BEGIN
    IF OLD.status = 'UNPAID' AND NEW.status = 'PAID' THEN
        IF fn_unpaid_total(NEW.student_id) <= 500 THEN
            UPDATE Student_Profile SET account_status = 'ACTIVE'
            WHERE student_id = NEW.student_id AND account_status = 'BLOCKED';
            IF ROW_COUNT() > 0 THEN
                INSERT INTO Audit_Log (trigger_name, table_name, message)
                VALUES ('trg_fine_unblock_student', 'Student_Profile',
                        CONCAT('Student #', NEW.student_id, ' UNBLOCKED: unpaid fines now Rs.',
                               fn_unpaid_total(NEW.student_id)));
            END IF;
        END IF;
    END IF;
END$$

-- ---------------------------------------------------------------------
-- TRIGGER 9 : warn when stock of an item falls to 20% or less
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_equipment_low_stock
AFTER UPDATE ON Equipment FOR EACH ROW
BEGIN
    IF NEW.available_qty < OLD.available_qty
       AND NEW.available_qty <= 0.2 * NEW.total_qty THEN
        INSERT INTO Audit_Log (trigger_name, table_name, message)
        VALUES ('trg_equipment_low_stock', 'Equipment',
                CONCAT('LOW STOCK: ', NEW.name, ' has only ', NEW.available_qty,
                       ' of ', NEW.total_qty, ' units left'));
    END IF;
END$$

DELIMITER ;
