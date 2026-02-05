-- =====================================================================
-- 06_create_views.sql
-- Library Data Warehouse – Analytical Views
-- =====================================================================
-- This file creates reusable views that:
--   • Simplify complex joins across fact and dimension tables
--   • Pre-aggregate common metrics for dashboards
--   • Provide business-friendly column names
--   • Enable faster query development
--   • Support role-based access control (RBAC)
--
-- View Categories:
--   1. Integration Views (fact + dimension joins)
--   2. Aggregated Summary Views (pre-calculated metrics)
--   3. Department-Specific Views (for RBAC)
--   4. Analytical Views (advanced metrics)
-- =====================================================================

USE library_dw;

-- =====================================================================
-- SECTION 1: INTEGRATION VIEWS
-- Purpose: Join fact tables with dimensions for easy querying
-- =====================================================================

-- ---------------------------------------------------------------------
-- View 1: vw_book_lending_details
-- Complete book lending information with all dimension details
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_book_lending_details;
CREATE VIEW vw_book_lending_details AS
SELECT 
    -- Fact table metrics
    fbl.lending_key,
    fbl.transaction_id,
    fbl.loan_duration_days,
    fbl.is_returned,
    
    -- Checkout date dimension
    dd_checkout.full_date AS checkout_date,
    dd_checkout.day_of_week AS checkout_day,
    dd_checkout.month_name AS checkout_month,
    dd_checkout.quarter AS checkout_quarter,
    dd_checkout.year AS checkout_year,
    dd_checkout.academic_term AS checkout_term,
    dd_checkout.is_weekend AS checkout_is_weekend,
    
    -- Return date dimension
    dd_return.full_date AS return_date,
    dd_return.day_of_week AS return_day,
    dd_return.month_name AS return_month,
    dd_return.year AS return_year,
    
    -- Student dimension
    ds.student_id,
    ds.student_type,
    ds.department_code,
    ds.department_name,
    ds.enrollment_year,
    
    -- Resource dimension
    dr.resource_id AS book_isbn,
    dr.resource_type,
    dr.resource_category AS book_category,
    dr.resource_title AS book_title,
    
    -- Derived fields
    CASE 
        WHEN fbl.is_returned = 0 THEN 'Outstanding'
        WHEN fbl.loan_duration_days <= 7 THEN 'Quick Return'
        WHEN fbl.loan_duration_days <= 14 THEN 'Standard'
        WHEN fbl.loan_duration_days <= 21 THEN 'Extended'
        ELSE 'Overdue'
    END AS loan_status,
    
    DATEDIFF(CURDATE(), dd_checkout.full_date) AS days_since_checkout
    
FROM 
    fact_book_lending fbl
    JOIN dim_date dd_checkout ON fbl.checkout_date_key = dd_checkout.date_key
    LEFT JOIN dim_date dd_return ON fbl.return_date_key = dd_return.date_key
    JOIN dim_student ds ON fbl.student_key = ds.student_key
    JOIN dim_resource dr ON fbl.resource_key = dr.resource_key;


-- ---------------------------------------------------------------------
-- View 2: vw_digital_usage_details
-- Complete digital resource usage with all dimension details
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_digital_usage_details;
CREATE VIEW vw_digital_usage_details AS
SELECT 
    -- Fact table metrics
    fdu.digital_key,
    fdu.download_count,
    fdu.duration_minutes,
    fdu.user_type,
    fdu.faculty_name,
    
    -- Date dimension
    dd.full_date AS download_date,
    dd.day_of_week,
    dd.month_name,
    dd.month_num,
    dd.quarter,
    dd.year,
    dd.academic_term,
    dd.is_weekend,
    
    -- Student dimension (may be NULL for staff/faculty)
    ds.student_id,
    ds.student_type,
    ds.department_code,
    ds.department_name,
    
    -- Resource dimension
    dr.resource_id AS digital_resource_id,
    dr.resource_type,
    dr.resource_category,
    dr.resource_title,
    
    -- Derived fields
    CASE 
        WHEN fdu.duration_minutes IS NULL THEN 'Unknown'
        WHEN fdu.duration_minutes < 15 THEN 'Quick Browse'
        WHEN fdu.duration_minutes < 60 THEN 'Standard Reading'
        WHEN fdu.duration_minutes < 120 THEN 'Extended Reading'
        ELSE 'Deep Study'
    END AS reading_intensity,
    
    ROUND(fdu.download_count * COALESCE(fdu.duration_minutes, 30), 2) AS usage_score
    
