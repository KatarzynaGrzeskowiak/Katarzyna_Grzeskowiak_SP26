-- ============================================================
-- STAGING LAYER - DDL/DML SCRIPTS
-- Source 1: SYSTEM1_CreditCard_DebitCard  (sa_credit_debit)
-- Source 2: SYSTEM2_Boleto_Voucher        (sa_boleto_voucher)
-- ============================================================


-- ============================================================
-- PREREQUISITE: create database, enable file_fdw extension
-- Run CREATE DATABASE from default 'postgres' db, then connect
-- ============================================================
-- CREATE DATABASE olist_dwh;
-- \c olist_dwh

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
CREATE FOREIGN TABLE IF NOT EXISTS sa_credit_debit.ext_credit_debit (
    order_id                 VARCHAR(2000),
    order_item_id            VARCHAR(2000),
    date                     VARCHAR(2000),
    year                     VARCHAR(2000),
    month                    VARCHAR(2000),
    quarter                  VARCHAR(2000),
    day_of_week              VARCHAR(2000),
    week_of_year             VARCHAR(2000),
    "timestamp"              VARCHAR(2000),
    zip_code                 VARCHAR(2000),
    city                     VARCHAR(2000),
    state                    VARCHAR(2000),
    latitude                 VARCHAR(2000),
    longitude                VARCHAR(2000),
    region                   VARCHAR(2000),
    country                  VARCHAR(2000),
    product_id               VARCHAR(2000),
    subcategory              VARCHAR(2000),
    category                 VARCHAR(2000),
    name_length              VARCHAR(2000),
    description_length       VARCHAR(2000),
    weight_g                 VARCHAR(2000),
    height_cm                VARCHAR(2000),
    width_cm                 VARCHAR(2000),
    length_cm                VARCHAR(2000),
    customer_id              VARCHAR(2000),
    unique_id                VARCHAR(2000),
    age_group                VARCHAR(2000),
    loyalty_status           VARCHAR(2000),
    order_status             VARCHAR(2000),
    seller_id                VARCHAR(2000),
    rating                   VARCHAR(2000),
    seller_category          VARCHAR(2000),
    price                    VARCHAR(2000),
    freight_value            VARCHAR(2000),
    payment_type             VARCHAR(2000),
    payment_installments     VARCHAR(2000),
    payment_value            VARCHAR(2000),
    review_score             VARCHAR(2000),
    customer_type            VARCHAR(2000),
    preferred_contact        VARCHAR(2000),
    seller_registration_date VARCHAR(2000),
    seller_rating_count      VARCHAR(2000),
    seller_region            VARCHAR(2000)
)
SERVER file_server
OPTIONS (
    filename 'C:\Program Files\PostgreSQL\18\data\SYSTEM1_CreditCard_DebitCard.csv',
    format 'csv',
    header 'true',
    delimiter ';',   -- <-- change if needed: ';' for semicolon, E'\t' for tab, ',' for comma,
    null ''
);

-- ------------------------------------------------------------
-- 1C. Source Table 
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sa_credit_debit.src_credit_debit (
    order_id                 VARCHAR(2000),
    order_item_id            VARCHAR(2000),
    date                     DATE,
    year                     SMALLINT,
    month                    SMALLINT,
    quarter                  SMALLINT,
    day_of_week              VARCHAR(2000),
    week_of_year             SMALLINT,
    "timestamp"              TIMESTAMP,
    zip_code                 VARCHAR(2000),
    city                     VARCHAR(2000),
    state                    VARCHAR(2000),
    latitude                 NUMERIC(18,10),
    longitude                NUMERIC(18,10),
    region                   VARCHAR(2000),
    country                  VARCHAR(2000),
    product_id               VARCHAR(2000),
    subcategory              VARCHAR(2000),
    category                 VARCHAR(2000),
    name_length              NUMERIC(10,2),
    description_length       NUMERIC(10,2),
    weight_g                 NUMERIC(12,4),
    height_cm                NUMERIC(10,4),
    width_cm                 NUMERIC(10,4),
    length_cm                NUMERIC(10,4),
    customer_id              VARCHAR(2000),
    unique_id                VARCHAR(2000),
    age_group                VARCHAR(2000),
    loyalty_status           VARCHAR(2000),
    order_status             VARCHAR(2000),
    seller_id                VARCHAR(2000),
    rating                   VARCHAR(2000),
    seller_category          VARCHAR(2000),
    price                    NUMERIC(12,4),
    freight_value            NUMERIC(12,4),
    payment_type             VARCHAR(2000),
    payment_installments     NUMERIC(10,4),
    payment_value            NUMERIC(12,4),
    review_score             NUMERIC(10,4),
    customer_type            VARCHAR(2000),
    preferred_contact        VARCHAR(2000),
    seller_registration_date DATE,
    seller_rating_count      INTEGER,
    seller_region            VARCHAR(2000),

    -- metadata columns
    dwh_insert_date          TIMESTAMP    DEFAULT NOW(),
    dwh_source_system        VARCHAR(2000) DEFAULT 'SYSTEM1_CreditCard_DebitCard'
);



-- ------------------------------------------------------------
-- 1D. Load data from external table into source table
--     TRUNCATE ensures clean re-run (reusable)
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
SELECT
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
    payment_type,
    NULLIF(payment_installments, '')::NUMERIC(10,4),
    NULLIF(payment_value,        '')::NUMERIC(12,4),
    NULLIF(review_score,         '')::NUMERIC(10,4),
    customer_type,
    preferred_contact,
    TO_DATE(seller_registration_date, 'DD.MM.YYYY'),
    NULLIF(seller_rating_count, '')::INTEGER,
    seller_region
