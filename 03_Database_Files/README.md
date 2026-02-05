# 03_Database_Files – How to Set Up the Data Warehouse

## Folder contents

| # | File | What it does |
|---|------|--------------|
| 1 | `01_create_database.sql` | Creates the `library_dw` database and the **3 staging tables** (raw columns, no constraints) |
| 2 | `02_etl_pipeline.py` | Python ETL: reads source files → cleans → loads staging + dimensions + facts into MySQL |
| 3 | `03_create_dimension_tables.sql` | Creates **5 dimension tables** with surrogate keys and indexes |
| 4 | `04_create_fact_tables.sql` | Creates **3 fact tables** with FK constraints pointing to the dimensions |
| 5 | `05_create_indexes.sql` | Adds composite indexes for common OLAP queries |
| 6 | `sample_data.sql` | Static SQL INSERTs for every table (use this if you don't want to run the Python script) |

---

## Option A – Pure SQL (no Python needed)

Run the files **in this exact order** in MySQL Workbench or the CLI:

```sql
source 01_create_database.sql;   -- database + staging tables
source 03_create_dimension_tables.sql;  -- dim_date, dim_student, dim_resource, dim_location, dim_time_slot
source 04_create_fact_tables.sql;       -- fact_book_lending, fact_digital_usage, fact_room_booking
source 05_create_indexes.sql;           -- composite indexes
source sample_data.sql;                 -- all INSERT statements
```

---

## Option B – Python ETL (recommended)

1. Run the SQL structure first (no data yet):

```sql
source 01_create_database.sql;
source 03_create_dimension_tables.sql;
source 04_create_fact_tables.sql;
source 05_create_indexes.sql;
```

2. Edit `02_etl_pipeline.py` → update `DB_CONFIG` with your MySQL password.

3. Make sure the source files exist at `../09_Source_Data/` relative to the script (default).

4. Run:
```bash
pip install pandas openpyxl mysql-connector-python
python 02_etl_pipeline.py
```

---

## Quick verification

After loading, run these in MySQL to confirm row counts:

```sql
USE library_dw;
SELECT 'dim_date',          COUNT(*) FROM dim_date;
SELECT 'dim_student',       COUNT(*) FROM dim_student;
SELECT 'dim_resource',      COUNT(*) FROM dim_resource;
SELECT 'dim_location',      COUNT(*) FROM dim_location;
SELECT 'dim_time_slot',     COUNT(*) FROM dim_time_slot;
SELECT 'fact_book_lending', COUNT(*) FROM fact_book_lending;
SELECT 'fact_digital_usage',COUNT(*) FROM fact_digital_usage;
SELECT 'fact_room_booking', COUNT(*) FROM fact_room_booking;
```

Expected (approximate): 366 dates | 170+ students | 60+ resources | 8 rooms | 4 time-slots | 200 lending | 250 digital | 180 bookings.