-- =====================================================================
-- 05_create_indexes.sql
-- Library Data Warehouse – Additional Composite Indexes
-- =====================================================================
-- Single-column indexes are already created inline with the tables.
-- This file adds COMPOSITE indexes that speed up the most common
-- OLAP patterns:
--   • Time-range filters combined with a dimension (e.g. all
--     bookings in Q1 for a single room).
--   • Department roll-ups across fact tables.
--   • Resource-type aggregations for digital usage.
-- =====================================================================

USE library_dw;

-- ── fact_book_lending ────────────────────────────────────────────────
-- "How many books did department X borrow in month Y?"
CREATE INDEX idx_lending_student_checkout
    ON fact_book_lending (student_key, checkout_date_key);

-- "Which books are currently outstanding?"
CREATE INDEX idx_lending_returned
    ON fact_book_lending (is_returned, checkout_date_key);

-- ── fact_digital_usage ───────────────────────────────────────────────
-- "Total downloads per faculty per month"
CREATE INDEX idx_digital_faculty_date
    ON fact_digital_usage (faculty_name, download_date_key);

-- "Downloads by user-type over time"
CREATE INDEX idx_digital_usertype_date
    ON fact_digital_usage (user_type, download_date_key);

-- ── fact_room_booking ────────────────────────────────────────────────
-- "Room utilisation by time-slot per week"
CREATE INDEX idx_booking_location_date_slot
    ON fact_room_booking (location_key, booking_date_key, time_slot_key);

-- "All bookings by a student (for student-level drill-down)"
CREATE INDEX idx_booking_student_date
    ON fact_room_booking (student_key, booking_date_key);

-- "Purpose breakdown per room"
CREATE INDEX idx_booking_location_purpose
    ON fact_room_booking (location_key, purpose);

-- ── dim_date (extra composite for term+quarter pivots) ──────────────
CREATE INDEX idx_dim_date_term_month
    ON dim_date (academic_term, year, month_num);