FROM 
    fact_digital_usage fdu
    JOIN dim_date dd ON fdu.download_date_key = dd.date_key
    LEFT JOIN dim_student ds ON fdu.student_key = ds.student_key
    JOIN dim_resource dr ON fdu.resource_key = dr.resource_key;


-- ---------------------------------------------------------------------
-- View 3: vw_room_booking_details
-- Complete room booking information with all dimension details
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_room_booking_details;
CREATE VIEW vw_room_booking_details AS
SELECT 
    -- Fact table metrics
    frb.booking_key,
    frb.booking_id,
    frb.duration_hours,
    frb.purpose,
    
    -- Date dimension
    dd.full_date AS booking_date,
    dd.day_of_week,
    dd.month_name,
    dd.month_num,
    dd.quarter,
    dd.year,
    dd.academic_term,
    dd.is_weekend,
    
    -- Student dimension
    ds.student_id,
    ds.student_type,
    ds.department_code,
    ds.department_name,
    
    -- Location dimension
    dl.room_number,
    dl.floor_number,
    dl.building_name,
    dl.room_capacity,
    dl.room_type,
    
    -- Time slot dimension
    dts.time_slot_name,
    dts.slot_period,
    dts.start_time,
    dts.end_time,
    
    -- Derived fields
    CASE 
        WHEN ds.student_id = 'WALKIN-000' THEN 'Walk-in'
        ELSE 'Registered Student'
    END AS booking_type,
    
    CASE 
        WHEN frb.duration_hours >= 3.0 THEN 'Long Session'
        WHEN frb.duration_hours >= 2.0 THEN 'Medium Session'
        ELSE 'Short Session'
    END AS session_length
    
FROM 
    fact_room_booking frb
    JOIN dim_date dd ON frb.booking_date_key = dd.date_key
    JOIN dim_student ds ON frb.student_key = ds.student_key
    JOIN dim_location dl ON frb.location_key = dl.location_key
    JOIN dim_time_slot dts ON frb.time_slot_key = dts.time_slot_key;


-- =====================================================================
-- SECTION 2: AGGREGATED SUMMARY VIEWS
-- Purpose: Pre-calculated metrics for dashboards and reports
-- =====================================================================

-- ---------------------------------------------------------------------
-- View 4: vw_monthly_usage_summary
-- Monthly aggregated metrics across all library services
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_monthly_usage_summary;
CREATE VIEW vw_monthly_usage_summary AS
SELECT 
    dd.year,
    dd.month_num,
    dd.month_name,
    dd.quarter,
    dd.academic_term,
    
    -- Book lending metrics
    COUNT(DISTINCT fbl.lending_key) AS total_book_checkouts,
    COUNT(DISTINCT fbl.student_key) AS unique_book_borrowers,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_duration,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS books_outstanding,
    
    -- Digital usage metrics
    COUNT(DISTINCT fdu.digital_key) AS total_download_sessions,
    SUM(COALESCE(fdu.download_count, 0)) AS total_downloads,
    COUNT(DISTINCT fdu.student_key) AS unique_digital_users,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    
    -- Room booking metrics
    COUNT(DISTINCT frb.booking_key) AS total_room_bookings,
    COUNT(DISTINCT frb.student_key) AS unique_room_bookers,
    SUM(frb.duration_hours) AS total_room_hours,
    ROUND(AVG(frb.duration_hours), 2) AS avg_booking_duration,
    
    -- Overall engagement
    COUNT(DISTINCT COALESCE(fbl.student_key, fdu.student_key, frb.student_key)) AS total_unique_users,
    COUNT(DISTINCT fbl.lending_key) + 
    SUM(COALESCE(fdu.download_count, 0)) + 
    COUNT(DISTINCT frb.booking_key) AS total_library_activities
    
FROM 
    dim_date dd
    LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
    LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
    LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.year, dd.month_num, dd.month_name, dd.quarter, dd.academic_term
