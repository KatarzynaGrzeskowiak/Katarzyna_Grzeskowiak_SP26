/* =====================================================================
   DML SCRIPT - BUSINESS LAYER 3NF (BL_3NF)
   Purpose      : Fill BL_3NF objects from the existing staging (SA) layer:
                    sa_credit_debit.src_credit_debit    (System1: Credit Card & Debit Card)
                    sa_boleto_voucher.src_boleto_voucher (System2: Boleto & Voucher)
   Rerunnable   : Yes - every INSERT is an anti-join (LEFT JOIN ... IS NULL)
                  against the target table, so re-running the script never
                  creates duplicates.
   NULL handling: COALESCE()/NULLIF() used for every attribute that only
                  exists in one of the two source systems, and to cast
                  text-typed source columns (e.g. rating) safely.
   ===================================================================== */

-- =====================================================================
-- 0. DEFAULT ROWS ( -1 / n.a. ) - required in every table EXCEPT the
--    fact-equivalent tables CE_SALES and CE_SALE_ITEMS
-- =====================================================================


INSERT INTO BL_3NF.CE_COUNTRIES (COUNTRY_ID, COUNTRY_SRC_ID, COUNTRY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_COUNTRIES WHERE COUNTRY_ID = -1);

INSERT INTO BL_3NF.CE_REGIONS (REGION_ID, REGION_SRC_ID, REGION_NAME, COUNTRY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_REGIONS WHERE REGION_ID = -1);

INSERT INTO BL_3NF.CE_STATES (STATE_ID, STATE_SRC_ID, STATE_NAME, REGION_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_STATES WHERE STATE_ID = -1);

INSERT INTO BL_3NF.CE_CITIES (CITY_ID, CITY_SRC_ID, CITY_NAME, STATE_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_CITIES WHERE CITY_ID = -1);

