-- ============================================================
-- STAGING LAYER - DDL/DML SCRIPTS
-- Source 1: SYSTEM1_CreditCard_DebitCard  (sa_credit_debit)
-- Source 2: SYSTEM2_Boleto_Voucher        (sa_boleto_voucher)
-- ============================================================


-- ============================================================
-- PREREQUISITE: enable file_fdw extension
-- ============================================================
CREATE EXTENSION IF NOT EXISTS file_fdw;

CREATE SERVER IF NOT EXISTS file_server
    FOREIGN DATA WRAPPER file_fdw;


-- ============================================================
-- SOURCE 1: SYSTEM1_CreditCard_DebitCard
-- ============================================================

-- ------------------------------------------------------------
-- 1A. Schema
-- ------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS sa_credit_debit;


-- ------------------------------------------------------------
-- 1B. External (Foreign) Table
--     Raw data read directly from CSV file
-- ------------------------------------------------------------
DROP FOREIGN TABLE IF EXISTS sa_credit_debit.ext_credit_debit;

CREATE FOREIGN TABLE sa_credit_debit.ext_credit_debit (
    order_id                TEXT,
    order_item_id           TEXT,
    date                    TEXT,
    year                    TEXT,
    month                   TEXT,
    quarter                 TEXT,
    day_of_week             TEXT,
    week_of_year            TEXT,
    "timestamp"             TEXT,
    zip_code                TEXT,
    city                    TEXT,
    state                   TEXT,
    latitude                TEXT,
    longitude               TEXT,
    region                  TEXT,
    country                 TEXT,
    product_id              TEXT,
    subcategory             TEXT,
    category                TEXT,
    name_length             TEXT,
    description_length      TEXT,
    weight_g                TEXT,
    height_cm               TEXT,
    width_cm                TEXT,
    length_cm               TEXT,
    customer_id             TEXT,
    unique_id               TEXT,
    age_group               TEXT,
    loyalty_status          TEXT,
    order_status            TEXT,
    seller_id               TEXT,
    rating                  TEXT,
    seller_category         TEXT,
    price                   TEXT,
    freight_value           TEXT,
    payment_type            TEXT,
    payment_installments    TEXT,
    payment_value           TEXT,
    review_score            TEXT,
    customer_type           TEXT,
    preferred_contact       TEXT,
    seller_registration_date TEXT,
    seller_rating_count     TEXT,
    seller_region           TEXT
)
SERVER file_server
OPTIONS (
    filename '/path/to/SYSTEM1_CreditCard_DebitCard.csv',  -- <-- update path
    format 'csv',
    header 'true',
    delimiter E'\t',
    null ''
);


-- ------------------------------------------------------------
-- 1C. Source Table (deduplicated, typed)
-- ------------------------------------------------------------
DROP TABLE IF EXISTS sa_credit_debit.src_credit_debit;

CREATE TABLE sa_credit_debit.src_credit_debit (
    order_id                TEXT,
    order_item_id           TEXT,
    date                    DATE,
    year                    SMALLINT,
    month                   SMALLINT,
    quarter                 SMALLINT,
    day_of_week             TEXT,
    week_of_year            SMALLINT,
    "timestamp"             TIMESTAMP,
    zip_code                TEXT,
    city                    TEXT,
    state                   TEXT,
    latitude                NUMERIC(18,10),
    longitude               NUMERIC(18,10),
    region                  TEXT,
    country                 TEXT,
    product_id              TEXT,
    subcategory             TEXT,
    category                TEXT,
    name_length             NUMERIC(10,2),
    description_length      NUMERIC(10,2),
    weight_g                NUMERIC(12,4),
    height_cm               NUMERIC(10,4),
    width_cm                NUMERIC(10,4),
    length_cm               NUMERIC(10,4),
    customer_id             TEXT,
    unique_id               TEXT,
    age_group               TEXT,
    loyalty_status          TEXT,
    order_status            TEXT,
    seller_id               TEXT,
    rating                  TEXT,
    seller_category         TEXT,
    price                   NUMERIC(12,4),
    freight_value           NUMERIC(12,4),
    payment_type            TEXT,
    payment_installments    NUMERIC(10,4),
    payment_value           NUMERIC(12,4),
    review_score            NUMERIC(10,4),
    customer_type           TEXT,
    preferred_contact       TEXT,
    seller_registration_date DATE,
    seller_rating_count     INTEGER,
    seller_region           TEXT,

    -- metadata columns
    dwh_insert_date         TIMESTAMP DEFAULT NOW(),
    dwh_source_system       TEXT      DEFAULT 'SYSTEM1_CreditCard_DebitCard'
);


