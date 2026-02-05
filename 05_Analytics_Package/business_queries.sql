-- =====================================================================
-- business_queries.sql
-- Library Data Warehouse – Comprehensive Business Intelligence Queries
-- =====================================================================
-- This file contains 15+ SQL queries organized by complexity level
-- to answer all business questions from the formative assignment.
--
-- Query Categories:
--   LEVEL 1: Basic Reporting (Queries 1-5)
--   LEVEL 2: OLAP Operations (Queries 6-10)
--   LEVEL 3: Advanced Analytics (Queries 11-15)
-- =====================================================================

USE library_dw;

-- =====================================================================
-- LEVEL 1: BASIC REPORTING QUERIES (Required)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 1: Monthly Usage Trends Comparison
-- Compare physical books vs digital downloads vs room bookings month-over-month
-- Purpose: Identify overall library engagement trends across all services
-- ---------------------------------------------------------------------
SELECT 
    dd.year,
    dd.month_name,
    dd.month_num,
    COUNT(DISTINCT fbl.lending_key) AS physical_book_checkouts,
    COUNT(DISTINCT fdu.digital_key) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings,
    COUNT(DISTINCT fbl.lending_key) + 
    COUNT(DISTINCT fdu.digital_key) + 
    COUNT(DISTINCT frb.booking_key) AS total_library_activities
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.year, dd.month_name, dd.month_num
ORDER BY 
    dd.year, dd.month_num;


-- ---------------------------------------------------------------------
-- Query 2: Department Ranking by Total Library Usage
-- Rank departments by combined usage across all library services
-- Purpose: Identify which academic departments use library resources most
-- ---------------------------------------------------------------------
SELECT 
    ds.department_name,
    COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS rooms_booked,
    COUNT(DISTINCT fbl.lending_key) + 
    SUM(COALESCE(fdu.download_count, 0)) + 
    COUNT(DISTINCT frb.booking_key) AS total_usage_score,
    RANK() OVER (ORDER BY 
        COUNT(DISTINCT fbl.lending_key) + 
        SUM(COALESCE(fdu.download_count, 0)) + 
        COUNT(DISTINCT frb.booking_key) DESC
    ) AS usage_rank
FROM 
    dim_student ds
LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
WHERE 
    ds.student_type = 'Student'  -- Exclude walk-ins
GROUP BY 
    ds.department_name
ORDER BY 
    total_usage_score DESC;


-- ---------------------------------------------------------------------
-- Query 3: Peak Times for Study Room Bookings
-- Identify busiest time slots and days of week for room reservations
-- Purpose: Optimize room availability and staffing schedules
-- ---------------------------------------------------------------------
SELECT 
    dts.slot_period,
    dts.time_slot_name,
    dd.day_of_week,
    COUNT(frb.booking_key) AS total_bookings,
    ROUND(AVG(frb.duration_hours), 2) AS avg_booking_duration,
    SUM(frb.duration_hours) AS total_hours_booked,
    RANK() OVER (ORDER BY COUNT(frb.booking_key) DESC) AS popularity_rank
FROM 
    fact_room_booking frb
JOIN dim_time_slot dts ON frb.time_slot_key = dts.time_slot_key
JOIN dim_date dd ON frb.booking_date_key = dd.date_key
GROUP BY 
    dts.slot_period, dts.time_slot_name, dd.day_of_week
ORDER BY 
    total_bookings DESC, slot_period;


-- ---------------------------------------------------------------------
-- Query 4: Top 10 Most Popular Resources
-- Identify most borrowed books and downloaded digital resources
-- Purpose: Guide acquisition decisions and resource allocation
-- ---------------------------------------------------------------------
-- Top 10 Physical Books
SELECT 
    'Physical Book' AS resource_type,
    dr.resource_title,
    dr.resource_category,
    COUNT(fbl.lending_key) AS checkout_count,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_days,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS currently_outstanding
FROM 
    fact_book_lending fbl
JOIN dim_resource dr ON fbl.resource_key = dr.resource_key
GROUP BY 
    dr.resource_key, dr.resource_title, dr.resource_category
ORDER BY 
    checkout_count DESC
LIMIT 10;

-- Top 10 Digital Resources
SELECT 
    dr.resource_type,
    dr.resource_title,
    dr.resource_category,
    SUM(fdu.download_count) AS total_downloads,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    COUNT(DISTINCT fdu.student_key) AS unique_users
