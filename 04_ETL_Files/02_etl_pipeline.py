"""
=======================================================================
02_etl_pipeline.py
Library Data Warehouse – Full ETL Pipeline
Role : ETL Specialist & Data Quality Manager
Flow : Extract → Stage → Transform → Load dimensions → Load facts
=======================================================================
Requirements:
    pip install pandas openpyxl mysql-connector-python
Run:
    python 02_etl_pipeline.py
    (source CSVs/XLSX must be in  ../09_Source_Data/  relative to this
     script, or change SOURCE_DIR below)
=======================================================================
"""

import pandas as pd
import numpy as np
import mysql.connector
from datetime import datetime, timedelta
import re
import os
import traceback

# =====================================================================
# CONFIGURATION  –  change these to match your MySQL setup
# =====================================================================
DB_CONFIG = {
    "host"    : "localhost",
    "user"    : "root",
    "password": "",   # ← update
    "database": "library_dw",
}

# Path to the folder that contains the 3 source files
SOURCE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "09_Source_Data")


# =====================================================================
# HELPERS
# =====================================================================

def get_conn():
    """Return a fresh MySQL connection."""
    return mysql.connector.connect(**DB_CONFIG)


def log(msg: str, indent: int = 0):
    print(" " * indent + msg)


# =====================================================================
# PHASE 1 – EXTRACT
# =====================================================================

def extract_book_transactions() -> pd.DataFrame:
    path = os.path.join(SOURCE_DIR, "book_transactions.csv")
    df = pd.read_csv(path, dtype=str)          # everything as str to preserve dirty data
    log(f" Extracted {len(df):>4} rows  ←  book_transactions.csv")
    return df


def extract_digital_usage() -> pd.DataFrame:
    path = os.path.join(SOURCE_DIR, "digital_usage.xlsx")
    # Read ALL sheets and stack them
    sheets = pd.read_excel(path, sheet_name=None, dtype=str, engine="openpyxl")
    df = pd.concat(sheets.values(), ignore_index=True)
    # Rename 'Date' (reserved word) → 'DownloadDate'
    df.rename(columns={"Date": "DownloadDate"}, inplace=True)
    log(f"  Extracted {len(df):>4} rows  ←  digital_usage.xlsx  ({len(sheets)} sheets)")
    return df


def extract_room_bookings() -> pd.DataFrame:
    path = os.path.join(SOURCE_DIR, "room_bookings.csv")
    df = pd.read_csv(path, dtype=str)
    log(f"   Extracted {len(df):>4} rows  ←  room_bookings.csv")
    return df


# =====================================================================
# PHASE 2a – TRANSFORMATION HELPERS
# =====================================================================

# ── Date standardisation ────────────────────────────────────────────
_DATE_FMTS = [
    "%Y-%m-%d",     # 2024-01-15  (ISO – most common)
    "%m/%d/%Y",     # 01/15/2024
    "%b %d, %Y",    # Jan 15, 2024
    "%d-%b-%Y",     # 15-Mar-2024
    "%Y-%d-%m",     # 2024-15-01  (broken: day and month swapped)
]


def _parse_date(raw: str) -> str | None:
    """Try every known format; return ISO string or None."""
    if pd.isna(raw) or str(raw).strip() == "":
        return None
    raw = str(raw).strip()
    for fmt in _DATE_FMTS:
        try:
            dt = datetime.strptime(raw, fmt)
            # Guard: if we used the swapped format AND day ≤ 12 it's
            # ambiguous.  We still accept it – the project spec says
            # these exist and should be converted.
            if fmt == "%Y-%d-%m":
                # re-interpret: year-day-month → correct to year-month-day
                dt = datetime(dt.year, dt.day, dt.month)
            # Sanity: reject obviously wrong years
            if dt.year < 2020 or dt.year > 2026:
                continue
            return dt.strftime("%Y-%m-%d")
        except (ValueError, OverflowError):
            continue
    log(f"  unparseable date: '{raw}'", indent=6)
    return None


