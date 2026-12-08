-- =====================================================================
--  File 5 of 5 : SAMPLE DATA
--  Dates are relative to today (@t), so "overdue" demos always work.
--  Borrow/return rows go through the real triggers, so stock levels,
--  fines and blocked accounts are produced by the database itself.
-- =====================================================================
USE lablend;
SET @t = CURDATE();

INSERT INTO Labs (lab_name, building, incharge) VALUES
 ('Basic Electronics Lab',        'Block A', 'Mr. Suresh Kumar'),
 ('Digital Systems Lab',          'Block A', 'Mrs. Lakshmi Devi'),
 ('Microprocessor & Embedded Lab','Block B', 'Dr. Ramesh Babu'),
 ('IoT & Robotics Lab',           'Block C', 'Ms. Anitha Rao'),
 ('Measurement Lab',              'Block B', 'Mr. Prakash Naik');

INSERT INTO Categories (category_name, fine_per_day, max_borrow_days) VALUES
 ('Passive Components',   2.00, 14),
 ('ICs & Chips',          5.00, 14),
 ('Measuring Instruments',25.00, 5),
 ('Development Boards',  15.00, 7),
 ('Tools & Accessories',  8.00, 7),
 ('Sensors & Modules',   10.00, 10);

INSERT INTO Equipment (name, category_id, lab_id, total_qty, available_qty, damaged_qty, unit_cost) VALUES
 ('Resistor Kit (100 pcs)',        1, 1, 60, 60, 0,   150.00),  -- 1
 ('Ceramic Capacitor Pack',        1, 1, 50, 50, 0,   120.00),  -- 2
 ('Breadboard',                    5, 1, 30, 30, 0,   180.00),  -- 3
 ('Digital Multimeter',            3, 1, 15, 15, 0,  1200.00),  -- 4
 ('Function Generator',            3, 5,  3,  3, 0,  8500.00),  -- 5
 ('Oscilloscope 20MHz',            3, 5,  3,  3, 0, 15000.00),  -- 6
 ('IC 7408 AND Gate',              2, 2, 80, 80, 0,    25.00),  -- 7
 ('IC 74LS138 Decoder',            2, 2, 40, 40, 0,    45.00),  -- 8
 ('IC 555 Timer',                  2, 2, 60, 60, 0,    15.00),  -- 9
 ('Arduino Uno R3',                4, 3, 20, 20, 0,   650.00),  -- 10
 ('8051 Trainer Kit',              4, 3, 10, 10, 0,  3500.00),  -- 11
 ('STM32 Nucleo Board',            4, 3,  2,  2, 0,  1500.00),  -- 12
 ('Raspberry Pi 4',                4, 4, 10, 10, 0,  4500.00),  -- 13
 ('ESP32 DevKit',                  4, 4, 15, 15, 0,   550.00),  -- 14
 ('Ultrasonic Sensor HC-SR04',     6, 4, 25, 25, 0,    90.00),  -- 15
 ('DHT11 Temperature Sensor',      6, 4, 25, 25, 0,   120.00),  -- 16
 ('Servo Motor SG90',              6, 4, 20, 20, 0,   150.00),  -- 17
 ('Soldering Iron',                5, 1, 12, 12, 0,   450.00),  -- 18
 ('Jumper Wire Set',               5, 1, 70, 70, 0,    60.00),  -- 19
 ('Wire Stripper',                 5, 5, 10, 10, 0,   220.00),  -- 20
 ('LED Pack (assorted)',           1, 2, 90, 90, 0,    40.00),  -- 21
 ('Bench Power Supply 0-30V',      3, 5,  4,  4, 0,  9000.00);  -- 22