FROM 
    fact_digital_usage fdu
JOIN dim_resource dr ON fdu.resource_key = dr.resource_key
GROUP BY 
    dr.resource_key, dr.resource_type, dr.resource_title, dr.resource_category
ORDER BY 
    total_downloads DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- Query 5: Average Loan Duration by Department and Category
-- Calculate efficiency metrics for book circulation
-- Purpose: Identify departments with longest/shortest retention patterns
-- ---------------------------------------------------------------------
SELECT 
    ds.department_name,
    dr.resource_category,
    COUNT(fbl.lending_key) AS total_loans,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_duration,
    MIN(fbl.loan_duration_days) AS min_loan_days,
    MAX(fbl.loan_duration_days) AS max_loan_days,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS unreturned_books,
    ROUND(100.0 * SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS unreturned_percentage
FROM 
    fact_book_lending fbl
JOIN dim_student ds ON fbl.student_key = ds.student_key
JOIN dim_resource dr ON fbl.resource_key = dr.resource_key
WHERE 
    fbl.loan_duration_days IS NOT NULL
GROUP BY 
    ds.department_name, dr.resource_category
ORDER BY 
    ds.department_name, avg_loan_duration DESC;


-- =====================================================================
-- LEVEL 2: OLAP OPERATIONS (Required)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 6: DRILL-DOWN Analysis
-- Yearly → Quarterly → Monthly → Daily usage patterns
-- Purpose: Navigate from summary to detailed usage data
-- ---------------------------------------------------------------------
-- Step 1: Yearly Summary
SELECT 
    dd.year,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.year
ORDER BY 
    dd.year;

-- Step 2: Quarterly Breakdown (Drill-Down from Yearly)
SELECT 
    dd.year,
    dd.quarter,
    CONCAT('Q', dd.quarter, ' ', dd.year) AS quarter_label,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.year, dd.quarter
ORDER BY 
    dd.year, dd.quarter;

-- Step 3: Monthly Breakdown (Drill-Down from Quarterly)
SELECT 
    dd.year,
    dd.quarter,
    dd.month_name,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
WHERE 
    dd.year = 2024 AND dd.quarter = 1  -- Example: Drill into Q1 2024
GROUP BY 
    dd.year, dd.quarter, dd.month_num, dd.month_name
ORDER BY 
    dd.month_num;

-- Step 4: Daily Detail (Drill-Down from Monthly)
SELECT 
    dd.full_date,
    dd.day_of_week,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
WHERE 
    dd.year = 2024 AND dd.month_num = 3  -- Example: Drill into March 2024
GROUP BY 
    dd.full_date, dd.day_of_week
ORDER BY 
    dd.full_date;


-- ---------------------------------------------------------------------
-- Query 7: ROLL-UP Analysis
-- Aggregate daily room bookings → Weekly → Monthly summaries
-- Purpose: View progressively summarized data from detail to overview
-- ---------------------------------------------------------------------
-- Daily Room Bookings (Most Detailed)
SELECT 
    dd.full_date,
    dd.day_of_week,
    COUNT(frb.booking_key) AS bookings,
    SUM(frb.duration_hours) AS total_hours,
    ROUND(AVG(frb.duration_hours), 2) AS avg_duration
FROM 
    fact_room_booking frb
JOIN dim_date dd ON frb.booking_date_key = dd.date_key
GROUP BY 
    dd.full_date, dd.day_of_week
ORDER BY 
    dd.full_date;

-- Weekly Roll-Up
SELECT 
    dd.year,
    dd.week_of_year,
    MIN(dd.full_date) AS week_start,
    MAX(dd.full_date) AS week_end,
    COUNT(frb.booking_key) AS bookings,
    SUM(frb.duration_hours) AS total_hours,
    ROUND(AVG(frb.duration_hours), 2) AS avg_duration
FROM 
    fact_room_booking frb
JOIN dim_date dd ON frb.booking_date_key = dd.date_key
GROUP BY 
    dd.year, dd.week_of_year
ORDER BY 
    dd.year, dd.week_of_year;

-- Monthly Roll-Up
SELECT 
    dd.year,
    dd.month_name,
    COUNT(frb.booking_key) AS bookings,
    SUM(frb.duration_hours) AS total_hours,
    ROUND(AVG(frb.duration_hours), 2) AS avg_duration,
    COUNT(DISTINCT frb.student_key) AS unique_students,
    COUNT(DISTINCT frb.location_key) AS rooms_used
FROM 
    fact_room_booking frb
JOIN dim_date dd ON frb.booking_date_key = dd.date_key
GROUP BY 
    dd.year, dd.month_num, dd.month_name
ORDER BY 
    dd.year, dd.month_num;


-- ---------------------------------------------------------------------
-- Query 8: SLICING Operation
-- View data for a specific time period (Q1 2024 only)
-- Purpose: Isolate a single dimension value across all measures
-- ---------------------------------------------------------------------
SELECT 
    'Q1 2024 Library Usage Summary' AS report_title,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    COUNT(DISTINCT fbl.student_key) AS unique_book_borrowers,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT fdu.student_key) AS unique_digital_users,
    COUNT(DISTINCT frb.booking_key) AS room_bookings,
    COUNT(DISTINCT frb.student_key) AS unique_room_bookers,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_days,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    ROUND(AVG(frb.duration_hours), 2) AS avg_booking_hours
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
WHERE 
    dd.year = 2024 AND dd.quarter = 1;