ORDER BY 
    dd.year, dd.month_num;


-- ---------------------------------------------------------------------
-- View 5: vw_department_usage_summary
-- Department-level aggregated metrics
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_department_usage_summary;
CREATE VIEW vw_department_usage_summary AS
SELECT 
    ds.department_name,
    ds.department_code,
    
    -- Student count
    COUNT(DISTINCT ds.student_key) AS total_students,
    
    -- Book lending metrics
    COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_days,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS books_currently_out,
    
    -- Digital usage metrics
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    
    -- Room booking metrics
    COUNT(DISTINCT frb.booking_key) AS rooms_booked,
    SUM(frb.duration_hours) AS total_room_hours,
    
    -- Engagement score (weighted combination)
    (COUNT(DISTINCT fbl.lending_key) * 3) + 
    (SUM(COALESCE(fdu.download_count, 0)) * 1) + 
    (COUNT(DISTINCT frb.booking_key) * 2) AS engagement_score,
    
    -- Per-student averages
    ROUND(COUNT(DISTINCT fbl.lending_key) / NULLIF(COUNT(DISTINCT ds.student_key), 0), 2) AS books_per_student,
    ROUND(SUM(COALESCE(fdu.download_count, 0)) / NULLIF(COUNT(DISTINCT ds.student_key), 0), 2) AS downloads_per_student
    
FROM 
    dim_student ds
    LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
    LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
WHERE 
    ds.student_type = 'Student'
GROUP BY 
    ds.department_name, ds.department_code
ORDER BY 
    engagement_score DESC;


-- ---------------------------------------------------------------------
-- View 6: vw_resource_popularity
-- Resource usage metrics (books and digital)
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_resource_popularity;
CREATE VIEW vw_resource_popularity AS
SELECT 
    dr.resource_id,
    dr.resource_type,
    dr.resource_category,
    dr.resource_title,
    
    -- Book-specific metrics
    COUNT(DISTINCT fbl.lending_key) AS times_borrowed,
    COUNT(DISTINCT fbl.student_key) AS unique_borrowers,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_duration,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS currently_checked_out,
    
    -- Digital-specific metrics
    SUM(COALESCE(fdu.download_count, 0)) AS total_downloads,
    COUNT(DISTINCT fdu.student_key) AS unique_downloaders,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    
    -- Combined popularity score
    COUNT(DISTINCT fbl.lending_key) + 
    SUM(COALESCE(fdu.download_count, 0)) AS popularity_score,
    
    -- Last activity
    GREATEST(
        COALESCE(MAX(dd_checkout.full_date), '1900-01-01'),
        COALESCE(MAX(dd_download.full_date), '1900-01-01')
    ) AS last_used_date
    
FROM 
    dim_resource dr
    LEFT JOIN fact_book_lending fbl ON dr.resource_key = fbl.resource_key
    LEFT JOIN dim_date dd_checkout ON fbl.checkout_date_key = dd_checkout.date_key
    LEFT JOIN fact_digital_usage fdu ON dr.resource_key = fdu.resource_key
    LEFT JOIN dim_date dd_download ON fdu.download_date_key = dd_download.date_key
GROUP BY 
    dr.resource_key, dr.resource_id, dr.resource_type, 
    dr.resource_category, dr.resource_title
ORDER BY 
    popularity_score DESC;


