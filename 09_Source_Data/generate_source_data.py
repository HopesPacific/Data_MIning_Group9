import pandas as pd
import numpy as np
import os

# ─────────────────────────────────────────────
# OUTPUT FOLDER
# ─────────────────────────────────────────────
OUTPUT_DIR = "09_Source_Data"
os.makedirs(OUTPUT_DIR, exist_ok=True)

np.random.seed(42)

# ═════════════════════════════════════════════
# 1. BOOK TRANSACTIONS  →  book_transactions.csv
# ═════════════════════════════════════════════

NUM_BOOKS = 200

# Inconsistent department names (intentional data issue)
dept_variants = {
    "Computer Science": ["CS", "Computer Science", "CompSci"],
    "Engineering":      ["ENG", "Engineering", "Engr"],
    "Mathematics":      ["Math", "Mathematics", "Maths"],
    "Business":         ["BUS", "Business", "Busin"],
    "Biology":          ["BIO", "Biology", "Bio"],
    "Physics":          ["PHY", "Physics", "Phys"],
    "Chemistry":        ["CHEM", "Chemistry", "Chem"],
    "English":          ["ENG_L", "English", "Engl"],
}

categories = ["Fiction", "Reference", "Textbook", "Research", "Science"]

# ISBN pool (reused so some books appear multiple times)
isbn_pool = [f"978-{np.random.randint(0, 999999999):09d}{np.random.randint(0,10)}" for _ in range(60)]

records = []
for i in range(NUM_BOOKS):
    tid = 1000 + i
    student_id = f"STU-2024-{np.random.randint(1, 300):03d}"
    isbn = np.random.choice(isbn_pool)

    # Random checkout date in 2024
    checkout = pd.Timestamp("2024-01-01") + pd.Timedelta(days=np.random.randint(0, 330))

    # 15 % chance ReturnDate is NULL (book not returned yet)
    if np.random.random() < 0.15:
        return_date = None
    else:
        return_date = checkout + pd.Timedelta(days=np.random.randint(1, 45))

    # Pick a department with a random variant (inconsistency)
    dept_key = np.random.choice(list(dept_variants.keys()))
    dept = np.random.choice(dept_variants[dept_key])

    category = np.random.choice(categories)

    # Occasionally use a different date format for CheckoutDate (data issue)
    fmt_choice = np.random.choice(["iso", "us", "text"], p=[0.6, 0.25, 0.15])
    if fmt_choice == "iso":
        checkout_str = checkout.strftime("%Y-%m-%d")
    elif fmt_choice == "us":
        checkout_str = checkout.strftime("%m/%d/%Y")
    else:
        checkout_str = checkout.strftime("%b %d, %Y")

    if return_date is not None:
        fmt_choice2 = np.random.choice(["iso", "us", "text"], p=[0.6, 0.25, 0.15])
        if fmt_choice2 == "iso":
            return_str = return_date.strftime("%Y-%m-%d")
        elif fmt_choice2 == "us":
            return_str = return_date.strftime("%m/%d/%Y")
        else:
            return_str = return_date.strftime("%b %d, %Y")
    else:
        return_str = ""   # NULL

    records.append({
        "TransactionID": tid,
        "StudentID":     student_id,
        "BookISBN":      isbn,
        "CheckoutDate":  checkout_str,
        "ReturnDate":    return_str,
        "Department":    dept,
        "BookCategory":  category,
    })

# Inject a few exact-duplicate rows (data issue)
for _ in range(5):
    records.append(records[np.random.randint(0, len(records))])

df_books = pd.DataFrame(records)
df_books.to_csv(os.path.join(OUTPUT_DIR, "book_transactions.csv"), index=False)
print(f" book_transactions.csv  →  {len(df_books)} rows")


# ═════════════════════════════════════════════
# 2. DIGITAL USAGE  →  digital_usage.xlsx
# ═════════════════════════════════════════════

NUM_DIGITAL = 250

user_types      = ["Student", "Staff", "Faculty", "Grad Student"]
# Inconsistent resource types (data issue)
resource_types  = ["E-book", "e-Book", "ebook", "Journal", "journal", "Article", "article"]
# Inconsistent faculty / department codes (data issue)
faculty_variants = {
    "Engineering": ["ENG", "Engineering", "Engr"],
    "Science":     ["SCI", "Science", "Sci"],
    "Business":    ["BUS", "Business", "Busin"],
    "Arts":        ["ART", "Arts", "Art"],
    "Health":      ["HLT", "Health", "Hlth"],
    "Technology":  ["TECH", "Technology", "Tech"],
}