-- Students : the trigger trg_student_create_profile creates the 14 profile rows
INSERT INTO Students (usn, name, email, phone, department, semester) VALUES
 ('1SI23CS001','Aarav Sharma',   'aarav.sharma@student.sit.ac.in',  '9800000001','CSE', 5),
 ('1SI23CS002','Ananya Rao',     'ananya.rao@student.sit.ac.in',    '9800000002','CSE', 5),
 ('1SI23IS003','Karthik Gowda',  'karthik.gowda@student.sit.ac.in', '9800000003','ISE', 5),
 ('1SI23EC004','Meghana S',      'meghana.s@student.sit.ac.in',     '9800000004','ECE', 5),
 ('1SI23CS005','Rohit Kumar',    'rohit.kumar@student.sit.ac.in',   '9800000005','CSE', 5),
 ('1SI23EC006','Sneha Patil',    'sneha.patil@student.sit.ac.in',   '9800000006','ECE', 5),
 ('1SI23IS007','Vikram Hegde',   'vikram.hegde@student.sit.ac.in',  '9800000007','ISE', 5),
 ('1SI23CS008','Divya Nayak',    'divya.nayak@student.sit.ac.in',   '9800000008','CSE', 5),
 ('1SI23AI009','Arjun Reddy',    'arjun.reddy@student.sit.ac.in',   '9800000009','AIML',5),
 ('1SI23AI010','Pooja Shetty',   'pooja.shetty@student.sit.ac.in',  '9800000010','AIML',5),
 ('1SI23EC011','Manoj Kulkarni', 'manoj.kulkarni@student.sit.ac.in','9800000011','ECE', 5),
 ('1SI23IS012','Nisha Bhat',     'nisha.bhat@student.sit.ac.in',    '9800000012','ISE', 5),
 ('1SI23CS013','Sandeep M',      'sandeep.m@student.sit.ac.in',     '9800000013','CSE', 5),
 ('1SI23CS014','Kavya Jain',     'kavya.jain@student.sit.ac.in',    '9800000014','CSE', 5);

-- Fill profile details (profile rows already exist thanks to the trigger)
UPDATE Student_Profile SET address='Tumakuru',    guardian_phone='9700000001', borrow_limit=4 WHERE student_id=1;
UPDATE Student_Profile SET address='Bengaluru',   guardian_phone='9700000002' WHERE student_id=2;
UPDATE Student_Profile SET address='Mysuru',      guardian_phone='9700000003' WHERE student_id=3;
UPDATE Student_Profile SET address='Hassan',      guardian_phone='9700000004' WHERE student_id=4;
UPDATE Student_Profile SET address='Tumakuru',    guardian_phone='9700000005' WHERE student_id=5;
UPDATE Student_Profile SET address='Belagavi',    guardian_phone='9700000006' WHERE student_id=6;
UPDATE Student_Profile SET address='Shivamogga',  guardian_phone='9700000007' WHERE student_id=7;
UPDATE Student_Profile SET address='Davangere',   guardian_phone='9700000008' WHERE student_id=8;
UPDATE Student_Profile SET address='Bengaluru',   guardian_phone='9700000009' WHERE student_id=9;
UPDATE Student_Profile SET address='Udupi',       guardian_phone='9700000010' WHERE student_id=10;
UPDATE Student_Profile SET address='Dharwad',     guardian_phone='9700000011' WHERE student_id=11;
UPDATE Student_Profile SET address='Tumakuru',    guardian_phone='9700000012' WHERE student_id=12;
UPDATE Student_Profile SET address='Chitradurga', guardian_phone='9700000013' WHERE student_id=13;
UPDATE Student_Profile SET address='Mangaluru',   guardian_phone='9700000014' WHERE student_id=14;