# ── Department / Faculty mapping ────────────────────────────────────
_DEPT_MAP = {
    # Computer Science variants
    "cs": "Computer Science", "compsci": "Computer Science", "computer science": "Computer Science",
    # Engineering variants
    "eng": "Engineering", "engr": "Engineering", "engineering": "Engineering",
    # Mathematics
    "math": "Mathematics", "maths": "Mathematics", "mathematics": "Mathematics",
    # Business
    "bus": "Business", "busin": "Business", "business": "Business",
    # Biology
    "bio": "Biology", "biology": "Biology",
    # Physics
    "phy": "Physics", "phys": "Physics", "physics": "Physics",
    # Chemistry
    "chem": "Chemistry", "chemistry": "Chemistry",
    # English
    "eng_l": "English", "engl": "English", "english": "English",
    # Digital-usage Faculty codes
    "sci": "Science", "science": "Science",
    "art": "Arts", "arts": "Arts",
    "hlt": "Health", "hlth": "Health", "health": "Health",
    "tech": "Technology", "technology": "Technology",
}


def _std_dept(raw: str) -> str:
    if pd.isna(raw) or str(raw).strip() == "":
        return "Unknown"
    return _DEPT_MAP.get(str(raw).strip().lower(), str(raw).strip().title())


# ── Room-number normalisation ───────────────────────────────────────
def _std_room(raw: str) -> str | None:
    """R101 | R-101 | Room101  →  R101"""
    if pd.isna(raw):
        return None
    m = re.search(r"(\d+)", str(raw).strip())
    return f"R{m.group(1)}" if m else None


# ── Time-slot normalisation ─────────────────────────────────────────
_SLOT_MAP = {
    "morning": "Morning (8AM-12PM)",
    "am":      "Morning (8AM-12PM)",
    "8am-10am":  "Morning (8AM-12PM)",
    "10am-12pm": "Morning (8AM-12PM)",
    "afternoon": "Afternoon (12PM-6PM)",
    "pm":        "Afternoon (12PM-6PM)",
    "1pm-3pm":   "Afternoon (12PM-6PM)",
    "2pm-4pm":   "Afternoon (12PM-6PM)",
    "3pm-6pm":   "Afternoon (12PM-6PM)",
    "evening":   "Evening (6PM-10PM)",
    "eve":       "Evening (6PM-10PM)",
    "5pm-7pm":   "Evening (6PM-10PM)",
    "6pm-10pm":  "Evening (6PM-10PM)",
}


def _std_timeslot(raw: str) -> str:
    if pd.isna(raw):
        return "Unknown"
    return _SLOT_MAP.get(str(raw).strip().lower(), "Unknown")


# ── Resource-type normalisation ─────────────────────────────────────
def _std_resource(raw: str) -> str:
    if pd.isna(raw):
        return "Unknown"
    low = str(raw).strip().lower()
    if "e-book" in low or "ebook" in low:
        return "E-book"
    if "journal" in low:
        return "Journal"
    if "article" in low:
        return "Article"
    return str(raw).strip().title()


# =====================================================================
# PHASE 2b – PER-SOURCE TRANSFORMATION
# =====================================================================

def transform_books(df: pd.DataFrame) -> pd.DataFrame:
    log("  Cleaning book_transactions …", indent=3)
    d = df.copy()

    d["CheckoutDate"] = d["CheckoutDate"].apply(_parse_date)
    d["ReturnDate"]   = d["ReturnDate"].apply(_parse_date)
    d["Department"]   = d["Department"].apply(_std_dept)

    # Remove rows with unparseable checkout date
    before = len(d)
    d = d[d["CheckoutDate"].notna()].reset_index(drop=True)
    log(f"      removed {before - len(d)} rows with bad CheckoutDate", indent=6)

    # Remove exact duplicates on TransactionID (keep first)
    before = len(d)
    d = d.drop_duplicates(subset=["TransactionID"], keep="first").reset_index(drop=True)
    log(f"      removed {before - len(d)} duplicate TransactionIDs", indent=6)

    # Derived columns
    d["IsReturned"] = d["ReturnDate"].notna().astype(int)
    d["LoanDuration"] = d.apply(
        lambda r: (datetime.strptime(r["ReturnDate"], "%Y-%m-%d")
                   - datetime.strptime(r["CheckoutDate"], "%Y-%m-%d")).days
        if pd.notna(r["ReturnDate"]) else None, axis=1
    )
    log(f"  {len(d)} clean rows ready", indent=6)
    return d


