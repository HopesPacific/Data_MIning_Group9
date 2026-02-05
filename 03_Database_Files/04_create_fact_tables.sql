-- =====================================================================
-- 04_create_fact_tables.sql
-- Library Data Warehouse – Fact Tables (Galaxy / Star Schema)
-- =====================================================================
-- We use a GALAXY schema (3 fact tables sharing common dimensions)
-- because the three source systems have fundamentally different
-- granularities:
--   fact_book_lending   → one row per book checkout event
--   fact_digital_usage  → one row per download-session aggregate
--   fact_room_booking   → one row per room-booking event
--
-- Shared dimensions: dim_date, dim_student, dim_resource, dim_location,
--                    dim_time_slot  (not every fact uses every dim)
--
-- All FK columns reference the surrogate keys defined in
-- 03_create_dimension_tables.sql.
-- =====================================================================

USE library_dw;

-- ---------------------------------------------------------------------
-- 1.  fact_book_lending
--     Grain: one row per book-checkout transaction
--     Measures: loan_duration_days (NULL if not yet returned)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS fact_book_lending;
CREATE TABLE fact_book_lending (
    -- Surrogate PK
    lending_key          INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,

    -- Original transaction identifier (kept for traceability)
    transaction_id       VARCHAR(20)  NOT NULL,

    -- FK → dimensions
    checkout_date_key    INT          NOT NULL,   -- dim_date  (checkout day)
    return_date_key      INT          DEFAULT NULL, -- dim_date  (return day; NULL = not returned)
    student_key          INT          NOT NULL,   -- dim_student
    resource_key         INT          NOT NULL,   -- dim_resource (the book's ISBN)

    -- Measures
    loan_duration_days   SMALLINT     DEFAULT NULL,  -- (return_date – checkout_date); NULL if outstanding
    is_returned          TINYINT(1)   NOT NULL DEFAULT 0,

    -- Timestamps
    loaded_at            TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- ── Foreign-key constraints ──────────────────────────────────────
    CONSTRAINT fk_lending_checkout  FOREIGN KEY (checkout_date_key) REFERENCES dim_date     (date_key),
    CONSTRAINT fk_lending_return    FOREIGN KEY (return_date_key)   REFERENCES dim_date     (date_key),
    CONSTRAINT fk_lending_student   FOREIGN KEY (student_key)       REFERENCES dim_student  (student_key),
    CONSTRAINT fk_lending_resource  FOREIGN KEY (resource_key)      REFERENCES dim_resource (resource_key)
);
CREATE INDEX idx_fact_lending_checkout  ON fact_book_lending (checkout_date_key);
CREATE INDEX idx_fact_lending_student   ON fact_book_lending (student_key);
CREATE INDEX idx_fact_lending_resource  ON fact_book_lending (resource_key);


-- ---------------------------------------------------------------------
-- 2.  fact_digital_usage
--     Grain: one row per download record (date + user-type + resource)
--     Measures: download_count, duration_minutes
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS fact_digital_usage;
CREATE TABLE fact_digital_usage (
    -- Surrogate PK
    digital_key          INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,

    -- FK → dimensions
    download_date_key    INT          NOT NULL,   -- dim_date
    student_key          INT          DEFAULT NULL, -- dim_student (NULL for Staff/Faculty rows
                                                  --   that have no STU-id; linked via department)
    resource_key         INT          NOT NULL,   -- dim_resource (DIGITAL-xxx)

    -- Denormalised attributes that come straight from the source
    -- (kept here because digital_usage has no StudentID – only
    --  UserType and Faculty; they are useful for slicing)
    user_type            VARCHAR(20)  NOT NULL,   -- Student | Staff | Faculty | Grad Student
    faculty_name         VARCHAR(50)  NOT NULL,   -- cleaned department/faculty name

    -- Measures
    download_count       SMALLINT     NOT NULL,   -- 1-29 in sample data
    duration_minutes     SMALLINT     DEFAULT NULL, -- NULL for ~25 % (legacy)

    -- Timestamps
    loaded_at            TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- ── Foreign-key constraints ──────────────────────────────────────
    CONSTRAINT fk_digital_date      FOREIGN KEY (download_date_key) REFERENCES dim_date     (date_key),
    CONSTRAINT fk_digital_student   FOREIGN KEY (student_key)       REFERENCES dim_student  (student_key),
    CONSTRAINT fk_digital_resource  FOREIGN KEY (resource_key)      REFERENCES dim_resource (resource_key)
);
CREATE INDEX idx_fact_digital_date      ON fact_digital_usage (download_date_key);
CREATE INDEX idx_fact_digital_resource  ON fact_digital_usage (resource_key);
CREATE INDEX idx_fact_digital_faculty   ON fact_digital_usage (faculty_name);


-- ---------------------------------------------------------------------
-- 3.  fact_room_booking
--     Grain: one row per room-booking event (after dedup)
--     Measures: duration_hours
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS fact_room_booking;
CREATE TABLE fact_room_booking (
    -- Surrogate PK
    booking_key          INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,

    -- Original booking identifier (kept for traceability)
    booking_id           VARCHAR(20)  NOT NULL UNIQUE,  -- unique after dedup

    -- FK → dimensions
    booking_date_key     INT          NOT NULL,   -- dim_date
    student_key          INT          NOT NULL,   -- dim_student  (WALKIN-000 for walk-ins)
    location_key         INT          NOT NULL,   -- dim_location
    time_slot_key        INT          NOT NULL,   -- dim_time_slot

    -- Denormalised attribute
    purpose              VARCHAR(50)  NOT NULL,   -- Study | Group Project | Meeting | Presentation | Research

    -- Measures
    duration_hours       DECIMAL(3,1) NOT NULL,   -- 1.0 – 3.5

    -- Timestamps
    loaded_at            TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- ── Foreign-key constraints ──────────────────────────────────────
    CONSTRAINT fk_booking_date      FOREIGN KEY (booking_date_key)  REFERENCES dim_date      (date_key),
    CONSTRAINT fk_booking_student   FOREIGN KEY (student_key)       REFERENCES dim_student   (student_key),
    CONSTRAINT fk_booking_location  FOREIGN KEY (location_key)      REFERENCES dim_location  (location_key),
    CONSTRAINT fk_booking_timeslot  FOREIGN KEY (time_slot_key)     REFERENCES dim_time_slot (time_slot_key)
);
CREATE INDEX idx_fact_booking_date      ON fact_room_booking (booking_date_key);
CREATE INDEX idx_fact_booking_student   ON fact_room_booking (student_key);
CREATE INDEX idx_fact_booking_location  ON fact_room_booking (location_key);
CREATE INDEX idx_fact_booking_timeslot  ON fact_room_booking (time_slot_key);