-- ------------------------------------------------------------
-- 1D. Load data from external table into source table
--     Deduplication: keep the first occurrence per (order_id, order_item_id)
-- ------------------------------------------------------------
INSERT INTO sa_credit_debit.src_credit_debit (
    order_id, order_item_id, date, year, month, quarter,
    day_of_week, week_of_year, "timestamp",
    zip_code, city, state, latitude, longitude, region, country,
    product_id, subcategory, category,
    name_length, description_length, weight_g, height_cm, width_cm, length_cm,
    customer_id, unique_id, age_group, loyalty_status, order_status,
    seller_id, rating, seller_category,
    price, freight_value, payment_type, payment_installments, payment_value,
    review_score, customer_type, preferred_contact,
    seller_registration_date, seller_rating_count, seller_region
)
SELECT DISTINCT ON (order_id, order_item_id)
    order_id,
    order_item_id,
    -- date: source format DD.MM.YYYY
    TO_DATE(date, 'DD.MM.YYYY'),
    year::SMALLINT,
    month::SMALLINT,
    quarter::SMALLINT,
    day_of_week,
    week_of_year::SMALLINT,
    -- timestamp: source format DD.MM.YYYY HH24:MI
    TO_TIMESTAMP("timestamp", 'DD.MM.YYYY HH24:MI'),
    zip_code,
    city,
    state,
    NULLIF(latitude,  '')::NUMERIC(18,10),
    NULLIF(longitude, '')::NUMERIC(18,10),
    region,
    country,
    product_id,
    subcategory,
    category,
    NULLIF(name_length,        '')::NUMERIC(10,2),
    NULLIF(description_length, '')::NUMERIC(10,2),
    NULLIF(weight_g,           '')::NUMERIC(12,4),
    NULLIF(height_cm,          '')::NUMERIC(10,4),
    NULLIF(width_cm,           '')::NUMERIC(10,4),
    NULLIF(length_cm,          '')::NUMERIC(10,4),
    customer_id,
    unique_id,
    age_group,
    loyalty_status,
    order_status,
    seller_id,
    rating,
    seller_category,
    NULLIF(price,                 '')::NUMERIC(12,4),
    NULLIF(freight_value,         '')::NUMERIC(12,4),
    payment_type,
    NULLIF(payment_installments,  '')::NUMERIC(10,4),
    NULLIF(payment_value,         '')::NUMERIC(12,4),
    NULLIF(review_score,          '')::NUMERIC(10,4),
    customer_type,
    preferred_contact,
    TO_DATE(seller_registration_date, 'DD.MM.YYYY'),
    NULLIF(seller_rating_count, '')::INTEGER,
    seller_region
FROM sa_credit_debit.ext_credit_debit
WHERE order_id IS NOT NULL
  AND order_id <> ''
ORDER BY order_id, order_item_id;


-- ============================================================
-- SOURCE 2: SYSTEM2_Boleto_Voucher
-- ============================================================

-- ------------------------------------------------------------
-- 2A. Schema
-- ------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS sa_boleto_voucher;


-- ------------------------------------------------------------
-- 2B. External (Foreign) Table
-- ------------------------------------------------------------
DROP FOREIGN TABLE IF EXISTS sa_boleto_voucher.ext_boleto_voucher;

CREATE FOREIGN TABLE sa_boleto_voucher.ext_boleto_voucher (
    order_id                TEXT,
    order_item_id           TEXT,
    date                    TEXT,
    year                    TEXT,
    month                   TEXT,
    quarter                 TEXT,
    day_of_week             TEXT,
    week_of_year            TEXT,
    "timestamp"             TEXT,
    zip_code                TEXT,
    city                    TEXT,
    state                   TEXT,
    latitude                TEXT,
    longitude               TEXT,
    region                  TEXT,
    country                 TEXT,
    product_id              TEXT,
    subcategory             TEXT,
    category                TEXT,
    name_length             TEXT,
    description_length      TEXT,
    weight_g                TEXT,
    height_cm               TEXT,
    width_cm                TEXT,
    length_cm               TEXT,
    customer_id             TEXT,
    unique_id               TEXT,
    age_group               TEXT,
    loyalty_status          TEXT,
    order_status            TEXT,
    seller_id               TEXT,
    rating                  TEXT,
    seller_category         TEXT,
    price                   TEXT,
    freight_value           TEXT,
    product_cost            TEXT,
    shipping_cost           TEXT,
    payment_type            TEXT,
    payment_installments    TEXT,
    payment_value           TEXT,
    review_score            TEXT,
    gender                  TEXT,
    registration_year       TEXT,
    seller_city             TEXT,
    seller_state            TEXT,
    seller_tier             TEXT
)
SERVER file_server
OPTIONS (
    filename '/path/to/SYSTEM2_Boleto_Voucher.csv',  -- <-- update path
    format 'csv',
    header 'true',
    delimiter E'\t',
    null ''
);