def transform_digital(df: pd.DataFrame) -> pd.DataFrame:
    log("  Cleaning digital_usage …", indent=3)
    d = df.copy()

    d["DownloadDate"]  = d["DownloadDate"].apply(_parse_date)
    d["Faculty"]       = d["Faculty"].apply(_std_dept)
    d["ResourceType"]  = d["ResourceType"].apply(_std_resource)
    d["UserType"]      = d["UserType"].apply(lambda x: str(x).strip().title() if pd.notna(x) else "Unknown")
    d["DownloadCount"] = pd.to_numeric(d["DownloadCount"].astype(str).str.replace(",", ""), errors="coerce").fillna(0).astype(int)
    d["Duration_Minutes"] = pd.to_numeric(d["Duration_Minutes"], errors="coerce")  # stays NaN where missing

    before = len(d)
    d = d[d["DownloadDate"].notna()].reset_index(drop=True)
    log(f"      removed {before - len(d)} rows with bad DownloadDate", indent=6)
    log(f"  {len(d)} clean rows ready  ({d['Duration_Minutes'].isna().sum()} NULL durations kept)", indent=6)
    return d


def transform_rooms(df: pd.DataFrame) -> pd.DataFrame:
    log("  Cleaning room_bookings …", indent=3)
    d = df.copy()

    d["BookingDate"] = d["BookingDate"].apply(_parse_date)
    d["RoomNumber"]  = d["RoomNumber"].apply(_std_room)
    d["TimeSlot"]    = d["TimeSlot"].apply(_std_timeslot)
    d["DurationHours"] = pd.to_numeric(d["DurationHours"], errors="coerce")

    # Walk-in flag  (StudentID is empty string in CSV)
    d["IsWalkin"]  = d["StudentID"].apply(lambda x: 1 if pd.isna(x) or str(x).strip() == "" else 0)
    d["StudentID"] = d["StudentID"].apply(lambda x: "WALKIN-000" if pd.isna(x) or str(x).strip() == "" else str(x).strip())

    before = len(d)
    d = d[d["BookingDate"].notna()].reset_index(drop=True)
    log(f"      removed {before - len(d)} rows with bad BookingDate", indent=6)

    # Remove duplicates on BookingID
    before = len(d)
    d = d.drop_duplicates(subset=["BookingID"], keep="first").reset_index(drop=True)
    log(f"      removed {before - len(d)} duplicate BookingIDs", indent=6)
    log(f"  {len(d)} clean rows ready", indent=6)
    return d


# =====================================================================
# PHASE 3a – LOAD STAGING
# =====================================================================

def load_staging(conn, books_raw, digital_raw, rooms_raw):
    """Dump the RAW (untransformed) DataFrames into the staging tables."""
    log("  Loading staging tables …", indent=3)
    cur = conn.cursor()

    # ── staging_book_transactions ──
    cur.execute("TRUNCATE TABLE staging_book_transactions")
    cols = ["TransactionID","StudentID","BookISBN","CheckoutDate","ReturnDate","Department","BookCategory"]
    ph   = ",".join(["%s"] * len(cols))
    rows = [tuple(str(v) if pd.notna(v) else None for v in r) for _, r in books_raw[cols].iterrows()]
    cur.executemany(f"INSERT INTO staging_book_transactions ({','.join(cols)}) VALUES ({ph})", rows)
    log(f"      staging_book_transactions ← {len(rows)} rows", indent=6)

    # ── staging_digital_usage ──
    cur.execute("TRUNCATE TABLE staging_digital_usage")
    cols = ["DownloadDate","UserType","ResourceType","Faculty","DownloadCount","Duration_Minutes"]
    ph   = ",".join(["%s"] * len(cols))
    rows = [tuple(str(v) if pd.notna(v) else None for v in r) for _, r in digital_raw[cols].iterrows()]
    cur.executemany(f"INSERT INTO staging_digital_usage ({','.join(cols)}) VALUES ({ph})", rows)
    log(f"      staging_digital_usage     ← {len(rows)} rows", indent=6)

    # ── staging_room_bookings ──
    cur.execute("TRUNCATE TABLE staging_room_bookings")
    cols = ["BookingID","RoomNumber","BookingDate","TimeSlot","StudentID","DurationHours","Purpose"]
    ph   = ",".join(["%s"] * len(cols))
    rows = [tuple(str(v) if pd.notna(v) else None for v in r) for _, r in rooms_raw[cols].iterrows()]
    cur.executemany(f"INSERT INTO staging_room_bookings ({','.join(cols)}) VALUES ({ph})", rows)
    log(f"      staging_room_bookings     ← {len(rows)} rows", indent=6)

    conn.commit()
    cur.close()