-- Detailed Q1 2024 breakdown by month
SELECT 
    dd.month_name,
    ds.department_name,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
LEFT JOIN dim_student ds ON COALESCE(fbl.student_key, fdu.student_key, frb.student_key) = ds.student_key
WHERE 
    dd.year = 2024 AND dd.quarter = 1
GROUP BY 
    dd.month_num, dd.month_name, ds.department_name
ORDER BY 
    dd.month_num, ds.department_name;


-- ---------------------------------------------------------------------
-- Query 9: DICING Operation
-- Multi-dimensional analysis: Engineering students' digital downloads in March
-- Purpose: Filter on multiple dimensions simultaneously
-- ---------------------------------------------------------------------
SELECT 
    dd.full_date,
    dd.day_of_week,
    ds.student_id,
    dr.resource_type,
    dr.resource_category,
    dr.resource_title,
    fdu.download_count,
    fdu.duration_minutes,
    fdu.user_type
FROM 
    fact_digital_usage fdu
JOIN dim_date dd ON fdu.download_date_key = dd.date_key
JOIN dim_student ds ON fdu.student_key = ds.student_key
JOIN dim_resource dr ON fdu.resource_key = dr.resource_key
WHERE 
    ds.department_name = 'Engineering'
    AND dd.year = 2024
    AND dd.month_num = 3
ORDER BY 
    dd.full_date, fdu.download_count DESC;

-- Summary of the dice
SELECT 
    dr.resource_type,
    dr.resource_category,
    COUNT(fdu.digital_key) AS download_sessions,
    SUM(fdu.download_count) AS total_downloads,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_minutes,
    COUNT(DISTINCT ds.student_id) AS unique_students
FROM 
    fact_digital_usage fdu
JOIN dim_date dd ON fdu.download_date_key = dd.date_key
JOIN dim_student ds ON fdu.student_key = ds.student_key
JOIN dim_resource dr ON fdu.resource_key = dr.resource_key
WHERE 
    ds.department_name = 'Engineering'
    AND dd.year = 2024
    AND dd.month_num = 3
GROUP BY 
    dr.resource_type, dr.resource_category
ORDER BY 
    total_downloads DESC;


-- ---------------------------------------------------------------------
-- Query 10: PIVOT Analysis
-- Compare resource types across departments in matrix format
-- Purpose: Cross-tabular comparison of dimensions
-- ---------------------------------------------------------------------
SELECT 
    ds.department_name,
    SUM(CASE WHEN dr.resource_type = 'Physical Book' THEN 1 ELSE 0 END) AS physical_books,
    SUM(CASE WHEN dr.resource_type = 'E-book' THEN fdu.download_count ELSE 0 END) AS ebooks,
    SUM(CASE WHEN dr.resource_type = 'Journal' THEN fdu.download_count ELSE 0 END) AS journals,
    SUM(CASE WHEN dr.resource_type = 'Article' THEN fdu.download_count ELSE 0 END) AS articles,
    COUNT(DISTINCT frb.booking_key) AS room_bookings,
    COUNT(DISTINCT COALESCE(fbl.student_key, fdu.student_key, frb.student_key)) AS unique_users
FROM 
    dim_student ds
LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN dim_resource dr ON fbl.resource_key = dr.resource_key
LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
WHERE 
    ds.student_type = 'Student'