-- ---------------------------------------------------------------------
-- View 7: vw_room_utilization
-- Room-by-room utilization metrics
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_room_utilization;
CREATE VIEW vw_room_utilization AS
SELECT 
    dl.room_number,
    dl.floor_number,
    dl.building_name,
    dl.room_capacity,
    dl.room_type,
    
    -- Booking metrics
    COUNT(frb.booking_key) AS total_bookings,
    SUM(frb.duration_hours) AS total_hours_booked,
    ROUND(AVG(frb.duration_hours), 2) AS avg_booking_duration,
    COUNT(DISTINCT frb.student_key) AS unique_users,
    
    -- Purpose breakdown
    SUM(CASE WHEN frb.purpose = 'Study' THEN 1 ELSE 0 END) AS study_bookings,
    SUM(CASE WHEN frb.purpose = 'Group Project' THEN 1 ELSE 0 END) AS group_project_bookings,
    SUM(CASE WHEN frb.purpose = 'Meeting' THEN 1 ELSE 0 END) AS meeting_bookings,
    SUM(CASE WHEN frb.purpose = 'Presentation' THEN 1 ELSE 0 END) AS presentation_bookings,
    SUM(CASE WHEN frb.purpose = 'Research' THEN 1 ELSE 0 END) AS research_bookings,
    
    -- Time slot breakdown
    SUM(CASE WHEN dts.slot_period = 'Morning' THEN 1 ELSE 0 END) AS morning_bookings,
    SUM(CASE WHEN dts.slot_period = 'Afternoon' THEN 1 ELSE 0 END) AS afternoon_bookings,
    SUM(CASE WHEN dts.slot_period = 'Evening' THEN 1 ELSE 0 END) AS evening_bookings,
    
    -- Utilization rate (assuming 12 hours/day * 7 days/week * 13 weeks/term)
    ROUND(100.0 * SUM(frb.duration_hours) / (12 * 7 * 13), 2) AS utilization_percentage,
    
    -- Last booking
    MAX(dd.full_date) AS last_booking_date
    
FROM 
    dim_location dl
    LEFT JOIN fact_room_booking frb ON dl.location_key = frb.location_key
    LEFT JOIN dim_time_slot dts ON frb.time_slot_key = dts.time_slot_key
    LEFT JOIN dim_date dd ON frb.booking_date_key = dd.date_key
GROUP BY 
    dl.location_key, dl.room_number, dl.floor_number, 
    dl.building_name, dl.room_capacity, dl.room_type
ORDER BY 
    utilization_percentage DESC;


-- ---------------------------------------------------------------------
-- View 8: vw_student_activity_profile
-- Individual student activity summary
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_student_activity_profile;
CREATE VIEW vw_student_activity_profile AS
SELECT 
    ds.student_id,
    ds.student_type,
    ds.department_code,
    ds.department_name,
    ds.enrollment_year,
    
    -- Book borrowing activity
    COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_duration,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS books_currently_out,
    COUNT(DISTINCT fbl.checkout_date_key) AS unique_borrow_days,
    
    -- Digital usage activity
    SUM(COALESCE(fdu.download_count, 0)) AS total_downloads,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    COUNT(DISTINCT fdu.download_date_key) AS unique_download_days,
    
    -- Room booking activity
    COUNT(DISTINCT frb.booking_key) AS rooms_booked,
    SUM(frb.duration_hours) AS total_room_hours,
    COUNT(DISTINCT frb.booking_date_key) AS unique_booking_days,
    
    -- Overall engagement
    COUNT(DISTINCT fbl.checkout_date_key) + 
    COUNT(DISTINCT fdu.download_date_key) + 
    COUNT(DISTINCT frb.booking_date_key) AS total_active_days,
    
    -- Engagement score (weighted)
    (COUNT(DISTINCT fbl.lending_key) * 3) + 
    (SUM(COALESCE(fdu.download_count, 0)) * 1) + 
    (COUNT(DISTINCT frb.booking_key) * 2) + 
    ((COUNT(DISTINCT fbl.checkout_date_key) + 
      COUNT(DISTINCT fdu.download_date_key) + 
      COUNT(DISTINCT frb.booking_date_key)) * 5) AS engagement_score,
    
    -- Categorization
    CASE 
        WHEN (COUNT(DISTINCT fbl.lending_key) * 3) + 
             (SUM(COALESCE(fdu.download_count, 0)) * 1) + 
             (COUNT(DISTINCT frb.booking_key) * 2) + 
             ((COUNT(DISTINCT fbl.checkout_date_key) + 
               COUNT(DISTINCT fdu.download_date_key) + 
               COUNT(DISTINCT frb.booking_date_key)) * 5) >= 100 
        THEN 'Highly Engaged'
        WHEN (COUNT(DISTINCT fbl.lending_key) * 3) + 
             (SUM(COALESCE(fdu.download_count, 0)) * 1) + 
             (COUNT(DISTINCT frb.booking_key) * 2) + 
             ((COUNT(DISTINCT fbl.checkout_date_key) + 
               COUNT(DISTINCT fdu.download_date_key) + 
               COUNT(DISTINCT frb.booking_date_key)) * 5) >= 50 
        THEN 'Moderately Engaged'
        WHEN (COUNT(DISTINCT fbl.lending_key) * 3) + 
             (SUM(COALESCE(fdu.download_count, 0)) * 1) + 
             (COUNT(DISTINCT frb.booking_key) * 2) + 
             ((COUNT(DISTINCT fbl.checkout_date_key) + 
               COUNT(DISTINCT fdu.download_date_key) + 
               COUNT(DISTINCT frb.booking_date_key)) * 5) >= 20 
        THEN 'Low Engagement'
        ELSE 'At Risk'
    END AS engagement_level,
    
    -- Last activity date
    GREATEST(
        COALESCE(MAX(dd_checkout.full_date), '1900-01-01'),
        COALESCE(MAX(dd_download.full_date), '1900-01-01'),
        COALESCE(MAX(dd_booking.full_date), '1900-01-01')
    ) AS last_activity_date
    