# =====================================================================
# PHASE 3b – LOAD DIMENSIONS
# =====================================================================

def load_dim_date(conn, start="2024-01-01", end="2024-12-31"):
    log("  Populating dim_date …", indent=3)
    cur = conn.cursor()
    cur.execute("DELETE FROM dim_date")

    dt   = datetime.strptime(start, "%Y-%m-%d")
    end_dt = datetime.strptime(end,   "%Y-%m-%d")
    rows = []
    while dt <= end_dt:
        dow     = dt.strftime("%A")
        month   = dt.month
        term    = "Spring" if month in (1,2,3,4,5) else ("Summer" if month in (6,7,8) else "Fall")
        rows.append((
            dt.date(),
            dow,
            dt.day,
            dt.timetuple().tm_yday,
            dt.isocalendar()[1],
            month,
            dt.strftime("%B"),
            (month - 1) // 3 + 1,
            dt.year,
            1 if dow in ("Saturday","Sunday") else 0,
            term,
        ))
        dt += timedelta(days=1)

    cur.executemany(
        "INSERT INTO dim_date (full_date,day_of_week,day_of_month,day_of_year,"
        "week_of_year,month_num,month_name,quarter,year,is_weekend,academic_term) "
        "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)", rows)
    conn.commit()
    cur.close()
    log(f"  {len(rows)} dates inserted", indent=6)


def _date_key(conn, iso_date: str | None) -> int | None:
    """Look up the surrogate key for an ISO date string."""
    if iso_date is None:
        return None
    cur = conn.cursor()
    cur.execute("SELECT date_key FROM dim_date WHERE full_date = %s", (iso_date,))
    row = cur.fetchone()
    cur.close()
    return row[0] if row else None


def load_dim_student(conn, books: pd.DataFrame, rooms: pd.DataFrame):
    log("  Populating dim_student …", indent=3)
    cur = conn.cursor()

    # Collect unique (student_id, department) from books
    students = {}
    for _, r in books.iterrows():
        sid = str(r["StudentID"]).strip()
        students.setdefault(sid, r["Department"])

    # From rooms (department unknown → "Unknown")
    for _, r in rooms.iterrows():
        sid = str(r["StudentID"]).strip()
        students.setdefault(sid, "Unknown")

    # Always include the walk-in sentinel
    students["WALKIN-000"] = "Walk-in"

    for sid, dept in students.items():
        stype = "Walk-in" if sid == "WALKIN-000" else "Student"
        dcode = dept[:3].upper() if dept != "Walk-in" else "N/A"
        cur.execute(
            "INSERT INTO dim_student (student_id, student_type, department_code, department_name, enrollment_year) "
            "VALUES (%s,%s,%s,%s,%s) ON DUPLICATE KEY UPDATE department_name=VALUES(department_name)",
            (sid, stype, dcode, dept, 2024 if stype == "Student" else None)
        )
    conn.commit()
    cur.close()
    log(f"  {len(students)} students inserted", indent=6)


def _student_key(conn, sid: str) -> int:
    cur = conn.cursor()
    cur.execute("SELECT student_key FROM dim_student WHERE student_id = %s", (sid,))
    row = cur.fetchone()
    cur.close()
    return row[0] if row else None


def load_dim_resource(conn, books: pd.DataFrame, digital: pd.DataFrame):
    log(" Populating dim_resource …", indent=3)
    cur = conn.cursor()

    # Physical books – one row per unique ISBN
    for _, r in books[["BookISBN","BookCategory"]].drop_duplicates().iterrows():
        cur.execute(
            "INSERT INTO dim_resource (resource_id, resource_type, resource_category, resource_title) "
            "VALUES (%s,'Physical Book',%s,%s) ON DUPLICATE KEY UPDATE resource_id=resource_id",
            (r["BookISBN"], r["BookCategory"], f'Book {r["BookISBN"]}')
        )

    # Digital resources – one row per unique ResourceType (E-book / Journal / Article)
    counter = 1
    for rtype in digital["ResourceType"].unique():
        cur.execute(
            "INSERT INTO dim_resource (resource_id, resource_type, resource_category, resource_title) "
            "VALUES (%s,%s,'Digital',%s) ON DUPLICATE KEY UPDATE resource_id=resource_id",
            (f"DIGITAL-{counter:03d}", rtype, f"{rtype} Resource")
        )
        counter += 1

    conn.commit()
    cur.close()
    log(f"resources inserted", indent=6)


