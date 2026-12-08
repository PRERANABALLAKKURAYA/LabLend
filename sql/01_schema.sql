-- =====================================================================
--  LabLend : Laboratory Equipment Borrowing & Inventory System
--  File 1 of 5 : DATABASE + TABLES (DDL)
--  Works on MySQL 8.x and MariaDB 10.5+
-- =====================================================================
DROP DATABASE IF EXISTS lablend;
CREATE DATABASE lablend CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE lablend;

-- 1. Students -----------------------------------------------------------
CREATE TABLE Students (
    student_id  INT AUTO_INCREMENT PRIMARY KEY,
    usn         VARCHAR(15)  NOT NULL UNIQUE,
    name        VARCHAR(60)  NOT NULL,
    email       VARCHAR(80)  NOT NULL UNIQUE,
    phone       VARCHAR(15),
    department  VARCHAR(30)  NOT NULL,
    semester    TINYINT      NOT NULL CHECK (semester BETWEEN 1 AND 8)
) ENGINE=InnoDB;

-- 2. Student_Profile  (1:1 with Students) ---------------------------------
CREATE TABLE Student_Profile (
    student_id      INT PRIMARY KEY,                 -- PK and FK at the same time => 1:1
    address         VARCHAR(120),
    guardian_phone  VARCHAR(15),
    borrow_limit    TINYINT NOT NULL DEFAULT 3 CHECK (borrow_limit > 0),
    account_status  ENUM('ACTIVE','BLOCKED') NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT fk_profile_student FOREIGN KEY (student_id)
        REFERENCES Students(student_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 3. Labs -------------------------------------------------------------------
CREATE TABLE Labs (
    lab_id     INT AUTO_INCREMENT PRIMARY KEY,
    lab_name   VARCHAR(60) NOT NULL UNIQUE,
    building   VARCHAR(30) NOT NULL,
    incharge   VARCHAR(50) NOT NULL
) ENGINE=InnoDB;

-- 4. Categories ---------------------------------------------------------------
CREATE TABLE Categories (
    category_id      INT AUTO_INCREMENT PRIMARY KEY,
    category_name    VARCHAR(40)  NOT NULL UNIQUE,
    fine_per_day     DECIMAL(6,2) NOT NULL CHECK (fine_per_day >= 0),
    max_borrow_days  TINYINT      NOT NULL CHECK (max_borrow_days > 0)
) ENGINE=InnoDB;

-- 5. Equipment  (Labs 1:N Equipment, Categories 1:N Equipment) ---------------------
CREATE TABLE Equipment (
    equipment_id  INT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(60)  NOT NULL,
    category_id   INT NOT NULL,
    lab_id        INT NOT NULL,
    total_qty     INT NOT NULL CHECK (total_qty >= 0),
    available_qty INT NOT NULL,
    damaged_qty   INT NOT NULL DEFAULT 0,
    unit_cost     DECIMAL(8,2) NOT NULL CHECK (unit_cost >= 0),
    CONSTRAINT chk_stock CHECK (available_qty >= 0 AND damaged_qty >= 0
                                AND available_qty + damaged_qty <= total_qty),
    CONSTRAINT fk_eq_category FOREIGN KEY (category_id) REFERENCES Categories(category_id),
    CONSTRAINT fk_eq_lab      FOREIGN KEY (lab_id)      REFERENCES Labs(lab_id)
) ENGINE=InnoDB;

-- 6. Borrow_Records  (resolves the M:N between Students and Equipment) ---------------
CREATE TABLE Borrow_Records (
    borrow_id     INT AUTO_INCREMENT PRIMARY KEY,
    student_id    INT NOT NULL,
    equipment_id  INT NOT NULL,
    quantity      INT NOT NULL CHECK (quantity > 0),
    borrow_date   DATE NOT NULL,
    due_date      DATE NOT NULL,
    status        ENUM('BORROWED','OVERDUE','RETURNED') NOT NULL DEFAULT 'BORROWED',
    CONSTRAINT chk_dates CHECK (due_date >= borrow_date),
    CONSTRAINT fk_br_student   FOREIGN KEY (student_id)   REFERENCES Students(student_id),
    CONSTRAINT fk_br_equipment FOREIGN KEY (equipment_id) REFERENCES Equipment(equipment_id)
) ENGINE=InnoDB;

-- 7. Returns  (1:1 with Borrow_Records : a borrow can be returned only once) -----------
CREATE TABLE Returns (
    return_id    INT AUTO_INCREMENT PRIMARY KEY,
    borrow_id    INT NOT NULL UNIQUE,                  -- UNIQUE FK => 1:1
    return_date  DATE NOT NULL,
    damaged_qty  INT NOT NULL DEFAULT 0 CHECK (damaged_qty >= 0),
    remarks      VARCHAR(100),
    CONSTRAINT fk_ret_borrow FOREIGN KEY (borrow_id) REFERENCES Borrow_Records(borrow_id)
) ENGINE=InnoDB;

-- 8. Fines  (Returns 1:N Fines : one return can have a LATE and a DAMAGE fine) ---------
CREATE TABLE Fines (
    fine_id     INT AUTO_INCREMENT PRIMARY KEY,
    return_id   INT NOT NULL,
    student_id  INT NOT NULL,
    fine_type   ENUM('LATE','DAMAGE') NOT NULL,
    amount      DECIMAL(8,2) NOT NULL CHECK (amount > 0),
    status      ENUM('UNPAID','PAID') NOT NULL DEFAULT 'UNPAID',
    created_on  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    paid_on     DATETIME NULL,
    UNIQUE KEY uq_fine_once (return_id, fine_type),
    CONSTRAINT fk_fine_return  FOREIGN KEY (return_id)  REFERENCES Returns(return_id),
    CONSTRAINT fk_fine_student FOREIGN KEY (student_id) REFERENCES Students(student_id)
) ENGINE=InnoDB;

-- 9. Audit_Log  (written by triggers; the frontend shows it live) ---------------------
CREATE TABLE Audit_Log (
    log_id        INT AUTO_INCREMENT PRIMARY KEY,
    event_time    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    trigger_name  VARCHAR(40)  NOT NULL,
    table_name    VARCHAR(30)  NOT NULL,
    message       VARCHAR(255) NOT NULL
) ENGINE=InnoDB;