FROM 
    dim_student ds
    LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN dim_date dd_checkout ON fbl.checkout_date_key = dd_checkout.date_key
    LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
    LEFT JOIN dim_date dd_download ON fdu.download_date_key = dd_download.date_key
    LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
    LEFT JOIN dim_date dd_booking ON frb.booking_date_key = dd_booking.date_key
WHERE 
    ds.student_type = 'Student'
GROUP BY 
    ds.student_key, ds.student_id, ds.student_type, 
    ds.department_code, ds.department_name, ds.enrollment_year
ORDER BY 
    engagement_score DESC;


-- =====================================================================
-- SECTION 3: DEPARTMENT-SPECIFIC VIEWS (for RBAC)
-- Purpose: Restrict access to department-specific data
-- =====================================================================

-- ---------------------------------------------------------------------
-- View 9: vw_cs_department_data
-- Computer Science department-only view (example for RBAC)
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_cs_department_data;
CREATE VIEW vw_cs_department_data AS
SELECT 
    -- Student info
    ds.student_id,
    ds.department_name,
    
    -- Book activity
    COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
    
    -- Digital activity
    SUM(COALESCE(fdu.download_count, 0)) AS downloads,
    
    -- Room activity
    COUNT(DISTINCT frb.booking_key) AS rooms_booked
    
FROM 
    dim_student ds
    LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
    LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
WHERE 
    ds.department_name = 'Computer Science'
GROUP BY 
    ds.student_key, ds.student_id, ds.department_name;


-- ---------------------------------------------------------------------
-- View 10: vw_engineering_department_data
-- Engineering department-only view (example for RBAC)
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_engineering_department_data;
CREATE VIEW vw_engineering_department_data AS
SELECT 
    -- Student info
    ds.student_id,
    ds.department_name,
    
    -- Book activity
    COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
    
    -- Digital activity
    SUM(COALESCE(fdu.download_count, 0)) AS downloads,
    
    -- Room activity
    COUNT(DISTINCT frb.booking_key) AS rooms_booked
    
FROM 
    dim_student ds
    LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
    LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
WHERE 
    ds.department_name = 'Engineering'
GROUP BY 
    ds.student_key, ds.student_id, ds.department_name;


-- =====================================================================
-- SECTION 4: ANALYTICAL VIEWS
-- Purpose: Advanced analytics and KPIs
-- =====================================================================