def _resource_key(conn, rid: str) -> int:
    cur = conn.cursor()
    cur.execute("SELECT resource_key FROM dim_resource WHERE resource_id = %s", (rid,))
    row = cur.fetchone()
    cur.close()
    return row[0] if row else None


# Build a small in-memory map  resource_type → resource_key  for digital fact loading
def _build_digital_resource_map(conn) -> dict:
    cur = conn.cursor()
    cur.execute("SELECT resource_id, resource_type, resource_key FROM dim_resource WHERE resource_id LIKE 'DIGITAL-%'")
    m = {row[1]: row[2] for row in cur.fetchall()}
    cur.close()
    return m


def load_dim_location(conn):
    log("  Populating dim_location …", indent=3)
    cur = conn.cursor()
    # The 8 canonical rooms
    rooms = ["R101","R102","R103","R201","R202","R301","R302","R303"]
    for r in rooms:
        floor = int(r[1])          # first digit after 'R'
        cur.execute(
            "INSERT INTO dim_location (room_number, floor_number, building_name, room_capacity, room_type) "
            "VALUES (%s,%s,'Main Library',20,'Study Room') ON DUPLICATE KEY UPDATE room_number=room_number",
            (r, floor)
        )
    conn.commit()
    cur.close()
    log(f" {len(rooms)} rooms inserted", indent=6)


def _location_key(conn, room: str) -> int:
    cur = conn.cursor()
    cur.execute("SELECT location_key FROM dim_location WHERE room_number = %s", (room,))
    row = cur.fetchone()
    cur.close()
    return row[0] if row else None


def load_dim_time_slot(conn):
    log("Populating dim_time_slot …", indent=3)
    cur = conn.cursor()
    slots = [
        ("Morning (8AM-12PM)",    "08:00:00", "12:00:00", "Morning"),
        ("Afternoon (12PM-6PM)",  "12:00:00", "18:00:00", "Afternoon"),
        ("Evening (6PM-10PM)",    "18:00:00", "22:00:00", "Evening"),
        ("Unknown",               "00:00:00", "23:59:59", "Unknown"),
    ]
    for s in slots:
        cur.execute(
            "INSERT INTO dim_time_slot (time_slot_name, start_time, end_time, slot_period) "
            "VALUES (%s,%s,%s,%s) ON DUPLICATE KEY UPDATE time_slot_name=time_slot_name", s
        )
    conn.commit()
    cur.close()
    log(f"{len(slots)} time slots inserted", indent=6)


def _timeslot_key(conn, name: str) -> int:
    cur = conn.cursor()
    cur.execute("SELECT time_slot_key FROM dim_time_slot WHERE time_slot_name = %s", (name,))
    row = cur.fetchone()
    cur.close()
    return row[0] if row else None


# =====================================================================
# PHASE 3c – LOAD FACT TABLES
# =====================================================================

def load_fact_book_lending(conn, books: pd.DataFrame):
    log(" Loading fact_book_lending …", indent=3)
    cur = conn.cursor()
    count = 0
    for _, r in books.iterrows():
        chk_key = _date_key(conn, r["CheckoutDate"])
        ret_key = _date_key(conn, r["ReturnDate"]) if pd.notna(r["ReturnDate"]) else None
        s_key   = _student_key(conn, r["StudentID"])
        res_key = _resource_key(conn, r["BookISBN"])
        dur     = int(r["LoanDuration"]) if pd.notna(r["LoanDuration"]) else None
        ret_flag = int(r["IsReturned"])

        if chk_key and s_key and res_key:
            cur.execute(
                "INSERT INTO fact_book_lending "
                "(transaction_id, checkout_date_key, return_date_key, student_key, resource_key, loan_duration_days, is_returned) "
                "VALUES (%s,%s,%s,%s,%s,%s,%s)",
                (r["TransactionID"], chk_key, ret_key, s_key, res_key, dur, ret_flag)
            )
            count += 1
    conn.commit()
    cur.close()
    log(f"{count} rows inserted", indent=6)