INSERT INTO BL_3NF.CE_GEOGRAPHIES (GEOGRAPHY_ID, GEOGRAPHY_SRC_ID, ZIP_CODE, CITY_ID, LATITUDE, LONGITUDE, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', -1, 0, 0, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_GEOGRAPHIES WHERE GEOGRAPHY_ID = -1);

INSERT INTO BL_3NF.CE_CATEGORIES (CATEGORY_ID, CATEGORY_SRC_ID, CATEGORY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_CATEGORIES WHERE CATEGORY_ID = -1);

INSERT INTO BL_3NF.CE_SUBCATEGORIES (SUBCATEGORY_ID, SUBCATEGORY_SRC_ID, SUBCATEGORY_NAME, CATEGORY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_SUBCATEGORIES WHERE SUBCATEGORY_ID = -1);

INSERT INTO BL_3NF.CE_PRODUCTS (PRODUCT_ID, PRODUCT_SRC_ID, SUBCATEGORY_ID, PRODUCT_NAME_LENGTH, PRODUCT_DESCRIPTION_LENGTH,
                                 PRODUCT_WEIGHT_G, PRODUCT_HEIGHT_CM, PRODUCT_WIDTH_CM, PRODUCT_LENGTH_CM,
                                 SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', -1, 0, 0, 0, 0, 0, 0, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_PRODUCTS WHERE PRODUCT_ID = -1);

INSERT INTO BL_3NF.CE_YEARS (YEAR_ID, YEAR_SRC_ID, YEAR_NUM, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_YEARS WHERE YEAR_ID = -1);

INSERT INTO BL_3NF.CE_QUARTERS (QUARTER_ID, QUARTER_SRC_ID, QUARTER_NUM, YEAR_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', -1, -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_QUARTERS WHERE QUARTER_ID = -1);

INSERT INTO BL_3NF.CE_MONTHS (MONTH_ID, MONTH_SRC_ID, MONTH_NUM, QUARTER_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', -1, -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_MONTHS WHERE MONTH_ID = -1);

INSERT INTO BL_3NF.CE_DATES (DATE_ID, DATE_SRC_ID, FULL_DATE_DT, DAY_OF_WEEK, WEEK_OF_YEAR, MONTH_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', DATE '1900-01-01', 'n.a.', -1, -1, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_DATES WHERE DATE_ID = -1);

INSERT INTO BL_3NF.CE_SELLERS (SELLER_ID, SELLER_SRC_ID, CITY_ID, SELLER_RATING, SELLER_CATEGORY, SELLER_TIER,
                                SELLER_REGISTRATION_DT, SELLER_RATING_COUNT, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', -1, 0, 'n.a.', 'n.a.', DATE '1900-01-01', 0, 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_SELLERS WHERE SELLER_ID = -1);

INSERT INTO BL_3NF.CE_PAYMENTS (PAYMENT_ID, PAYMENT_SRC_ID, PAYMENT_TYPE_NAME, PAYMENT_TYPE_DESC, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', 'n.a.', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_PAYMENTS WHERE PAYMENT_ID = -1);

INSERT INTO BL_3NF.CE_CUSTOMERS_SCD (CUSTOMER_ID, CUSTOMER_SRC_ID, CUSTOMER_UNIQUE_SRC_ID, GEOGRAPHY_ID, AGE_GROUP, LOYALTY_STATUS,
                                      GENDER, CUSTOMER_TYPE, PREFERRED_CONTACT, REGISTRATION_YEAR,
                                      START_DT, END_DT, IS_ACTIVE, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT -1, 'n.a.', 'n.a.', -1, 'n.a.', 'n.a.', 'n.a.', 'n.a.', 'n.a.', -1,
       DATE '1990-01-01', DATE '9999-12-31', 'Y', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_CUSTOMERS_SCD WHERE CUSTOMER_ID = -1);

COMMIT;

-- =====================================================================
-- 1. GEOGRAPHY HIERARCHY
--    country / region / state / city / zip_code / latitude / longitude
--    combined from both staging tables via UNION ALL, loaded top-down.
--    LEFT JOIN target IS NULL = anti-join = no duplicates on re-run.
-- =====================================================================
CREATE TEMP TABLE IF NOT EXISTS TMP_GEO_SRC AS
SELECT DISTINCT
    COALESCE(country, 'n.a.') AS country,
    COALESCE(region, 'n.a.') AS region,
    COALESCE(state, 'n.a.') AS state,
    COALESCE(city, 'n.a.') AS city,
    COALESCE(zip_code, 'n.a.') AS zip_code,
    COALESCE(latitude, 0) AS latitude,
    COALESCE(longitude, 0) AS longitude,
    dwh_source_system AS src_system,
    'sa_credit_debit.src_credit_debit' AS src_entity
FROM sa_credit_debit.src_credit_debit
UNION
SELECT DISTINCT
    COALESCE(country, 'n.a.'),
    COALESCE(region, 'n.a.'),
    COALESCE(state, 'n.a.'),
    COALESCE(city, 'n.a.'),
    COALESCE(zip_code, 'n.a.'),
    COALESCE(latitude, 0),
    COALESCE(longitude, 0),
    dwh_source_system,
    'sa_boleto_voucher.src_boleto_voucher'
FROM sa_boleto_voucher.src_boleto_voucher;

-- 1.1 CE_COUNTRIES (Tylko unikalne nazwy państw)
INSERT INTO BL_3NF.CE_COUNTRIES (COUNTRY_ID, COUNTRY_SRC_ID, COUNTRY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_COUNTRY_ID'), s.country, s.country, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (country) country, src_system, src_entity
    FROM TMP_GEO_SRC
    ORDER BY country
) s
-- NOTE ON 'EXCLUDED.' KEYWORD (SCD TYPE 1 IMPLEMENTATION):
-- The 'EXCLUDED' keyword refers to a special, temporary virtual table created automatically by the database during an UPSERT (ON CONFLICT).
-- It holds the new rows coming from the SELECT query that were rejected because their business key already exists in the target table.
-- By using 'EXCLUDED.column_name', we instruct the database to take that new incoming value from staging and overwrite the old existing record.
ON CONFLICT (COUNTRY_SRC_ID) DO UPDATE SET
    COUNTRY_NAME  = EXCLUDED.COUNTRY_NAME,-- 'EXCLUDED' holds the new incoming staging data causing the conflict
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT     = CURRENT_DATE;

-- 1.2 CE_REGIONS
INSERT INTO BL_3NF.CE_REGIONS (REGION_ID, REGION_SRC_ID, REGION_NAME, COUNTRY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_REGION_ID'), s.region, s.region, c.COUNTRY_ID, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (region, country) region, country, src_system, src_entity
    FROM TMP_GEO_SRC
    ORDER BY region, country
) s
INNER JOIN BL_3NF.CE_COUNTRIES c ON LOWER(c.COUNTRY_SRC_ID) = LOWER(s.country)
ON CONFLICT (REGION_SRC_ID) DO UPDATE SET
    REGION_NAME   = EXCLUDED.REGION_NAME,
    COUNTRY_ID    = EXCLUDED.COUNTRY_ID,
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT     = CURRENT_DATE;

-- 1.3 CE_STATES
INSERT INTO BL_3NF.CE_STATES (STATE_ID, STATE_SRC_ID, STATE_NAME, REGION_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_STATE_ID'), s.state, s.state, r.REGION_ID, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (state, region) state, region, src_system, src_entity
    FROM TMP_GEO_SRC
    ORDER BY state, region
) s
INNER JOIN BL_3NF.CE_REGIONS r ON LOWER(r.REGION_SRC_ID) = LOWER(s.region)
ON CONFLICT (STATE_SRC_ID) DO UPDATE SET
    STATE_NAME    = EXCLUDED.STATE_NAME,
    REGION_ID     = EXCLUDED.REGION_ID,
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT     = CURRENT_DATE;

-- 1.4 CE_CITIES
INSERT INTO BL_3NF.CE_CITIES (CITY_ID, CITY_SRC_ID, CITY_NAME, STATE_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_CITY_ID'), s.city, s.city, st.STATE_ID, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (city, state) city, state, src_system, src_entity
    FROM TMP_GEO_SRC
    ORDER BY city, state
) s
INNER JOIN BL_3NF.CE_STATES st ON LOWER(st.STATE_SRC_ID) = LOWER(s.state)
ON CONFLICT (CITY_SRC_ID) DO UPDATE SET
    CITY_NAME     = EXCLUDED.CITY_NAME,
    STATE_ID      = EXCLUDED.STATE_ID,
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT     = CURRENT_DATE;

-- 1.5 CE_GEOGRAPHIES (Deduplikacja po kluczu ZIP_CODE!)
INSERT INTO BL_3NF.CE_GEOGRAPHIES (GEOGRAPHY_ID, GEOGRAPHY_SRC_ID, ZIP_CODE, CITY_ID, LATITUDE, LONGITUDE, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_GEOGRAPHY_ID'), s.zip_code, s.zip_code, COALESCE(ci.CITY_ID, -1), s.latitude, s.longitude, s.src_system, s.src_entity
FROM (
    -- DISTINCT ON gwarantuje, że jeden kod pocztowy pojawi się TYLKO RAZ w procesie ładowania
    SELECT DISTINCT ON (zip_code) zip_code, city, latitude, longitude, src_system, src_entity
    FROM TMP_GEO_SRC
    ORDER BY zip_code, city
) s
LEFT JOIN BL_3NF.CE_CITIES ci ON LOWER(ci.CITY_SRC_ID) = LOWER(s.city)
ON CONFLICT (GEOGRAPHY_SRC_ID) DO UPDATE SET
    ZIP_CODE      = EXCLUDED.ZIP_CODE,
    CITY_ID       = EXCLUDED.CITY_ID,
    LATITUDE      = EXCLUDED.LATITUDE,
    LONGITUDE     = EXCLUDED.LONGITUDE,
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT     = CURRENT_DATE;

DROP TABLE IF EXISTS TMP_GEO_SRC;
COMMIT;

-- =====================================================================
-- 2. PRODUCT HIERARCHY
-- =====================================================================
CREATE TEMP TABLE IF NOT EXISTS TMP_PRODUCT_SRC AS
SELECT product_id, category, subcategory, name_length, description_length, weight_g, height_cm, width_cm, length_cm,
       dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
FROM sa_credit_debit.src_credit_debit
UNION ALL
SELECT product_id, category, subcategory, name_length, description_length, weight_g, height_cm, width_cm, length_cm,
       dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'
FROM sa_boleto_voucher.src_boleto_voucher;

-- 2.1 CE_CATEGORIES
INSERT INTO BL_3NF.CE_CATEGORIES (CATEGORY_ID, CATEGORY_SRC_ID, CATEGORY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_CATEGORY_ID'), s.category_name, s.category_name, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (category) COALESCE(category, 'n.a.') AS category_name, src_system, src_entity
    FROM TMP_PRODUCT_SRC
    ORDER BY category
) s
ON CONFLICT (CATEGORY_SRC_ID) DO UPDATE SET
    CATEGORY_NAME = EXCLUDED.CATEGORY_NAME,
    SOURCE_SYSTEM = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT     = CURRENT_DATE;

-- 2.2 CE_SUBCATEGORIES
INSERT INTO BL_3NF.CE_SUBCATEGORIES (SUBCATEGORY_ID, SUBCATEGORY_SRC_ID, SUBCATEGORY_NAME, CATEGORY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_SUBCATEGORY_ID'), s.subcategory_name, s.subcategory_name, c.CATEGORY_ID, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT COALESCE(subcategory, 'n.a.') AS subcategory_name, COALESCE(category, 'n.a.') AS category_name, src_system, src_entity
    FROM TMP_PRODUCT_SRC
    ORDER BY subcategory, category
) s
LEFT JOIN BL_3NF.CE_CATEGORIES c ON LOWER(c.CATEGORY_SRC_ID) = LOWER(s.category_name)
ON CONFLICT (SUBCATEGORY_SRC_ID) DO UPDATE SET
    SUBCATEGORY_NAME = EXCLUDED.SUBCATEGORY_NAME,
    CATEGORY_ID      = EXCLUDED.CATEGORY_ID,
    SOURCE_SYSTEM    = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY    = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT        = CURRENT_DATE;

-- 2.3 CE_PRODUCTS
INSERT INTO BL_3NF.CE_PRODUCTS (PRODUCT_ID, PRODUCT_SRC_ID, SUBCATEGORY_ID, PRODUCT_NAME_LENGTH, PRODUCT_DESCRIPTION_LENGTH,
                                 PRODUCT_WEIGHT_G, PRODUCT_HEIGHT_CM, PRODUCT_WIDTH_CM, PRODUCT_LENGTH_CM,
                                 SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_PRODUCT_ID'), s.product_id, sc.SUBCATEGORY_ID, s.name_length, s.description_length,
       s.weight_g, s.height_cm, s.width_cm, s.length_cm, s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (product_id)
           product_id, COALESCE(subcategory, 'n.a.') AS subcategory_name,
           COALESCE(name_length, 0) AS name_length, COALESCE(description_length, 0) AS description_length,
           COALESCE(weight_g, 0) AS weight_g, COALESCE(height_cm, 0) AS height_cm,
           COALESCE(width_cm, 0) AS width_cm, COALESCE(length_cm, 0) AS length_cm, src_system, src_entity
    FROM TMP_PRODUCT_SRC
    ORDER BY product_id
) s
LEFT JOIN BL_3NF.CE_SUBCATEGORIES sc ON LOWER(sc.SUBCATEGORY_SRC_ID) = LOWER(s.subcategory_name)
ON CONFLICT (PRODUCT_SRC_ID) DO UPDATE SET
    SUBCATEGORY_ID             = EXCLUDED.SUBCATEGORY_ID,
    PRODUCT_NAME_LENGTH        = EXCLUDED.PRODUCT_NAME_LENGTH,
    PRODUCT_DESCRIPTION_LENGTH = EXCLUDED.PRODUCT_DESCRIPTION_LENGTH,
    PRODUCT_WEIGHT_G           = EXCLUDED.PRODUCT_WEIGHT_G,
    PRODUCT_HEIGHT_CM          = EXCLUDED.PRODUCT_HEIGHT_CM,
    PRODUCT_WIDTH_CM           = EXCLUDED.PRODUCT_WIDTH_CM,
    PRODUCT_LENGTH_CM          = EXCLUDED.PRODUCT_LENGTH_CM,
    SOURCE_SYSTEM              = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY              = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT                  = CURRENT_DATE;

DROP TABLE IF EXISTS TMP_PRODUCT_SRC;
COMMIT;

-- =====================================================================
-- 3. CALENDAR HIERARCHY
--    "date" is already a proper DATE column in both staging tables.
-- =====================================================================
CREATE TEMP TABLE IF NOT EXISTS TMP_DATE_SRC AS
SELECT DISTINCT date FROM sa_credit_debit.src_credit_debit
UNION
SELECT DISTINCT date FROM sa_boleto_voucher.src_boleto_voucher;

-- 3.1 CE_YEARS
INSERT INTO BL_3NF.CE_YEARS (YEAR_ID, YEAR_SRC_ID, YEAR_NUM, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_YEAR_ID'), CAST(EXTRACT(YEAR FROM s.date) AS VARCHAR(10)), CAST(EXTRACT(YEAR FROM s.date) AS INT),
       'sa_credit_debit+sa_boleto_voucher', 'src_credit_debit+src_boleto_voucher'
FROM (SELECT DISTINCT date FROM TMP_DATE_SRC WHERE date IS NOT NULL) s
ON CONFLICT (YEAR_SRC_ID) DO UPDATE SET
    YEAR_NUM  = EXCLUDED.YEAR_NUM,
    UPDATE_DT = CURRENT_DATE;

-- 3.2 CE_QUARTERS
INSERT INTO BL_3NF.CE_QUARTERS (QUARTER_ID, QUARTER_SRC_ID, QUARTER_NUM, YEAR_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_QUARTER_ID'), s.q_src_id, s.q_num, y.YEAR_ID, 'sa_credit_debit+sa_boleto_voucher', 'src_credit_debit+src_boleto_voucher'
FROM (
    SELECT DISTINCT CAST(EXTRACT(YEAR FROM date) AS VARCHAR(10)) || '-Q' || CAST(EXTRACT(QUARTER FROM date) AS VARCHAR(1)) AS q_src_id,
           CAST(EXTRACT(QUARTER FROM date) AS INT) AS q_num,
           CAST(EXTRACT(YEAR FROM date) AS VARCHAR(10)) AS year_src_id
    FROM TMP_DATE_SRC WHERE date IS NOT NULL
) s
LEFT JOIN BL_3NF.CE_YEARS y ON y.YEAR_SRC_ID = s.year_src_id
ON CONFLICT (QUARTER_SRC_ID) DO UPDATE SET
    QUARTER_NUM = EXCLUDED.QUARTER_NUM,
    YEAR_ID     = EXCLUDED.YEAR_ID,
    UPDATE_DT   = CURRENT_DATE;

-- 3.3 CE_MONTHS
INSERT INTO BL_3NF.CE_MONTHS (MONTH_ID, MONTH_SRC_ID, MONTH_NUM, QUARTER_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_MONTH_ID'), s.m_src_id, s.m_num, q.QUARTER_ID, 'sa_credit_debit+sa_boleto_voucher', 'src_credit_debit+src_boleto_voucher'
FROM (
    SELECT DISTINCT CAST(EXTRACT(YEAR FROM date) AS VARCHAR(10)) || '-' || LPAD(CAST(EXTRACT(MONTH FROM date) AS VARCHAR(2)), 2, '0') AS m_src_id,
           CAST(EXTRACT(MONTH FROM date) AS INT) AS m_num,
           CAST(EXTRACT(YEAR FROM date) AS VARCHAR(10)) || '-Q' || CAST(EXTRACT(QUARTER FROM date) AS VARCHAR(1)) AS q_src_id
    FROM TMP_DATE_SRC WHERE date IS NOT NULL
) s
LEFT JOIN BL_3NF.CE_QUARTERS q ON q.QUARTER_SRC_ID = s.q_src_id
ON CONFLICT (MONTH_SRC_ID) DO UPDATE SET
    MONTH_NUM  = EXCLUDED.MONTH_NUM,
    QUARTER_ID = EXCLUDED.QUARTER_ID,
    UPDATE_DT  = CURRENT_DATE;

-- 3.4 CE_DATES (day_of_week / week_of_year taken directly from staging
--     where available, recomputed as a fallback via COALESCE)
CREATE TEMP TABLE IF NOT EXISTS TMP_DATE_ATTR AS
SELECT DISTINCT date, day_of_week, week_of_year FROM sa_credit_debit.src_credit_debit
UNION
SELECT DISTINCT date, day_of_week, week_of_year FROM sa_boleto_voucher.src_boleto_voucher;

INSERT INTO BL_3NF.CE_DATES (DATE_ID, DATE_SRC_ID, FULL_DATE_DT, DAY_OF_WEEK, WEEK_OF_YEAR, MONTH_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_DATE_ID'), s.date_src_id, s.date, s.day_of_week, s.week_of_year, m.MONTH_ID,
       'sa_credit_debit+sa_boleto_voucher', 'src_credit_debit+src_boleto_voucher'
FROM (
    SELECT DISTINCT CAST(date AS VARCHAR(20)) AS date_src_id, date,
           COALESCE(day_of_week, TO_CHAR(date, 'FMDay')) AS day_of_week,
           COALESCE(week_of_year, CAST(EXTRACT(WEEK FROM date) AS INT)) AS week_of_year,
           CAST(EXTRACT(YEAR FROM date) AS VARCHAR(10)) || '-' || LPAD(CAST(EXTRACT(MONTH FROM date) AS VARCHAR(2)), 2, '0') AS month_src_id
    FROM TMP_DATE_ATTR WHERE date IS NOT NULL
) s
LEFT JOIN BL_3NF.CE_MONTHS m ON m.MONTH_SRC_ID = s.month_src_id
ON CONFLICT (DATE_SRC_ID) DO UPDATE SET
    FULL_DATE_DT = EXCLUDED.FULL_DATE_DT,
    DAY_OF_WEEK  = EXCLUDED.DAY_OF_WEEK,
    WEEK_OF_YEAR = EXCLUDED.WEEK_OF_YEAR,
    MONTH_ID     = EXCLUDED.MONTH_ID,
    UPDATE_DT    = CURRENT_DATE;

DROP TABLE IF EXISTS TMP_DATE_SRC;
DROP TABLE IF EXISTS TMP_DATE_ATTR;
COMMIT;

-- =====================================================================
-- 4. CE_SELLERS (System1 has seller_region/seller_registration_date/
--    seller_rating_count; System2 has seller_city/seller_state/seller_tier.
--    "rating" is TEXT in staging -> cast via NULLIF/::NUMERIC.)
-- =====================================================================
CREATE TEMP TABLE IF NOT EXISTS TMP_SELLER_SRC AS
SELECT seller_id, rating, seller_category, city AS city_name,
       CAST(NULL AS TEXT) AS seller_tier, seller_registration_date, seller_rating_count,
       dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
FROM sa_credit_debit.src_credit_debit
UNION ALL
SELECT seller_id, rating, seller_category, seller_city AS city_name,
       seller_tier, CAST(NULL AS DATE) AS seller_registration_date, CAST(NULL AS INTEGER) AS seller_rating_count,
       dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'
FROM sa_boleto_voucher.src_boleto_voucher;

INSERT INTO BL_3NF.CE_SELLERS (SELLER_ID, SELLER_SRC_ID, CITY_ID, SELLER_RATING, SELLER_CATEGORY, SELLER_TIER,
                                SELLER_REGISTRATION_DT, SELLER_RATING_COUNT, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_SELLER_ID'), s.seller_id, COALESCE(ci.CITY_ID, -1), s.seller_rating, s.seller_category,
       s.seller_tier, s.seller_registration_date, s.seller_rating_count, s.src_system, s.src_entity
FROM (
    -- Gwarancja 1: Wybieramy dokładnie JEDEN wiersz dla każdego unikalnego seller_id
    SELECT DISTINCT ON (seller_id)
           seller_id,
           CASE
               WHEN rating ~ '^-?[0-9]+([.,][0-9]+)?$'
               THEN REPLACE(rating, ',', '.')::NUMERIC(5,2)
               ELSE 0
           END AS seller_rating,
           COALESCE(seller_category, 'n.a.') AS seller_category,
           COALESCE(seller_tier, 'n.a.') AS seller_tier,
           COALESCE(seller_registration_date, DATE '1900-01-01') AS seller_registration_date,
           COALESCE(seller_rating_count, 0) AS seller_rating_count,
           COALESCE(city_name, 'n.a.') AS city_name,
           src_system,
           src_entity
    FROM TMP_SELLER_SRC
    ORDER BY seller_id
) s
-- Gwarancja 2: Zabezpieczenie przed zdublowanymi miastami o tej samej nazwie
LEFT JOIN (
    SELECT DISTINCT ON (CITY_SRC_ID) CITY_SRC_ID, CITY_ID
    FROM BL_3NF.CE_CITIES
    ORDER BY CITY_SRC_ID, CITY_ID
) ci ON LOWER(ci.CITY_SRC_ID) = LOWER(s.city_name)
ON CONFLICT (SELLER_SRC_ID) DO UPDATE SET
    CITY_ID                = EXCLUDED.CITY_ID,
    SELLER_RATING          = EXCLUDED.SELLER_RATING,
    SELLER_CATEGORY        = EXCLUDED.SELLER_CATEGORY,
    SELLER_TIER            = EXCLUDED.SELLER_TIER,
    SELLER_REGISTRATION_DT = EXCLUDED.SELLER_REGISTRATION_DT,
    SELLER_RATING_COUNT    = EXCLUDED.SELLER_RATING_COUNT,
    SOURCE_SYSTEM          = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY          = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT              = CURRENT_DATE;

DROP TABLE IF EXISTS TMP_SELLER_SRC;
COMMIT;


-- =====================================================================
-- 5. CE_PAYMENTS
-- =====================================================================
INSERT INTO BL_3NF.CE_PAYMENTS (PAYMENT_ID, PAYMENT_SRC_ID, PAYMENT_TYPE_NAME, PAYMENT_TYPE_DESC, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_PAYMENT_ID'), s.payment_type, s.payment_type, INITCAP(REPLACE(s.payment_type, '_', ' ')) || ' Payment', s.src_system, s.src_entity
FROM (
    SELECT DISTINCT ON (payment_type) payment_type, src_system, src_entity
    FROM (
        SELECT COALESCE(payment_type, 'n.a.') AS payment_type, dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity FROM sa_credit_debit.src_credit_debit
        UNION ALL
        SELECT COALESCE(payment_type, 'n.a.'), dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher' FROM sa_boleto_voucher.src_boleto_voucher
    ) inner_src
    ORDER BY payment_type
) s
ON CONFLICT (PAYMENT_SRC_ID) DO UPDATE SET
    PAYMENT_TYPE_NAME = EXCLUDED.PAYMENT_TYPE_NAME,
    PAYMENT_TYPE_DESC = EXCLUDED.PAYMENT_TYPE_DESC,
    SOURCE_SYSTEM     = EXCLUDED.SOURCE_SYSTEM,
    SOURCE_ENTITY     = EXCLUDED.SOURCE_ENTITY,
    UPDATE_DT         = CURRENT_DATE;

COMMIT;


-- =====================================================================
-- 6. CE_CUSTOMERS_SCD (Type 2)
-- =====================================================================

-- STEP 6.1: Extract raw customer data from staging tables using UNION ALL
CREATE TEMP TABLE IF NOT EXISTS TMP_CUSTOMER_SRC AS
SELECT customer_id, unique_id, zip_code, age_group, loyalty_status,
       CAST(NULL AS TEXT) AS gender, customer_type, preferred_contact, CAST(NULL AS INTEGER) AS registration_year,
       dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
FROM sa_credit_debit.src_credit_debit
UNION ALL
SELECT customer_id, unique_id, zip_code, age_group, loyalty_status,
       gender, CAST(NULL AS TEXT) AS customer_type, CAST(NULL AS TEXT) AS preferred_contact, registration_year,
       dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'
FROM sa_boleto_voucher.src_boleto_voucher;

-- STEP 6.2: Deduplicate records by customer_id and apply default values for nulls
CREATE TEMP TABLE IF NOT EXISTS TMP_CUSTOMER_DEDUP AS
SELECT DISTINCT ON (customer_id)
        customer_id,
        COALESCE(unique_id, 'n.a.') AS unique_id,
        COALESCE(zip_code, 'n.a.') AS zip_code,
        COALESCE(age_group, 'n.a.') AS age_group,
        COALESCE(loyalty_status, 'n.a.') AS loyalty_status,
        COALESCE(gender, 'n.a.') AS gender,
        COALESCE(customer_type, 'n.a.') AS customer_type,
        COALESCE(preferred_contact, 'n.a.') AS preferred_contact,
        COALESCE(registration_year, -1) AS registration_year,
        src_system,
        src_entity
FROM TMP_CUSTOMER_SRC
ORDER BY customer_id;

-- STEP 6.3: Identify target records that need to be expired due to changes in LOYALTY_STATUS
-- This acts as a driving table to decouple the UPDATE and INSERT phases within the transaction
CREATE TEMP TABLE IF NOT EXISTS TMP_CUST_TO_CLOSE AS
SELECT t.CUSTOMER_SRC_ID
FROM BL_3NF.CE_CUSTOMERS_SCD t
INNER JOIN TMP_CUSTOMER_DEDUP s ON t.CUSTOMER_SRC_ID = s.customer_id
WHERE t.IS_ACTIVE = 'Y'
  AND t.LOYALTY_STATUS <> s.loyalty_status;


-- STEP 6.4: Expire the historical records by setting END_DT and marking IS_ACTIVE as 'N'
UPDATE BL_3NF.CE_CUSTOMERS_SCD t
SET END_DT = CURRENT_DATE - 1,
    IS_ACTIVE = 'N'
FROM TMP_CUST_TO_CLOSE c
WHERE t.CUSTOMER_SRC_ID = c.CUSTOMER_SRC_ID
  AND t.IS_ACTIVE = 'Y';

-- STEP 6.5: Insert brand new customers AND the new active history versions for existing customers
INSERT INTO BL_3NF.CE_CUSTOMERS_SCD (CUSTOMER_ID, CUSTOMER_SRC_ID, CUSTOMER_UNIQUE_SRC_ID, GEOGRAPHY_ID, AGE_GROUP, LOYALTY_STATUS,
                                      GENDER, CUSTOMER_TYPE, PREFERRED_CONTACT, REGISTRATION_YEAR,
                                      START_DT, END_DT, IS_ACTIVE, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_CUSTOMER_ID'), s.customer_id, s.unique_id, COALESCE(g.GEOGRAPHY_ID, -1), s.age_group, s.loyalty_status,
       s.gender, s.customer_type, s.preferred_contact, s.registration_year,
       CURRENT_DATE, DATE '9999-12-31', 'Y', s.src_system, s.src_entity
FROM TMP_CUSTOMER_DEDUP s
LEFT JOIN (
    SELECT DISTINCT ON (GEOGRAPHY_SRC_ID) GEOGRAPHY_SRC_ID, GEOGRAPHY_ID
    FROM BL_3NF.CE_GEOGRAPHIES
    ORDER BY GEOGRAPHY_SRC_ID, GEOGRAPHY_ID
) g ON g.GEOGRAPHY_SRC_ID = s.zip_code
-- Join against the target table to see if an active version already exists
LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD t ON t.CUSTOMER_SRC_ID = s.customer_id AND t.IS_ACTIVE = 'Y'
-- Process condition: Insert if the customer is entirely new OR if their previous version was just expired
WHERE t.CUSTOMER_ID IS NULL
   OR s.customer_id IN (SELECT CUSTOMER_SRC_ID FROM TMP_CUST_TO_CLOSE);

-- Clean up session-level temporary objects
DROP TABLE IF EXISTS TMP_CUSTOMER_SRC;
DROP TABLE IF EXISTS TMP_CUSTOMER_DEDUP;
DROP TABLE IF EXISTS TMP_CUST_TO_CLOSE;
COMMIT;

-- =====================================================================
-- 7. CE_SALES (header - one row per distinct order)
-- =====================================================================
CREATE TEMP TABLE IF NOT EXISTS TMP_ORDER_SRC AS
SELECT order_id, order_status, date, customer_id, payment_type, payment_installments, payment_value, review_score,
       dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
FROM sa_credit_debit.src_credit_debit
UNION ALL
SELECT order_id, order_status, date, customer_id, payment_type, payment_installments, payment_value, review_score,
       dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'
FROM sa_boleto_voucher.src_boleto_voucher;

INSERT INTO BL_3NF.CE_SALES (SALES_ID, SALES_SRC_ID, CUSTOMER_ID, PAYMENT_ID, DATE_ID, ORDER_STATUS,
                              PAYMENT_VALUE, PAYMENT_INSTALLMENTS, REVIEW_SCORE, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_SALES_ID'), s.order_id, COALESCE(cu.CUSTOMER_ID, -1), COALESCE(p.PAYMENT_ID, -1), COALESCE(d.DATE_ID, -1),
       COALESCE(s.order_status, 'n.a.'), s.payment_value, s.payment_installments, s.review_score, s.src_system, s.src_entity
FROM (
    -- Deduplicate order rows from staging to ensure one row per order_id
    SELECT DISTINCT ON (order_id)
           order_id, order_status, date, customer_id, COALESCE(payment_type, 'n.a.') AS payment_type,
           payment_installments, payment_value, review_score, src_system, src_entity
    FROM TMP_ORDER_SRC
    ORDER BY order_id
) s
-- Map to the current active version of the customer (SCD Type 2)
LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD cu ON cu.CUSTOMER_SRC_ID = s.customer_id AND cu.IS_ACTIVE = 'Y'
-- Safe join to payments dictionary to prevent cartesian product
LEFT JOIN (
    SELECT DISTINCT ON (PAYMENT_SRC_ID) PAYMENT_SRC_ID, PAYMENT_ID
    FROM BL_3NF.CE_PAYMENTS
    ORDER BY PAYMENT_SRC_ID, PAYMENT_ID
) p ON LOWER(p.PAYMENT_SRC_ID) = LOWER(s.payment_type)
-- Safe join to dates dictionary using identical text formatting
LEFT JOIN (
    SELECT DISTINCT ON (DATE_SRC_ID) DATE_SRC_ID, DATE_ID
    FROM BL_3NF.CE_DATES
    ORDER BY DATE_SRC_ID, DATE_ID
) d ON d.DATE_SRC_ID = TO_CHAR(s.date, 'YYYY-MM-DD')
-- Anti-join to guarantee rerunnability and avoid duplicates
LEFT JOIN BL_3NF.CE_SALES t ON t.SALES_SRC_ID = s.order_id
WHERE t.SALES_ID IS NULL;

DROP TABLE IF EXISTS TMP_ORDER_SRC;
COMMIT;

-- =====================================================================
-- 8. CE_SALE_ITEMS (line item - one row per order_item)
--    product_cost / shipping_cost only exist in sa_boleto_voucher.
-- =====================================================================
INSERT INTO BL_3NF.CE_SALE_ITEMS (SALE_ITEM_ID, SALE_ITEM_SRC_ID, SALES_ID, PRODUCT_ID, SELLER_ID,
                                   PRICE, FREIGHT_VALUE, PRODUCT_COST, SHIPPING_COST, SOURCE_SYSTEM, SOURCE_ENTITY)
SELECT NEXTVAL('BL_3NF.SEQ_SALE_ITEM_ID'), s.order_id || '-' || s.order_item_id, COALESCE(sa.SALES_ID, -1), COALESCE(pr.PRODUCT_ID, -1), COALESCE(se.SELLER_ID, -1),
       s.price, s.freight_value, s.product_cost, s.shipping_cost, s.src_system, s.src_entity
FROM (
    -- Combine transaction items from both staging environments
    SELECT order_id, order_item_id, product_id, seller_id, price, freight_value,
           CAST(NULL AS NUMERIC(12,4)) AS product_cost, CAST(NULL AS NUMERIC(12,4)) AS shipping_cost,
           dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
    FROM sa_credit_debit.src_credit_debit
    UNION ALL
    SELECT order_id, order_item_id, product_id, seller_id, price, freight_value,
           product_cost, shipping_cost, dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'
    FROM sa_boleto_voucher.src_boleto_voucher
) s
-- Safe join to parent sales header table to avoid row duplication
LEFT JOIN (
    SELECT DISTINCT ON (SALES_SRC_ID) SALES_SRC_ID, SALES_ID
    FROM BL_3NF.CE_SALES
    ORDER BY SALES_SRC_ID, SALES_ID
) sa ON sa.SALES_SRC_ID = s.order_id
-- Safe join to products dictionary to prevent cartesian product
LEFT JOIN (
    SELECT DISTINCT ON (PRODUCT_SRC_ID) PRODUCT_SRC_ID, PRODUCT_ID
    FROM BL_3NF.CE_PRODUCTS
    ORDER BY PRODUCT_SRC_ID, PRODUCT_ID
) pr ON pr.PRODUCT_SRC_ID = s.product_id
-- Safe join to sellers dictionary to prevent cartesian product
LEFT JOIN (
    SELECT DISTINCT ON (SELLER_SRC_ID) SELLER_SRC_ID, SELLER_ID
    FROM BL_3NF.CE_SELLERS
    ORDER BY SELLER_SRC_ID, SELLER_ID
) se ON se.SELLER_SRC_ID = s.seller_id
-- Anti-join on composite business key to guarantee script rerunnability
LEFT JOIN BL_3NF.CE_SALE_ITEMS t ON t.SALE_ITEM_SRC_ID = s.order_id || '-' || s.order_item_id
WHERE t.SALE_ITEM_ID IS NULL;

COMMIT;

-- =====================================================================
-- END OF DML SCRIPT
-- =====================================================================
