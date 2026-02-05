
-- 01_create_database.sql
-- Library Data Warehouse – Database & Schema Creation
-- =====================================================================

-- Create the main database (drop first if re-running)
DROP DATABASE IF EXISTS library_dw;
CREATE DATABASE library_dw
    CHARACTER SET utf8mb4
    COLLATE     utf8mb4_unicode_ci;

USE library_dw;

-- =====================================================================
-- SCHEMAS  (logical grouping – MySQL uses databases as schemas,
-- so we create one DB and organise with table-name prefixes:
--   staging_*   → raw data before transformation
--   dim_*       → dimension tables
--   fact_*      → fact tables
-- =====================================================================

-- =====================================================================
-- STAGING TABLES  –  mirror the raw source columns EXACTLY
-- (no data-type enforcement here; everything TEXT so dirty data loads)
-- =====================================================================

-- Source 1: book_transactions.csv  (205 rows, 7 columns)
DROP TABLE IF EXISTS staging_book_transactions;
CREATE TABLE staging_book_transactions (
    TransactionID   VARCHAR(20)  NOT NULL,   -- raw: int but kept VARCHAR for safety
    StudentID       VARCHAR(20)  NOT NULL,   -- STU-2024-xxx
    BookISBN        VARCHAR(30)  NOT NULL,   -- 978-xxxxxxxxxx
    CheckoutDate    VARCHAR(30)  NOT NULL,   -- mixed formats arrive here as-is
    ReturnDate      VARCHAR(30)  DEFAULT NULL,  -- empty string / NULL = not returned
    Department      VARCHAR(50)  NOT NULL,   -- dirty: CS | CompSci | Computer Science …
    BookCategory    VARCHAR(50)  NOT NULL    -- Fiction | Reference | Textbook | Research | Science
);

-- Source 2: digital_usage.xlsx  (250 rows across 3 sheets, 6 columns)
DROP TABLE IF EXISTS staging_digital_usage;
CREATE TABLE staging_digital_usage (
    DownloadDate     VARCHAR(30)  NOT NULL,   -- renamed from 'Date' (reserved word)
    UserType         VARCHAR(30)  NOT NULL,   -- Student | Staff | Faculty | Grad Student
    ResourceType     VARCHAR(30)  NOT NULL,   -- dirty: E-book | e-Book | ebook | …
    Faculty          VARCHAR(50)  NOT NULL,   -- dirty: ENG | Engineering | Engr | …
    DownloadCount    VARCHAR(10)  NOT NULL,   -- kept VARCHAR; could have commas in raw
    Duration_Minutes VARCHAR(10)  DEFAULT NULL -- NULL for ~25 % of rows (legacy)
);

-- Source 3: room_bookings.csv  (188 rows incl. 8 duplicates, 7 columns)
DROP TABLE IF EXISTS staging_room_bookings;
CREATE TABLE staging_room_bookings (
    BookingID      VARCHAR(20)  NOT NULL,   -- duplicates exist – cleaned later
    RoomNumber     VARCHAR(20)  NOT NULL,   -- dirty: R101 | R-101 | Room101
    BookingDate    VARCHAR(30)  NOT NULL,   -- mixed: 2024-03-15 | 15-Mar-2024
    TimeSlot       VARCHAR(30)  NOT NULL,   -- dirty: Morning | 8AM-10AM | AM | …
    StudentID      VARCHAR(20)  DEFAULT NULL, -- NULL / empty = walk-in
    DurationHours  VARCHAR(10)  NOT NULL,   -- decimal as text
    Purpose        VARCHAR(50)  NOT NULL    -- Study | Group Project | Meeting | …
);