-- ---------------- HISTORY: borrowed and already returned (borrow, then its return) -------------
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (1, 1,10, 1, @t-INTERVAL 40 DAY,@t-INTERVAL 33 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (1,@t-INTERVAL 34 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (2, 2, 3, 2, @t-INTERVAL 38 DAY,@t-INTERVAL 31 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (2,@t-INTERVAL 31 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (3, 3, 4, 1, @t-INTERVAL 35 DAY,@t-INTERVAL 30 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (3,@t-INTERVAL 27 DAY,0,'Late by 3 days');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (4, 4,19,10, @t-INTERVAL 33 DAY,@t-INTERVAL 26 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (4,@t-INTERVAL 26 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (5, 5,10, 1, @t-INTERVAL 30 DAY,@t-INTERVAL 23 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (5,@t-INTERVAL 20 DAY,0,'Late by 3 days');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (6, 1,15, 2, @t-INTERVAL 28 DAY,@t-INTERVAL 18 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (6,@t-INTERVAL 18 DAY,1,'One sensor burnt');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (7, 6, 4, 1, @t-INTERVAL 25 DAY,@t-INTERVAL 20 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (7,@t-INTERVAL 22 DAY,1,'Multimeter fuse and display damaged');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (8, 7, 1, 3, @t-INTERVAL 24 DAY,@t-INTERVAL 10 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (8,@t-INTERVAL 12 DAY,0,'Returned early');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (9, 8,14, 1, @t-INTERVAL 22 DAY,@t-INTERVAL 15 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (9,@t-INTERVAL 15 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (10, 2,10, 1, @t-INTERVAL 21 DAY,@t-INTERVAL 14 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (10,@t-INTERVAL 10 DAY,0,'Late by 4 days');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (11, 9,13, 1, @t-INTERVAL 20 DAY,@t-INTERVAL 13 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (11,@t-INTERVAL 12 DAY,0,'Returned early');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (12, 3,10, 1, @t-INTERVAL 18 DAY,@t-INTERVAL 11 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (12,@t-INTERVAL 11 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (13,10, 3, 1, @t-INTERVAL 17 DAY,@t-INTERVAL 10 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (13,@t-INTERVAL 9 DAY,0,'Late by 1 day');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (14, 4, 4, 1, @t-INTERVAL 16 DAY,@t-INTERVAL 11 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (14,@t-INTERVAL 11 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (15,11, 9, 5, @t-INTERVAL 15 DAY,@t-INTERVAL 1 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (15,@t-INTERVAL 5 DAY,2,'Two ICs burnt on wrong supply');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (16, 5,19,10, @t-INTERVAL 14 DAY,@t-INTERVAL 7 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (16,@t-INTERVAL 7 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (17,12,17, 4, @t-INTERVAL 13 DAY,@t-INTERVAL 3 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (17,@t-INTERVAL 4 DAY,0,'Returned early');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (18, 1, 4, 1, @t-INTERVAL 12 DAY,@t-INTERVAL 7 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (18,@t-INTERVAL 6 DAY,0,'Late by 1 day');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (19, 7,10, 1, @t-INTERVAL 10 DAY,@t-INTERVAL 3 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (19,@t-INTERVAL 3 DAY,0,'Returned on time');
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (20, 8, 3, 1, @t-INTERVAL 9 DAY,@t-INTERVAL 2 DAY);
INSERT INTO Returns (borrow_id,return_date,damaged_qty,remarks) VALUES (20,@t-INTERVAL 2 DAY,0,'Returned on time');

-- ---------------- CURRENTLY BORROWED (not returned yet) ---------------------------------------
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (21, 2, 6, 1, @t-INTERVAL 9 DAY,@t-INTERVAL 4 DAY);   -- overdue
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (22, 9, 4, 2, @t-INTERVAL 8 DAY,@t-INTERVAL 3 DAY);   -- overdue
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (23,10,10, 2, @t-INTERVAL 6 DAY,@t+INTERVAL 1 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (24, 3,14, 1, @t-INTERVAL 5 DAY,@t+INTERVAL 2 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (25, 4,13, 1, @t-INTERVAL 12 DAY,@t-INTERVAL 5 DAY);  -- overdue
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (26,11, 3, 2, @t-INTERVAL 3 DAY,@t+INTERVAL 4 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (27, 1,11, 1, @t-INTERVAL 4 DAY,@t+INTERVAL 3 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (28,12,16, 2, @t-INTERVAL 2 DAY,@t+INTERVAL 8 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (29, 5,12, 1, @t-INTERVAL 8 DAY,@t-INTERVAL 1 DAY);  -- overdue
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (30, 7, 5, 1, @t-INTERVAL 1 DAY,@t+INTERVAL 4 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (31, 8,19,10, @t-INTERVAL 2 DAY,@t+INTERVAL 5 DAY);
INSERT INTO Borrow_Records (borrow_id,student_id,equipment_id,quantity,borrow_date,due_date) VALUES (32, 4, 4, 1, @t-INTERVAL 2 DAY,@t+INTERVAL 3 DAY);

-- Some fines were already paid
UPDATE Fines SET status='PAID', paid_on=NOW() WHERE student_id IN (3,10);

-- Mark overdue ones and start the demo with a clean audit log
UPDATE Borrow_Records SET status='OVERDUE' WHERE status='BORROWED' AND due_date < CURDATE();
TRUNCATE TABLE Audit_Log;