def load_fact_digital_usage(conn, digital: pd.DataFrame):
    log(" Loading fact_digital_usage …", indent=3)
    cur  = conn.cursor()
    rmap = _build_digital_resource_map(conn)   # {type_name: key}
    count = 0
    for _, r in digital.iterrows():
        d_key   = _date_key(conn, r["DownloadDate"])
        res_key = rmap.get(r["ResourceType"])
        dur     = int(r["Duration_Minutes"]) if pd.notna(r["Duration_Minutes"]) else None

        if d_key and res_key:
            cur.execute(
                "INSERT INTO fact_digital_usage "
                "(download_date_key, student_key, resource_key, user_type, faculty_name, download_count, duration_minutes) "
                "VALUES (%s,%s,%s,%s,%s,%s,%s)",
                (d_key, None, res_key, r["UserType"], r["Faculty"], int(r["DownloadCount"]), dur)
            )
            count += 1
    conn.commit()
    cur.close()
    log(f" {count} rows inserted", indent=6)


def load_fact_room_booking(conn, rooms: pd.DataFrame):
    log(" Loading fact_room_booking …", indent=3)
    cur = conn.cursor()
    count = 0
    for _, r in rooms.iterrows():
        b_key  = _date_key(conn, r["BookingDate"])
        s_key  = _student_key(conn, r["StudentID"])
        l_key  = _location_key(conn, r["RoomNumber"])
        t_key  = _timeslot_key(conn, r["TimeSlot"])

        if b_key and s_key and l_key and t_key:
            cur.execute(
                "INSERT INTO fact_room_booking "
                "(booking_id, booking_date_key, student_key, location_key, time_slot_key, purpose, duration_hours) "
                "VALUES (%s,%s,%s,%s,%s,%s,%s)",
                (r["BookingID"], b_key, s_key, l_key, t_key, r["Purpose"], float(r["DurationHours"]))
            )
            count += 1
    conn.commit()
    cur.close()
    log(f"{count} rows inserted", indent=6)


# =====================================================================
# MAIN
# =====================================================================

def main():
    print("=" * 70)
    print("  LIBRARY DATA WAREHOUSE  –  ETL PIPELINE")
    print("=" * 70)

    # ── 1. EXTRACT ──────────────────────────────────────────────────
    print("\n  PHASE 1 : EXTRACTION")
    print("-" * 70)
    books_raw    = extract_book_transactions()
    digital_raw  = extract_digital_usage()
    rooms_raw    = extract_room_bookings()

    # ── 2. TRANSFORM ────────────────────────────────────────────────
    print("\n  PHASE 2 : TRANSFORMATION")
    print("-" * 70)
    books_clean   = transform_books(books_raw)
    digital_clean = transform_digital(digital_raw)
    rooms_clean   = transform_rooms(rooms_raw)

    # ── 3. LOAD ─────────────────────────────────────────────────────
    print("\n  PHASE 3 : LOADING")
    print("-" * 70)
    conn = get_conn()
    log(" MySQL connection established")

    # 3a – Staging (raw data as-is)
    load_staging(conn, books_raw, digital_raw, rooms_raw)

    # 3b – Dimensions
    log("\n── Dimensions ──", indent=3)
    load_dim_date(conn)
    load_dim_student(conn, books_clean, rooms_clean)
    load_dim_resource(conn, books_clean, digital_clean)
    load_dim_location(conn)
    load_dim_time_slot(conn)

    # 3c – Facts
    log("\n── Fact Tables ──", indent=3)
    load_fact_book_lending(conn, books_clean)
    load_fact_digital_usage(conn, digital_clean)
    load_fact_room_booking(conn, rooms_clean)

    conn.close()

    # ── Summary ─────────────────────────────────────────────────────
    print("\n" + "=" * 70)
    print("    ETL PIPELINE COMPLETED SUCCESSFULLY")
    print("=" * 70)
    print(f"  Books processed   : {len(books_clean)}")
    print(f"  Digital processed : {len(digital_clean)}")
    print(f"  Rooms processed   : {len(rooms_clean)}")
    print(f"  Total loaded      : {len(books_clean)+len(digital_clean)+len(rooms_clean)}")
    print("=" * 70)


if __name__ == "__main__":
    main()