digital_records = []
for i in range(NUM_DIGITAL):
    date = pd.Timestamp("2024-01-01") + pd.Timedelta(days=np.random.randint(0, 330))

    # Three different date formats (data issue)
    fmt = np.random.choice(["us", "bad_iso", "text"], p=[0.45, 0.30, 0.25])
    if fmt == "us":
        date_str = date.strftime("%m/%d/%Y")
    elif fmt == "bad_iso":
        # Intentionally swapped day-month: YYYY-DD-MM (data issue)
        date_str = date.strftime("%Y-%d-%m")
    else:
        date_str = date.strftime("%b %d, %Y")

    user_type    = np.random.choice(user_types)
    res_type     = np.random.choice(resource_types)

    fac_key      = np.random.choice(list(faculty_variants.keys()))
    faculty      = np.random.choice(faculty_variants[fac_key])

    downloads    = int(np.random.randint(1, 30))

    # 25 % chance Duration_Minutes is NULL (legacy data issue)
    if np.random.random() < 0.25:
        duration = ""
    else:
        duration = int(np.random.randint(5, 180))

    digital_records.append({
        "Date":             date_str,
        "UserType":         user_type,
        "ResourceType":     res_type,
        "Faculty":          faculty,
        "DownloadCount":    downloads,
        "Duration_Minutes": duration,
    })

df_digital = pd.DataFrame(digital_records)

# Split into 3 sheets to mimic the real Excel file (each sheet has its own date format)
sheet1 = df_digital.iloc[:85].copy()
sheet2 = df_digital.iloc[85:170].copy()
sheet3 = df_digital.iloc[170:].copy()

with pd.ExcelWriter(os.path.join(OUTPUT_DIR, "digital_usage.xlsx"), engine="openpyxl") as writer:
    sheet1.to_excel(writer, sheet_name="Jan_Apr",  index=False)
    sheet2.to_excel(writer, sheet_name="May_Aug",  index=False)
    sheet3.to_excel(writer, sheet_name="Sep_Dec",  index=False)

print(f" digital_usage.xlsx     →  {len(df_digital)} rows (3 sheets)")


# ═════════════════════════════════════════════
# 3. ROOM BOOKINGS  →  room_bookings.csv
# ═════════════════════════════════════════════

NUM_ROOMS = 180

# Inconsistent room number formats (data issue)
room_base = ["R101", "R102", "R103", "R201", "R202", "R301", "R302", "R303"]
def messy_room(r):
    v = np.random.choice(["plain", "dash", "word"])
    num = r.replace("R", "")
    if v == "plain":  return f"R{num}"
    if v == "dash":   return f"R-{num}"
    return f"Room{num}"

# Inconsistent time slots (data issue)
time_slot_variants = {
    "Morning":   ["Morning", "8AM-10AM", "AM"],
    "Afternoon": ["Afternoon", "1PM-3PM", "PM"],
    "Evening":   ["Evening", "5PM-7PM", "Eve"],
}

purposes = ["Study", "Group Project", "Meeting", "Presentation", "Research"]

room_records = []
for i in range(NUM_ROOMS):
    bid = 5000 + i
    room = messy_room(np.random.choice(room_base))

    booking_date = pd.Timestamp("2024-01-01") + pd.Timedelta(days=np.random.randint(0, 330))
    # Two date formats (data issue)
    if np.random.random() < 0.6:
        date_str = booking_date.strftime("%Y-%m-%d")
    else:
        date_str = booking_date.strftime("%d-%b-%Y")

    slot_key = np.random.choice(list(time_slot_variants.keys()))
    time_slot = np.random.choice(time_slot_variants[slot_key])

    # 8 % chance StudentID is NULL (walk-in, data issue)
    if np.random.random() < 0.08:
        student_id = ""
    else:
        student_id = f"STU-2024-{np.random.randint(1, 300):03d}"

    duration  = round(np.random.choice([1.0, 1.5, 2.0, 2.5, 3.0, 3.5]), 1)
    purpose   = np.random.choice(purposes)

    room_records.append({
        "BookingID":     bid,
        "RoomNumber":    room,
        "BookingDate":   date_str,
        "TimeSlot":      time_slot,
        "StudentID":     student_id,
        "DurationHours": duration,
        "Purpose":       purpose,
    })

# Inject duplicate bookings (system error – data issue)
for _ in range(8):
    room_records.append(room_records[np.random.randint(0, len(room_records))])

df_rooms = pd.DataFrame(room_records)
df_rooms.to_csv(os.path.join(OUTPUT_DIR, "room_bookings.csv"), index=False)
print(f" room_bookings.csv      →  {len(df_rooms)} rows")

print("\nAll files saved in  →  09_Source_Data/")