GROUP BY 
    ds.department_name
ORDER BY 
    ds.department_name;


-- =====================================================================
-- LEVEL 3: ADVANCED ANALYTICS (Bonus)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Query 11: Correlation Analysis
-- Do students who borrow more books also download more journals?
-- Purpose: Identify cross-platform usage patterns
-- ---------------------------------------------------------------------
WITH student_usage AS (
    SELECT 
        ds.student_key,
        ds.student_id,
        ds.department_name,
        COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
        SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
        COUNT(DISTINCT frb.booking_key) AS rooms_booked
    FROM 
        dim_student ds
    LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
    LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
    WHERE 
        ds.student_type = 'Student'
    GROUP BY 
        ds.student_key, ds.student_id, ds.department_name
)
SELECT 
    CASE 
        WHEN books_borrowed = 0 THEN 'No Books'
        WHEN books_borrowed BETWEEN 1 AND 3 THEN 'Low (1-3)'
        WHEN books_borrowed BETWEEN 4 AND 7 THEN 'Medium (4-7)'
        ELSE 'High (8+)'
    END AS book_borrowing_category,
    COUNT(*) AS student_count,
    ROUND(AVG(digital_downloads), 2) AS avg_digital_downloads,
    ROUND(AVG(rooms_booked), 2) AS avg_rooms_booked,
    MIN(digital_downloads) AS min_downloads,
    MAX(digital_downloads) AS max_downloads
FROM 
    student_usage
GROUP BY 
    book_borrowing_category
ORDER BY 
    FIELD(book_borrowing_category, 'No Books', 'Low (1-3)', 'Medium (4-7)', 'High (8+)');


-- ---------------------------------------------------------------------
-- Query 12: Predictive Insights
-- Forecast future resource needs based on historical trends
-- Purpose: Guide acquisition and capacity planning
-- ---------------------------------------------------------------------
-- Trend analysis by academic term
SELECT 
    dd.academic_term,
    dd.year,
    COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
    SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
    COUNT(DISTINCT frb.booking_key) AS room_bookings,
    -- Year-over-year growth (if multi-year data available)
    LAG(COUNT(DISTINCT fbl.lending_key)) OVER (PARTITION BY dd.academic_term ORDER BY dd.year) AS prev_year_books,
    ROUND(100.0 * (COUNT(DISTINCT fbl.lending_key) - 
        LAG(COUNT(DISTINCT fbl.lending_key)) OVER (PARTITION BY dd.academic_term ORDER BY dd.year)) / 
        NULLIF(LAG(COUNT(DISTINCT fbl.lending_key)) OVER (PARTITION BY dd.academic_term ORDER BY dd.year), 0), 2
    ) AS book_growth_pct
FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
GROUP BY 
    dd.academic_term, dd.year
ORDER BY 
    dd.year, FIELD(dd.academic_term, 'Spring', 'Summer', 'Fall');