-- ---------------------------------------------------------------------
-- View 11: vw_daily_activity_metrics
-- Daily activity tracking for trend analysis
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_daily_activity_metrics;
CREATE VIEW vw_daily_activity_metrics AS
SELECT 
    dd.full_date,
    dd.day_of_week,
    dd.month_name,
    dd.year,
    dd.quarter,
    dd.academic_term,
    dd.is_weekend,
    
    -- Daily counts
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings,
    
    -- Unique users
    COUNT(DISTINCT COALESCE(fbl.student_key, fdu.student_key, frb.student_key)) AS unique_users,
    
    -- Total activities
    COUNT(DISTINCT fbl.lending_key) + 
    SUM(COALESCE(fdu.download_count, 0)) + 
    COUNT(DISTINCT frb.booking_key) AS total_activities,
    
    -- Moving averages (7-day)
    AVG(COUNT(DISTINCT fbl.lending_key)) OVER (
        ORDER BY dd.full_date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS book_7day_avg,
    
    AVG(SUM(COALESCE(fdu.download_count, 0))) OVER (
        ORDER BY dd.full_date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS digital_7day_avg,
    
    AVG(COUNT(DISTINCT frb.booking_key)) OVER (
        ORDER BY dd.full_date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS room_7day_avg
    
FROM 
    dim_date dd
    LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
    LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
    LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.date_key, dd.full_date, dd.day_of_week, dd.month_name, 
    dd.year, dd.quarter, dd.academic_term, dd.is_weekend
ORDER BY 
    dd.full_date;


-- ---------------------------------------------------------------------
-- View 12: vw_resource_category_performance
-- Resource category analysis
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_resource_category_performance;
CREATE VIEW vw_resource_category_performance AS
SELECT 
    dr.resource_category,
    dr.resource_type,
    
    -- Resource counts
    COUNT(DISTINCT dr.resource_key) AS total_resources,
    
    -- Usage metrics
    COUNT(DISTINCT fbl.lending_key) AS total_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS total_downloads,
    
    -- User engagement
    COUNT(DISTINCT fbl.student_key) AS unique_borrowers,
    COUNT(DISTINCT fdu.student_key) AS unique_downloaders,
    
    -- Efficiency metrics
    ROUND(COUNT(DISTINCT fbl.lending_key) / NULLIF(COUNT(DISTINCT dr.resource_key), 0), 2) AS circulation_rate,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_days,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    
    -- Popularity score
    COUNT(DISTINCT fbl.lending_key) + 
    SUM(COALESCE(fdu.download_count, 0)) AS category_popularity_score
    
FROM 
    dim_resource dr
    LEFT JOIN fact_book_lending fbl ON dr.resource_key = fbl.resource_key
    LEFT JOIN fact_digital_usage fdu ON dr.resource_key = fdu.resource_key
GROUP BY 
    dr.resource_category, dr.resource_type
ORDER BY 
    category_popularity_score DESC;


-- ---------------------------------------------------------------------
-- View 13: vw_peak_usage_times
-- Identify peak usage patterns by day and time
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_peak_usage_times;
CREATE VIEW vw_peak_usage_times AS
SELECT 
    dd.day_of_week,
    dts.slot_period,
    dts.time_slot_name,
    
    -- Booking counts
    COUNT(frb.booking_key) AS total_bookings,
    SUM(frb.duration_hours) AS total_hours,
    ROUND(AVG(frb.duration_hours), 2) AS avg_duration,
    
    -- User counts
    COUNT(DISTINCT frb.student_key) AS unique_users,
    
    -- Purpose breakdown
    SUM(CASE WHEN frb.purpose = 'Study' THEN 1 ELSE 0 END) AS study_count,
    SUM(CASE WHEN frb.purpose = 'Group Project' THEN 1 ELSE 0 END) AS group_project_count,
    SUM(CASE WHEN frb.purpose = 'Meeting' THEN 1 ELSE 0 END) AS meeting_count,
    
    -- Rankings
    RANK() OVER (ORDER BY COUNT(frb.booking_key) DESC) AS popularity_rank
    
FROM 
    fact_room_booking frb
    JOIN dim_date dd ON frb.booking_date_key = dd.date_key
    JOIN dim_time_slot dts ON frb.time_slot_key = dts.time_slot_key
GROUP BY 
    dd.day_of_week, dts.slot_period, dts.time_slot_name
ORDER BY 
    total_bookings DESC;


-- ---------------------------------------------------------------------
-- View 14: vw_executive_dashboard_kpis
-- High-level KPIs for executive dashboard
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_executive_dashboard_kpis;
CREATE VIEW vw_executive_dashboard_kpis AS
SELECT 
    -- Overall metrics
    COUNT(DISTINCT fbl.lending_key) AS total_book_checkouts,
    COUNT(DISTINCT fbl.student_key) AS unique_book_borrowers,
    SUM(COALESCE(fdu.download_count, 0)) AS total_digital_downloads,
    COUNT(DISTINCT fdu.student_key) AS unique_digital_users,
    COUNT(DISTINCT frb.booking_key) AS total_room_bookings,
    COUNT(DISTINCT frb.student_key) AS unique_room_users,
    
    -- Engagement metrics
    COUNT(DISTINCT COALESCE(fbl.student_key, fdu.student_key, frb.student_key)) AS total_unique_users,
    
    -- Efficiency metrics
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_duration,
    ROUND(100.0 * SUM(CASE WHEN fbl.is_returned = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(fbl.lending_key), 0), 2) AS return_rate_pct,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_digital_reading_minutes,
    ROUND(AVG(frb.duration_hours), 2) AS avg_room_booking_hours,
    
    -- Current status
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS books_currently_outstanding,
    COUNT(DISTINCT dd.full_date) AS days_with_activity,
    
    -- Date range
    MIN(dd.full_date) AS data_start_date,
    MAX(dd.full_date) AS data_end_date
    
FROM 
    dim_date dd
    LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
    LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
    LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key;


-- ---------------------------------------------------------------------
-- View 15: vw_weekend_vs_weekday_usage
-- Compare weekend vs weekday library usage patterns
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS vw_weekend_vs_weekday_usage;
CREATE VIEW vw_weekend_vs_weekday_usage AS
SELECT 
    CASE WHEN dd.is_weekend = 1 THEN 'Weekend' ELSE 'Weekday' END AS day_type,
    
    -- Book metrics
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_days,
    
    -- Digital metrics
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    
    -- Room metrics
    COUNT(DISTINCT frb.booking_key) AS room_bookings,
    ROUND(AVG(frb.duration_hours), 2) AS avg_booking_hours,
    
    -- User counts
    COUNT(DISTINCT COALESCE(fbl.student_key, fdu.student_key, frb.student_key)) AS unique_users,
    
    -- Per-day averages
    ROUND(COUNT(DISTINCT fbl.lending_key) / NULLIF(COUNT(DISTINCT dd.full_date), 0), 2) AS avg_checkouts_per_day,
    ROUND(SUM(COALESCE(fdu.download_count, 0)) / NULLIF(COUNT(DISTINCT dd.full_date), 0), 2) AS avg_downloads_per_day,
    ROUND(COUNT(DISTINCT frb.booking_key) / NULLIF(COUNT(DISTINCT dd.full_date), 0), 2) AS avg_bookings_per_day
    
FROM 
    dim_date dd
    LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
    LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
    LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.is_weekend
ORDER BY 
    dd.is_weekend;


-- =====================================================================
-- USAGE EXAMPLES & DOCUMENTATION
-- =====================================================================

/*
EXAMPLE QUERIES USING VIEWS:

-- 1. Get all book lending details for Computer Science students
SELECT * FROM vw_book_lending_details
WHERE department_name = 'Computer Science'
ORDER BY checkout_date DESC;

-- 2. View monthly trends
SELECT * FROM vw_monthly_usage_summary
ORDER BY year DESC, month_num DESC;

-- 3. Find top departments by engagement
SELECT * FROM vw_department_usage_summary
ORDER BY engagement_score DESC
LIMIT 10;

-- 4. Check most popular resources
SELECT * FROM vw_resource_popularity
WHERE popularity_score > 10
ORDER BY popularity_score DESC;

-- 5. Room utilization analysis
SELECT * FROM vw_room_utilization
WHERE utilization_percentage < 50;

-- 6. Student engagement levels
SELECT engagement_level, COUNT(*) as student_count
FROM vw_student_activity_profile
GROUP BY engagement_level;

-- 7. Executive dashboard
SELECT * FROM vw_executive_dashboard_kpis;

-- 8. Daily activity trends
SELECT full_date, total_activities, book_7day_avg
FROM vw_daily_activity_metrics
ORDER BY full_date DESC
LIMIT 30;

-- 9. Weekend vs Weekday comparison
SELECT * FROM vw_weekend_vs_weekday_usage;

-- 10. Peak usage times
SELECT * FROM vw_peak_usage_times
WHERE popularity_rank <= 10;
*/

-- =====================================================================
-- END OF VIEWS CREATION
-- =====================================================================
-- Total Views: 15 covering all major analytical needs
-- Categories: Integration (3), Summary (5), RBAC (2), Analytics (5)
-- =====================================================================