-- =====================================================================
-- 03_create_dimension_tables.sql
-- Library Data Warehouse – Dimension Tables (Star Schema)
-- =====================================================================
-- Design notes:
--   • Every dimension has a surrogate key (auto-increment PK)
--     so that fact tables use small integer FKs.
--   • dim_date is a classic calendar dimension (one row per day).
--   • dim_student merges students seen in books + rooms; walk-ins
--     get a dedicated surrogate row.
--   • dim_resource covers BOTH physical books (keyed on ISBN) and
--     digital resources (keyed on a synthetic DIGITAL-xxx id).
--   • dim_location holds the 8 study rooms that appear in the data.
--   • dim_time_slot normalises the 9 raw TimeSlot variants into 3
--     canonical periods.
-- =====================================================================

USE library_dw;

-- ---------------------------------------------------------------------
-- 1.  dim_date   –  Calendar / Time dimension
--     Populated by the ETL for every day in the data range.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dim_date;
CREATE TABLE dim_date (
    date_key        INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    full_date       DATE         NOT NULL UNIQUE,
    day_of_week     VARCHAR(10)  NOT NULL,   -- Monday … Sunday
    day_of_month    TINYINT      NOT NULL,   -- 1-31
    day_of_year     SMALLINT     NOT NULL,   -- 1-366
    week_of_year    TINYINT      NOT NULL,   -- ISO week 1-53
    month_num       TINYINT      NOT NULL,   -- 1-12
    month_name      VARCHAR(10)  NOT NULL,   -- January … December
    quarter         TINYINT      NOT NULL,   -- 1-4
    year            SMALLINT     NOT NULL,
    is_weekend      TINYINT(1)   NOT NULL DEFAULT 0,
    academic_term   VARCHAR(10)  NOT NULL    -- Spring | Summer | Fall
);
CREATE INDEX idx_dim_date_full      ON dim_date (full_date);
CREATE INDEX idx_dim_date_yearqtr   ON dim_date (year, quarter);
CREATE INDEX idx_dim_date_term      ON dim_date (academic_term);


-- ---------------------------------------------------------------------
-- 2.  dim_student  –  Student / User dimension
--     Covers every STU-2024-xxx seen in books or rooms,
--     plus one "WALKIN-000" row for anonymous room bookings.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dim_student;
CREATE TABLE dim_student (
    student_key     INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    student_id      VARCHAR(20)  NOT NULL UNIQUE,  -- STU-2024-xxx | WALKIN-000
    student_type    VARCHAR(20)  NOT NULL DEFAULT 'Student',  -- Student | Walk-in
    department_code VARCHAR(10)  NOT NULL,          -- first 3 chars of std name
    department_name VARCHAR(50)  NOT NULL,          -- cleaned full name
    enrollment_year SMALLINT     DEFAULT NULL
);
CREATE INDEX idx_dim_student_id   ON dim_student (student_id);
CREATE INDEX idx_dim_student_dept ON dim_student (department_name);


-- ---------------------------------------------------------------------
-- 3.  dim_resource  –  Resource dimension (books + digital)
--     resource_type distinguishes 'Physical Book' vs 'E-book' /
--     'Journal' / 'Article'.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dim_resource;
CREATE TABLE dim_resource (
    resource_key      INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    resource_id       VARCHAR(30)  NOT NULL UNIQUE,  -- ISBN or DIGITAL-xxx
    resource_type     VARCHAR(30)  NOT NULL,         -- Physical Book | E-book | Journal | Article
    resource_category VARCHAR(50)  NOT NULL,         -- Fiction | Reference | Textbook | Research | Science | Digital
    resource_title    VARCHAR(100) DEFAULT NULL
);
CREATE INDEX idx_dim_resource_id   ON dim_resource (resource_id);
CREATE INDEX idx_dim_resource_type ON dim_resource (resource_type);


-- ---------------------------------------------------------------------
-- 4.  dim_location  –  Physical location dimension
--     8 study rooms that exist in room_bookings after normalisation.
--     Floor derived from the room number (1xx → 1, 2xx → 2, 3xx → 3).
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dim_location;
CREATE TABLE dim_location (
    location_key   INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    room_number    VARCHAR(10)  NOT NULL UNIQUE,   -- R101 … R303
    floor_number   TINYINT      NOT NULL,          -- 1 | 2 | 3
    building_name  VARCHAR(50)  NOT NULL DEFAULT 'Main Library',
    room_capacity  SMALLINT     DEFAULT NULL,
    room_type      VARCHAR(30)  NOT NULL DEFAULT 'Study Room'
);
CREATE INDEX idx_dim_location_room  ON dim_location (room_number);
CREATE INDEX idx_dim_location_floor ON dim_location (floor_number);


-- ---------------------------------------------------------------------
-- 5.  dim_time_slot  –  Time-of-day dimension
--     Maps the 9 raw variants into 3 canonical periods + Unknown.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS dim_time_slot;
CREATE TABLE dim_time_slot (
    time_slot_key   INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    time_slot_name  VARCHAR(30)  NOT NULL UNIQUE,   -- Morning (8AM-12PM) | …
    start_time      TIME         NOT NULL,
    end_time        TIME         NOT NULL,
    slot_period     VARCHAR(15)  NOT NULL            -- Morning | Afternoon | Evening | Unknown
);
CREATE INDEX idx_dim_timeslot_period ON dim_time_slot (slot_period);