-- Resource demand by category over time
SELECT 
    dd.year,
    dd.quarter,
    dr.resource_category,
    COUNT(fbl.lending_key) AS checkouts,
    ROUND(AVG(COUNT(fbl.lending_key)) OVER (
        PARTITION BY dr.resource_category 
        ORDER BY dd.year, dd.quarter 
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS moving_avg_3quarters
FROM 
    fact_book_lending fbl
JOIN dim_date dd ON fbl.checkout_date_key = dd.date_key
JOIN dim_resource dr ON fbl.resource_key = dr.resource_key
GROUP BY 
    dd.year, dd.quarter, dr.resource_category
ORDER BY 
    dr.resource_category, dd.year, dd.quarter;


-- ---------------------------------------------------------------------
-- Query 13: Anomaly Detection
-- Identify unusual patterns (sudden drops/spikes in usage)
-- Purpose: Alert stakeholders to significant changes
-- ---------------------------------------------------------------------
WITH daily_usage AS (
    SELECT 
        dd.full_date,
        dd.day_of_week,
        COUNT(DISTINCT fbl.lending_key) AS book_checkouts,
        SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
        COUNT(DISTINCT frb.booking_key) AS room_bookings,
        COUNT(DISTINCT fbl.lending_key) + 
        SUM(COALESCE(fdu.download_count, 0)) + 
        COUNT(DISTINCT frb.booking_key) AS total_activities
    FROM 
        dim_date dd
    LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
    LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
    LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key
    GROUP BY 
        dd.full_date, dd.day_of_week
),
usage_stats AS (
    SELECT 
        AVG(total_activities) AS mean_activities,
        STDDEV(total_activities) AS stddev_activities
    FROM 
        daily_usage
)
SELECT 
    du.full_date,
    du.day_of_week,
    du.total_activities,
    ROUND(us.mean_activities, 2) AS avg_daily_activities,
    ROUND(us.stddev_activities, 2) AS std_deviation,
    ROUND((du.total_activities - us.mean_activities) / NULLIF(us.stddev_activities, 0), 2) AS z_score,
    CASE 
        WHEN ABS((du.total_activities - us.mean_activities) / NULLIF(us.stddev_activities, 0)) > 2 
        THEN 'ANOMALY DETECTED'
        ELSE 'Normal'
    END AS status
FROM 
    daily_usage du
CROSS JOIN usage_stats us
WHERE 
    ABS((du.total_activities - us.mean_activities) / NULLIF(us.stddev_activities, 0)) > 2
ORDER BY 
    ABS((du.total_activities - us.mean_activities) / NULLIF(us.stddev_activities, 0)) DESC;


-- ---------------------------------------------------------------------
-- Query 14: Student Engagement Score
-- Comprehensive student activity scoring system
-- Purpose: Identify highly engaged vs at-risk students
-- ---------------------------------------------------------------------
WITH student_metrics AS (
    SELECT 
        ds.student_key,
        ds.student_id,
        ds.department_name,
        COUNT(DISTINCT fbl.lending_key) AS books_borrowed,
        SUM(COALESCE(fdu.download_count, 0)) AS digital_downloads,
        COUNT(DISTINCT frb.booking_key) AS rooms_booked,
        ROUND(AVG(fdu.duration_minutes), 1) AS avg_reading_time,
        COUNT(DISTINCT fbl.checkout_date_key) AS unique_borrow_days,
        COUNT(DISTINCT fdu.download_date_key) AS unique_download_days,
        COUNT(DISTINCT frb.booking_date_key) AS unique_booking_days
    FROM 
        dim_student ds
    LEFT JOIN fact_book_lending fbl ON ds.student_key = fbl.student_key
    LEFT JOIN fact_digital_usage fdu ON ds.student_key = fdu.student_key
    LEFT JOIN fact_room_booking frb ON ds.student_key = frb.student_key
    WHERE 
        ds.student_type = 'Student'
    GROUP BY 
        ds.student_key, ds.student_id, ds.department_name
)
SELECT 
    student_id,
    department_name,
    books_borrowed,
    digital_downloads,
    rooms_booked,
    unique_borrow_days + unique_download_days + unique_booking_days AS total_active_days,
    -- Engagement Score Calculation (weighted)
    (books_borrowed * 3) + 
    (digital_downloads * 1) + 
    (rooms_booked * 2) + 
    ((unique_borrow_days + unique_download_days + unique_booking_days) * 5) AS engagement_score,
    CASE 
        WHEN (books_borrowed * 3) + (digital_downloads * 1) + (rooms_booked * 2) + 
             ((unique_borrow_days + unique_download_days + unique_booking_days) * 5) >= 100 
        THEN 'Highly Engaged'
        WHEN (books_borrowed * 3) + (digital_downloads * 1) + (rooms_booked * 2) + 
             ((unique_borrow_days + unique_download_days + unique_booking_days) * 5) >= 50 
        THEN 'Moderately Engaged'
        WHEN (books_borrowed * 3) + (digital_downloads * 1) + (rooms_booked * 2) + 
             ((unique_borrow_days + unique_download_days + unique_booking_days) * 5) >= 20 
        THEN 'Low Engagement'
        ELSE 'At Risk'
    END AS engagement_category
FROM 
    student_metrics
ORDER BY 
    engagement_score DESC;


-- ---------------------------------------------------------------------
-- Query 15: Resource Utilization Efficiency
-- Measure how effectively library resources are being used
-- Purpose: Optimize resource allocation and identify underutilized assets
-- ---------------------------------------------------------------------
-- Room Utilization Efficiency
SELECT 
    dl.room_number,
    dl.floor_number,
    dl.room_capacity,
    COUNT(frb.booking_key) AS total_bookings,
    SUM(frb.duration_hours) AS total_hours_booked,
    ROUND(AVG(frb.duration_hours), 2) AS avg_booking_duration,
    -- Assuming 12 hours available per day (8AM-8PM) * 7 days * ~13 weeks per term
    ROUND(100.0 * SUM(frb.duration_hours) / (12 * 7 * 13), 2) AS utilization_percentage,
    CASE 
        WHEN 100.0 * SUM(frb.duration_hours) / (12 * 7 * 13) > 80 THEN 'Overbooked'
        WHEN 100.0 * SUM(frb.duration_hours) / (12 * 7 * 13) > 60 THEN 'Well Utilized'
        WHEN 100.0 * SUM(frb.duration_hours) / (12 * 7 * 13) > 30 THEN 'Underutilized'
        ELSE 'Severely Underutilized'
    END AS utilization_status
FROM 
    dim_location dl
LEFT JOIN fact_room_booking frb ON dl.location_key = frb.location_key
GROUP BY 
    dl.location_key, dl.room_number, dl.floor_number, dl.room_capacity
ORDER BY 
    utilization_percentage DESC;

-- Book Collection Circulation Rate
SELECT 
    dr.resource_category,
    COUNT(DISTINCT dr.resource_key) AS total_books_in_category,
    COUNT(fbl.lending_key) AS total_checkouts,
    ROUND(COUNT(fbl.lending_key) / COUNT(DISTINCT dr.resource_key), 2) AS circulation_rate,
    COUNT(DISTINCT fbl.student_key) AS unique_borrowers,
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_days,
    SUM(CASE WHEN fbl.is_returned = 0 THEN 1 ELSE 0 END) AS currently_checked_out
FROM 
    dim_resource dr
LEFT JOIN fact_book_lending fbl ON dr.resource_key = fbl.resource_key
WHERE 
    dr.resource_type = 'Physical Book'
GROUP BY 
    dr.resource_category
ORDER BY 
    circulation_rate DESC;


-- =====================================================================
-- BONUS QUERY 16: Executive KPI Dashboard Summary
-- Single query providing all key metrics for leadership
-- =====================================================================
SELECT 
    -- Overall Activity Metrics
    COUNT(DISTINCT fbl.lending_key) AS total_book_checkouts,
    COUNT(DISTINCT fbl.student_key) AS unique_book_borrowers,
    SUM(COALESCE(fdu.download_count, 0)) AS total_digital_downloads,
    COUNT(DISTINCT fdu.student_key) AS unique_digital_users,
    COUNT(DISTINCT frb.booking_key) AS total_room_bookings,
    COUNT(DISTINCT frb.student_key) AS unique_room_users,
    
    -- Efficiency Metrics
    ROUND(AVG(fbl.loan_duration_days), 1) AS avg_loan_duration_days,
    ROUND(100.0 * SUM(CASE WHEN fbl.is_returned = 1 THEN 1 ELSE 0 END) / COUNT(fbl.lending_key), 2) AS return_rate_pct,
    ROUND(AVG(fdu.duration_minutes), 1) AS avg_digital_reading_minutes,
    ROUND(AVG(frb.duration_hours), 2) AS avg_room_booking_hours,
    
    -- Engagement Metrics
    COUNT(DISTINCT COALESCE(fbl.student_key, fdu.student_key, frb.student_key)) AS total_unique_users,
    COUNT(DISTINCT dd.full_date) AS days_with_activity,
    
    -- Top Performers
    (SELECT department_name FROM dim_student ds
     JOIN fact_book_lending fbl2 ON ds.student_key = fbl2.student_key
     GROUP BY ds.department_name
     ORDER BY COUNT(*) DESC LIMIT 1) AS top_borrowing_dept,
     
    (SELECT department_name FROM dim_student ds
     JOIN fact_digital_usage fdu2 ON ds.student_key = fdu2.student_key
     GROUP BY ds.department_name
     ORDER BY SUM(fdu2.download_count) DESC LIMIT 1) AS top_digital_dept

FROM 
    dim_date dd
LEFT JOIN fact_book_lending fbl ON dd.date_key = fbl.checkout_date_key
LEFT JOIN fact_digital_usage fdu ON dd.date_key = fdu.download_date_key
LEFT JOIN fact_room_booking frb ON dd.date_key = frb.booking_date_key;


-- =====================================================================
-- END OF BUSINESS QUERIES
-- =====================================================================
-- Total Queries: 16+ covering all required levels
-- Usage: Execute queries individually or in sections based on analysis needs
-- =====================================================================