-- ------------------------------------------------------------
-- 2C. Source Table (deduplicated, typed)
-- ------------------------------------------------------------
DROP TABLE IF EXISTS sa_boleto_voucher.src_boleto_voucher;

CREATE TABLE sa_boleto_voucher.src_boleto_voucher (
    order_id                TEXT,
    order_item_id           TEXT,
    date                    DATE,
    year                    SMALLINT,
    month                   SMALLINT,
    quarter                 SMALLINT,
    day_of_week             TEXT,
    week_of_year            SMALLINT,
    "timestamp"             TIMESTAMP,
    zip_code                TEXT,
    city                    TEXT,
    state                   TEXT,
    latitude                NUMERIC(18,10),
    longitude               NUMERIC(18,10),
    region                  TEXT,
    country                 TEXT,
    product_id              TEXT,
    subcategory             TEXT,
    category                TEXT,
    name_length             NUMERIC(10,2),
    description_length      NUMERIC(10,2),
    weight_g                NUMERIC(12,4),
    height_cm               NUMERIC(10,4),
    width_cm                NUMERIC(10,4),
    length_cm               NUMERIC(10,4),
    customer_id             TEXT,
    unique_id               TEXT,
    age_group               TEXT,
    loyalty_status          TEXT,
    order_status            TEXT,
    seller_id               TEXT,
    rating                  TEXT,
    seller_category         TEXT,
    price                   NUMERIC(12,4),
    freight_value           NUMERIC(12,4),
    product_cost            NUMERIC(12,4),
    shipping_cost           NUMERIC(12,4),
    payment_type            TEXT,
    payment_installments    NUMERIC(10,4),
    payment_value           NUMERIC(12,4),
    review_score            NUMERIC(10,4),
    gender                  TEXT,
    registration_year       SMALLINT,
    seller_city             TEXT,
    seller_state            TEXT,
    seller_tier             TEXT,

    -- metadata columns
    dwh_insert_date         TIMESTAMP DEFAULT NOW(),
    dwh_source_system       TEXT      DEFAULT 'SYSTEM2_Boleto_Voucher'
);


-- ------------------------------------------------------------
-- 2D. Load data from external table into source table
--     Deduplication: keep the first occurrence per (order_id, order_item_id)
-- ------------------------------------------------------------
INSERT INTO sa_boleto_voucher.src_boleto_voucher (
    order_id, order_item_id, date, year, month, quarter,
    day_of_week, week_of_year, "timestamp",
    zip_code, city, state, latitude, longitude, region, country,
    product_id, subcategory, category,
    name_length, description_length, weight_g, height_cm, width_cm, length_cm,
    customer_id, unique_id, age_group, loyalty_status, order_status,
    seller_id, rating, seller_category,
    price, freight_value, product_cost, shipping_cost,
    payment_type, payment_installments, payment_value,
    review_score, gender, registration_year,
    seller_city, seller_state, seller_tier
)
SELECT DISTINCT ON (order_id, order_item_id)
    order_id,
    order_item_id,
    TO_DATE(date, 'DD.MM.YYYY'),
    year::SMALLINT,
    month::SMALLINT,
    quarter::SMALLINT,
    day_of_week,
    week_of_year::SMALLINT,
    TO_TIMESTAMP("timestamp", 'DD.MM.YYYY HH24:MI'),
    zip_code,
    city,
    state,
    NULLIF(latitude,  '')::NUMERIC(18,10),
    NULLIF(longitude, '')::NUMERIC(18,10),
    region,
    country,
    product_id,
    subcategory,
    category,
    NULLIF(name_length,        '')::NUMERIC(10,2),
    NULLIF(description_length, '')::NUMERIC(10,2),
    NULLIF(weight_g,           '')::NUMERIC(12,4),
    NULLIF(height_cm,          '')::NUMERIC(10,4),
    NULLIF(width_cm,           '')::NUMERIC(10,4),
    NULLIF(length_cm,          '')::NUMERIC(10,4),
    customer_id,
    unique_id,
    age_group,
    loyalty_status,
    order_status,
    seller_id,
    rating,
    seller_category,
    NULLIF(price,                '')::NUMERIC(12,4),
    NULLIF(freight_value,        '')::NUMERIC(12,4),
    NULLIF(product_cost,         '')::NUMERIC(12,4),
    NULLIF(shipping_cost,        '')::NUMERIC(12,4),
    payment_type,
    NULLIF(payment_installments, '')::NUMERIC(10,4),
    NULLIF(payment_value,        '')::NUMERIC(12,4),
    NULLIF(review_score,         '')::NUMERIC(10,4),
    gender,
    NULLIF(registration_year,    '')::SMALLINT,
    seller_city,
    seller_state,
    seller_tier
FROM sa_boleto_voucher.ext_boleto_voucher
WHERE order_id IS NOT NULL
  AND order_id <> ''
ORDER BY order_id, order_item_id;
