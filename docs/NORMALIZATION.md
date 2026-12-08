# Normalization (up to 2NF, and we continue to 3NF)

## Unnormalized form (one big borrow sheet)
`BorrowSheet(usn, student_name, email, department, semester, equipment_name, category, fine_per_day, max_days,
lab_name, building, lab_incharge, qty, borrow_date, due_date, return_date, damaged_qty, fine_amount)`

Problems: a student's details repeat on every borrow (update anomaly), a new lab cannot exist without equipment
(insertion anomaly), deleting the last borrow of an item loses the item (deletion anomaly).

## 1NF - atomic values, a key
All columns are atomic (no lists such as "resistor, capacitor" in one cell). Candidate key of the sheet:
**(usn, equipment_name, borrow_date)**.

## 2NF - remove partial dependencies (attribute depends on only PART of the key)
| Dependency | Depends on | Moved to |
|---|---|---|
| student_name, email, department, semester | usn only | **Students** |
| category, fine_per_day, max_days, lab_name, building, lab_incharge, unit_cost | equipment only | **Equipment** (+ Categories, Labs below) |
| qty, borrow_date, due_date, return_date, damaged_qty, fine_amount | the whole (student, equipment, date) | **Borrow_Records / Returns / Fines** |

## 3NF - remove transitive dependencies
* equipment -> category_id -> (category_name, fine_per_day, max_borrow_days)  => **Categories**
* equipment -> lab_id -> (lab_name, building, incharge)  => **Labs**
* A surrogate key `borrow_id` replaces the composite key; return data is split into **Returns** (1:1)
  and the possibly-two fines per return into **Fines** (1:N).
* Rarely used student details (address, guardian phone, borrow_limit, account_status) go to **Student_Profile** (1:1).

## Final relations
Students(**student_id**, usn, name, email, phone, department, semester)
Student_Profile(**student_id**, address, guardian_phone, borrow_limit, account_status)
Labs(**lab_id**, lab_name, building, incharge)
Categories(**category_id**, category_name, fine_per_day, max_borrow_days)
Equipment(**equipment_id**, name, category_id, lab_id, total_qty, available_qty, damaged_qty, unit_cost)
Borrow_Records(**borrow_id**, student_id, equipment_id, quantity, borrow_date, due_date, status)
Returns(**return_id**, borrow_id UNIQUE, return_date, damaged_qty, remarks)
Fines(**fine_id**, return_id, student_id, fine_type, amount, status, created_on, paid_on)
Audit_Log(**log_id**, event_time, trigger_name, table_name, message)

## Deliberate, documented denormalization (good viva talking point)
* `Equipment.available_qty` and `damaged_qty` are *derived* (total minus what is out). Kept as columns for fast
  availability checks and **always maintained by triggers**; identity: `total = available + borrowed + damaged`.
* `Fines.student_id` could be found via Return -> Borrow -> Student; stored directly so the Rs.500 block rule is one fast lookup.