FROM sa_credit_debit.ext_credit_debit ext
WHERE order_id IS NOT NULL
  AND order_id <> ''
  AND NOT EXISTS (
      SELECT 1
      FROM sa_credit_debit.src_credit_debit src
      WHERE src.order_id       = ext.order_id
        AND src.order_item_id  = ext.order_item_id
  );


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
CREATE FOREIGN TABLE IF NOT EXISTS sa_boleto_voucher.ext_boleto_voucher (
    order_id                VARCHAR(2000),
    order_item_id           VARCHAR(2000),
    date                    VARCHAR(2000),
    year                    VARCHAR(2000),
    month                   VARCHAR(2000),
    quarter                 VARCHAR(2000),
    day_of_week             VARCHAR(2000),
    week_of_year            VARCHAR(2000),
    "timestamp"             VARCHAR(2000),
    zip_code                VARCHAR(2000),
    city                    VARCHAR(2000),
    state                   VARCHAR(2000),
    latitude                VARCHAR(2000),
    longitude               VARCHAR(2000),
    region                  VARCHAR(2000),
    country                 VARCHAR(2000),
    product_id              VARCHAR(2000),
    subcategory             VARCHAR(2000),
    category                VARCHAR(2000),
    name_length             VARCHAR(2000),
    description_length      VARCHAR(2000),
    weight_g                VARCHAR(2000),
    height_cm               VARCHAR(2000),
    width_cm                VARCHAR(2000),
    length_cm               VARCHAR(2000),
    customer_id             VARCHAR(2000),
    unique_id               VARCHAR(2000),
    age_group               VARCHAR(2000),
    loyalty_status          VARCHAR(2000),
    order_status            VARCHAR(2000),
    seller_id               VARCHAR(2000),
    rating                  VARCHAR(2000),
    seller_category         VARCHAR(2000),
    price                   VARCHAR(2000),
    freight_value           VARCHAR(2000),
    product_cost            VARCHAR(2000),
    shipping_cost           VARCHAR(2000),
    payment_type            VARCHAR(2000),
    payment_installments    VARCHAR(2000),
    payment_value           VARCHAR(2000),
    review_score            VARCHAR(2000),
    gender                  VARCHAR(2000),
    registration_year       VARCHAR(2000),
    seller_city             VARCHAR(2000),
    seller_state            VARCHAR(2000),
    seller_tier             VARCHAR(2000)
)
SERVER file_server
OPTIONS (
    filename 'C:\Program Files\PostgreSQL\18\data\SYSTEM2_Boleto_Voucher.csv',
    format 'csv',
    header 'true',
    delimiter ';',   -- <-- change if needed: ';' for semicolon, E'\t' for tab, ',' for comma,
    null ''
);


-- ------------------------------------------------------------
-- 2C. Source Table (deduplicated, typed)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sa_boleto_voucher.src_boleto_voucher (
    order_id                VARCHAR(2000),
    order_item_id           VARCHAR(2000),
    date                    DATE,
    year                    SMALLINT,
    month                   SMALLINT,
    quarter                 SMALLINT,
    day_of_week             VARCHAR(2000),
    week_of_year            SMALLINT,
    "timestamp"             TIMESTAMP,
    zip_code                VARCHAR(2000),
    city                    VARCHAR(2000),
    state                   VARCHAR(2000),
    latitude                NUMERIC(18,10),
    longitude               NUMERIC(18,10),
    region                  VARCHAR(2000),
    country                 VARCHAR(2000),
    product_id              VARCHAR(2000),
    subcategory             VARCHAR(2000),
    category                VARCHAR(2000),
    name_length             NUMERIC(10,2),
    description_length      NUMERIC(10,2),
    weight_g                NUMERIC(12,4),
    height_cm               NUMERIC(10,4),
    width_cm                NUMERIC(10,4),
    length_cm               NUMERIC(10,4),
    customer_id             VARCHAR(2000),
    unique_id               VARCHAR(2000),
    age_group               VARCHAR(2000),
    loyalty_status          VARCHAR(2000),
    order_status            VARCHAR(2000),
    seller_id               VARCHAR(2000),
    rating                  VARCHAR(2000),
    seller_category         VARCHAR(2000),
    price                   NUMERIC(12,4),
    freight_value           NUMERIC(12,4),
    product_cost            NUMERIC(12,4),
    shipping_cost           NUMERIC(12,4),
    payment_type            VARCHAR(2000),
    payment_installments    NUMERIC(10,4),
    payment_value           NUMERIC(12,4),
    review_score            NUMERIC(10,4),
    gender                  VARCHAR(2000),
    registration_year       SMALLINT,
    seller_city             VARCHAR(2000),
    seller_state            VARCHAR(2000),
    seller_tier             VARCHAR(2000),

    -- metadata columns
    dwh_insert_date         TIMESTAMP     DEFAULT NOW(),
    dwh_source_system       VARCHAR(2000) DEFAULT 'SYSTEM2_Boleto_Voucher'
);

ALTER FOREIGN TABLE sa_boleto_voucher.ext_boleto_voucher
OPTIONS (SET delimiter ';');

-- ------------------------------------------------------------
-- 2D. Load data from external table into source table
--     TRUNCATE ensures clean re-run (reusable)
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
SELECT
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
FROM sa_boleto_voucher.ext_boleto_voucher ext
WHERE order_id IS NOT NULL
  AND order_id <> ''
  AND NOT EXISTS (
      SELECT 1
      FROM sa_boleto_voucher.src_boleto_voucher src
      WHERE src.order_id      = ext.order_id
        AND src.order_item_id = ext.order_item_id
  );
