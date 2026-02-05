# Library Data Warehouse Dashboard User Guide

**University Library Analytics System**  
Version 1.0 | February 2026

---

## Table of Contents

1. [Introduction](#introduction)
2. [Executive Dashboard](#executive-dashboard)
3. [Department Dashboard](#department-dashboard)
4. [Operational Dashboard](#operational-dashboard)
5. [General Information & Best Practices](#general-information)
6. [Support & Contact](#support)

---

## Introduction

This guide provides comprehensive instructions for using the three Library Data Warehouse dashboards: **Executive Dashboard**, **Department Dashboard**, and **Operational Dashboard**. Each dashboard is designed to serve specific user roles and decision-making needs within the library system.

### Purpose & Benefits

- **Real-time Insights:** Monitor library activities across all services
- **Data-Driven Decisions:** Make informed decisions based on actual usage patterns
- **Resource Optimization:** Identify underutilized resources and peak usage times
- **Performance Tracking:** Monitor departmental and individual student engagement
- **Operational Efficiency:** Streamline daily operations with actionable metrics

---

## 1. Executive Dashboard

### Overview
The Executive Dashboard provides high-level Key Performance Indicators (KPIs) and strategic insights for library directors, administrators, and senior management. It offers a bird's-eye view of overall library performance across all services.

### Target Users
- Library Director
- Senior Administrators
- Board Members
- Strategic Planning Committee

### Key Metrics & Sections

| Metric | Description | Use Case |
|--------|-------------|----------|
| **Total Book Checkouts** | Count of all physical book loans | Track physical collection usage |
| **Digital Downloads** | Total e-book/journal downloads | Monitor digital adoption rate |
| **Room Bookings** | Number of study room reservations | Assess space utilization |
| **Unique Active Users** | Distinct students using any service | Measure overall engagement |
| **Avg Loan Duration** | Average days books are checked out | Evaluate circulation efficiency |
| **Return Rate** | Percentage of books returned on time | Monitor collection availability |

### How to Use the Executive Dashboard

**Step 1:** Open `executive_dashboard.xlsx` in Microsoft Excel or Google Sheets

**Step 2:** Review the KPI cards at the top for quick snapshot of current performance

**Step 3:** Analyze the Monthly Usage Trends chart to identify growth or decline patterns

**Step 4:** Check the Top Departments ranking to see which academic units use the library most

**Step 5:** Review Resource Type Distribution to understand user preferences

**Step 6:** Export charts for presentations by right-clicking on charts and selecting 'Save as Picture'

### Key Insights to Look For

✓ Month-over-month growth in total activities indicates increasing library engagement

✓ High return rates (>90%) suggest well-managed collection and user satisfaction

✓ Declining physical book checkouts vs rising digital downloads may indicate shifting user preferences

✓ Departments with low engagement may need targeted outreach programs

---

## 2. Department Dashboard

### Overview
The Department Dashboard provides detailed analytics for individual academic departments. It enables department heads and faculty coordinators to monitor their students' library usage patterns and identify engagement opportunities.

### Target Users
- Department Heads
- Faculty Coordinators
- Academic Advisors
- Program Directors

### Key Features

| Feature | Description |
|---------|-------------|
| **Department Selector** | Choose your department to view filtered data |
| **Student Activity Breakdown** | Individual student engagement levels with color coding |
| **Resource Category Preferences** | Most popular book categories in your department |
| **Engagement Scoring** | Automatic calculation: Highly Engaged, Moderate, Low, At Risk |
| **Visual Charts** | Bar charts showing category preferences at a glance |

### How to Use the Department Dashboard

**Step 1:** Open `department_dashboard.xlsx`

**Step 2:** Update cell B4 with your department name (e.g., 'Engineering', 'Computer Science')

**Step 3:** Review the 6 KPI cards showing your department's overall performance

**Step 4:** Scroll to the Student Activity Breakdown table to see individual student metrics

**Step 5:** Identify 'At Risk' students (shown in the Engagement Level column) for intervention

**Step 6:** Check Resource Category Preferences to inform collection development decisions

**Step 7:** Use the bar chart to quickly see which book categories are most popular

### Understanding Engagement Levels

| Level | Criteria | Recommended Action |
|-------|----------|-------------------|
| **Highly Engaged** | Total Activity ≥ 50 | Recognize and maintain engagement |
| **Moderately Engaged** | Total Activity 25-49 | Encourage continued participation |
| **Low Engagement** | Total Activity 10-24 | Send targeted resource recommendations |
| **At Risk** | Total Activity < 10 | Immediate outreach and support needed |

---

## 3. Operational Dashboard

### Overview
The Operational Dashboard is designed for day-to-day library management. It provides real-time status updates on room availability, overdue books, and hourly activity patterns to support operational staff in managing daily library operations efficiently.

### Target Users
- Circulation Desk Staff
- Operations Managers
- Study Room Coordinators
- Reference Librarians

### Current Status Indicators

The dashboard displays four critical real-time metrics:

- **Books Out:** Total number of books currently checked out (helps manage collection availability)
- **Overdue Books:** Number of books past their due date (requires follow-up action)
- **Active Rooms:** Fraction of study rooms currently occupied (e.g., 5/8 means 5 out of 8 rooms in use)
- **Today's Visitors:** Total unique library visitors today (foot traffic metric)

### Study Room Utilization Table

This table shows the real-time status of all study rooms:

- **Status Column:** Color-coded (Red = Occupied, Green = Available)
- **Current Booking:** Time range of active reservation
- **Next Available:** When the room will be free for next booking
- **Utilization %:** Overall room usage rate (helps identify underutilized spaces)

### Overdue Books Alert Section

The yellow-highlighted alert section lists all overdue books requiring immediate attention:

- **Warning Status:** Books 1-7 days overdue (send reminder email)
- **Critical Status:** Books 8+ days overdue (phone call + potential late fee)
- **Action Required:** Contact students listed using Student ID in column 2
- **Priority:** Sort by 'Days Overdue' column to address most critical cases first

### Peak Hours Analysis

The Peak Hours table helps optimize staffing schedules by showing activity levels throughout the day. Higher numbers indicate busier time slots requiring more staff coverage.

### How to Use the Operational Dashboard

- **Morning Check (9:00 AM):** Review overdue books and contact students
- **Mid-Day (12:00 PM):** Check room availability for afternoon bookings
- **Afternoon (3:00 PM):** Monitor active rooms and prepare for evening rush
- **End of Day (7:00 PM):** Update return statistics and plan next day staffing
- **Weekly Review:** Analyze peak hours data to optimize staff schedules

---

## 4. General Information & Best Practices

### Data Refresh Schedule

| Dashboard Type | Update Frequency | Refresh Time |
|----------------|------------------|--------------|
| **Executive Dashboard** | Daily | 6:00 AM |
| **Department Dashboard** | Daily | 6:00 AM |
| **Operational Dashboard** | Every 30 minutes | Real-time during library hours |

### Best Practices

- **Regular Review:** Check dashboards at consistent times to spot trends early
- **Data Export:** Save monthly snapshots for year-over-year comparisons
- **Collaboration:** Share insights with relevant stakeholders during meetings
- **Action-Oriented:** Use data to drive specific improvements, not just monitoring
- **Feedback Loop:** Report dashboard issues or enhancement requests to IT team

### Troubleshooting

| Issue | Solution |
|-------|----------|
| **Formulas showing #REF! error** | Do not delete rows/columns; contact IT to restore |
| **Charts not displaying** | Ensure Excel is updated to latest version |
| **Department filter not working** | Check spelling of department name in cell B4 |
| **Data seems outdated** | Check last refresh timestamp; contact IT if issue persists |
| **Cannot export charts** | Right-click chart → 'Save as Picture' → Choose format (PNG/JPG) |

### Dashboard File Locations

All dashboard files are located in the `06_Dashboards/` directory:

- `executive_dashboard.xlsx` - For library leadership
- `department_dashboard.xlsx` - For department heads
- `operational_dashboard.xlsx` - For daily operations staff

### Security & Access Control

- **Executive Dashboard:** Library Director, Senior Administrators (full access)
- **Department Dashboard:** Department Heads (department-filtered access)
- **Operational Dashboard:** All library staff (read-only for most users)

### Data Sources

All dashboards pull data from the Library Data Warehouse, which consolidates:
- Book Lending System (MySQL database)
- Digital Resources System (Excel files)
- Study Room Booking System (CSV exports)

Data is refreshed through automated ETL processes that clean, transform, and load data into the warehouse daily.

---

## 5. Support & Contact Information

For technical support, questions, or feature requests regarding the dashboards:

- **IT Help Desk:** libtech@university.edu | Ext: 5555
- **Data Analytics Team:** analytics@library.edu | Ext: 5556
- **Library Administration:** admin@library.edu | Ext: 5500
- **Emergency Issues:** Call Ext: 5555 (24/7 support available)

### Feedback & Improvement Requests

We continuously improve these dashboards based on user feedback. To suggest improvements:

1. Email analytics@library.edu with subject "Dashboard Enhancement Request"
2. Include: Which dashboard, specific issue/request, desired outcome
3. Attach screenshots if applicable
4. Expect response within 2 business days

### Training & Workshops

Monthly dashboard training sessions are offered:
- **First Tuesday:** Executive Dashboard for administrators
- **Second Tuesday:** Department Dashboard for faculty
- **Third Tuesday:** Operational Dashboard for staff
- **Fourth Tuesday:** Advanced features and custom reports

Register at: library.edu/training

---

## Appendix: Quick Reference Card

### Executive Dashboard
**Purpose:** Strategic oversight  
**Update:** Daily @ 6:00 AM  
**Key Metric:** Total Library Activities  

### Department Dashboard
**Purpose:** Department-level analysis  
**Update:** Daily @ 6:00 AM  
**Key Action:** Identify at-risk students  

### Operational Dashboard
**Purpose:** Daily operations  
**Update:** Every 30 minutes  
**Key Action:** Contact overdue borrowers  

---

**Dashboard User Guide | Version 1.0 | February 2026**  
University Library Data Warehouse Project | Confidential - Internal Use Only

For the most current version of this guide, visit: library.edu/dwdocs
