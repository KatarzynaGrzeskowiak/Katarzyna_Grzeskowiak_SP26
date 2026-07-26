-- ============================================================================
-- 1. PRIVILEGES & SCHEMA PREPARATION
-- ============================================================================
GRANT USAGE ON SCHEMA BL_DM TO bl_cl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA BL_DM TO bl_cl;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA BL_DM TO bl_cl;

-- ============================================================================
-- 2. COMPOSITE TYPES CREATION
-- ============================================================================
DO $$
BEGIN
    BEGIN
        CREATE TYPE BL_CL.TYPE_DIM_PRODUCT_REC AS (
            product_src_id VARCHAR,
            category VARCHAR,
            subcategory VARCHAR,
            name_length INT,
            description_length INT,
            weight_g NUMERIC,
            height_cm NUMERIC,
            width_cm NUMERIC,
            length_cm NUMERIC
        );
    EXCEPTION
        WHEN duplicate_object THEN
            RAISE NOTICE 'Composite type BL_CL.TYPE_DIM_PRODUCT_REC already exists.';
    END;

    BEGIN
        CREATE TYPE BL_CL.TYPE_DIM_CUSTOMER_REC AS (
            customer_src_id VARCHAR,
            unique_id VARCHAR,
            age_group VARCHAR,
            loyalty_status VARCHAR,
            customer_type VARCHAR,
            preferred_contact VARCHAR,
            gender VARCHAR,
            registration_year INT
        );
    EXCEPTION
        WHEN duplicate_object THEN
            RAISE NOTICE 'Composite type BL_CL.TYPE_DIM_CUSTOMER_REC already exists.';
    END;
END $$;

COMMIT;

-- ============================================================================
-- 3. PROCEDURES FOR DIMENSION LOADING
-- ============================================================================

-------------------------------------------------------------------------------
-- 3.1 DIM_TIME_DAY
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_TIME_DAY()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
    v_cursor REFCURSOR;
    v_sql TEXT;
    v_rec RECORD;
BEGIN
    v_sql := '
        SELECT
            TO_CHAR(FULL_DATE_DT, ''YYYYMMDD'')::INT AS time_surr_id,
            FULL_DATE_DT AS event_dt,
            EXTRACT(YEAR FROM FULL_DATE_DT)::INT AS year,
            EXTRACT(MONTH FROM FULL_DATE_DT)::INT AS month,
            EXTRACT(QUARTER FROM FULL_DATE_DT)::INT AS quarter,
            TRIM(DAY_OF_WEEK)::VARCHAR AS day_of_week,
            WEEK_OF_YEAR AS week_of_year
        FROM BL_3NF.CE_DATES d
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_TIME_DAY target
            WHERE target.TIME_SURR_ID = TO_CHAR(d.FULL_DATE_DT, ''YYYYMMDD'')::INT
        )';

    OPEN v_cursor FOR EXECUTE v_sql;
    LOOP
        FETCH v_cursor INTO v_rec;
        EXIT WHEN NOT FOUND;

        INSERT INTO BL_DM.DIM_TIME_DAY (
            TIME_SURR_ID, EVENT_DT, YEAR, MONTH, QUARTER, DAY_OF_WEEK, WEEK_OF_YEAR
        ) VALUES (
            v_rec.time_surr_id, v_rec.event_dt, v_rec.year, v_rec.month, v_rec.quarter, v_rec.day_of_week, v_rec.week_of_year
        );
        v_rows := v_rows + 1;
    END LOOP;
    CLOSE v_cursor;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_TIME_DAY', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_TIME_DAY', 0, 'ERROR: ' || SQLERRM);
    COMMIT;
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.2 DIM_PRODUCTS
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_PRODUCTS()
LANGUAGE plpgsql AS $$
DECLARE
    rec BL_CL.TYPE_DIM_PRODUCT_REC;
    v_rows INT := 0;
    v_query TEXT;
    v_cur REFCURSOR;
BEGIN
    v_query := '
        SELECT
            p.PRODUCT_SRC_ID,
            COALESCE(c.CATEGORY_NAME, ''n.a.'') AS category,
            COALESCE(sc.SUBCATEGORY_NAME, ''n.a.'') AS subcategory,
            p.PRODUCT_NAME_LENGTH,
            p.PRODUCT_DESCRIPTION_LENGTH,
            p.PRODUCT_WEIGHT_G,
            p.PRODUCT_HEIGHT_CM,
            p.PRODUCT_WIDTH_CM,
            p.PRODUCT_LENGTH_CM
        FROM BL_3NF.CE_PRODUCTS p
        LEFT JOIN BL_3NF.CE_SUBCATEGORIES sc ON p.SUBCATEGORY_ID = sc.SUBCATEGORY_ID
        LEFT JOIN BL_3NF.CE_CATEGORIES c ON sc.CATEGORY_ID = c.CATEGORY_ID
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_PRODUCTS target
            WHERE target.PRODUCT_SRC_ID = p.PRODUCT_SRC_ID
        )';

    OPEN v_cur FOR EXECUTE v_query;
    LOOP
        FETCH v_cur INTO rec;
        EXIT WHEN NOT FOUND;

        INSERT INTO BL_DM.DIM_PRODUCTS (
            PRODUCT_SURR_ID,
            PRODUCT_SRC_ID,
            NAME_LENGTH,
            DESCRIPTION_LENGTH,
            WEIGHT_G,
            HEIGHT_CM,
            WIDTH_CM,
            LENGTH_CM,
            CATEGORY_NAME,
            SUBCATEGORY,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        ) VALUES (
            NEXTVAL('BL_DM.SEQ_DIM_PRODUCTS'),
            rec.product_src_id,
            rec.name_length,
            rec.description_length,
            rec.weight_g,
            rec.height_cm,
            rec.width_cm,
            rec.length_cm,
            rec.category,
            rec.subcategory,
            'BL_3NF',
            'CE_PRODUCTS'
        );
        v_rows := v_rows + 1;
    END LOOP;
    CLOSE v_cur;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PRODUCTS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PRODUCTS', 0, 'ERROR: ' || SQLERRM);
    COMMIT;
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.3 DIM_PAYMENTS
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_PAYMENTS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN
        SELECT
            PAYMENT_SRC_ID    AS payment_src_id,
            PAYMENT_TYPE_NAME AS payment_type,
            PAYMENT_TYPE_DESC AS payment_type_desc
        FROM BL_3NF.CE_PAYMENTS
    LOOP
        INSERT INTO BL_DM.DIM_PAYMENTS (
            PAYMENT_SURR_ID,
            PAYMENT_SRC_ID,
            PAYMENT_TYPE,
            PAYMENT_TYPE_DESC,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        )
        SELECT
            NEXTVAL('BL_DM.SEQ_DIM_PAYMENTS'),
            rec.payment_src_id,
            rec.payment_type,
            rec.payment_type_desc,
            'BL_3NF',
            'CE_PAYMENTS'
        WHERE NOT EXISTS (
            SELECT 1
            FROM BL_DM.DIM_PAYMENTS target
            WHERE target.PAYMENT_SRC_ID = rec.payment_src_id
        );

        IF FOUND THEN
            v_rows := v_rows + 1;
        END IF;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PAYMENTS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PAYMENTS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
-------------------------------------------------------------------------------
-- 3.4 DIM_GEOGRAPHIES
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_GEOGRAPHIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
    cur_geo CURSOR FOR
        SELECT
            g.ZIP_CODE,
            COALESCE(ci.CITY_NAME, 'n.a.') AS city,
            COALESCE(st.STATE_NAME, 'n.a.') AS state,
            COALESCE(reg.REGION_NAME, 'n.a.') AS region,
            COALESCE(cnt.COUNTRY_NAME, 'n.a.') AS country,
            g.LATITUDE,
            g.LONGITUDE
        FROM BL_3NF.CE_GEOGRAPHIES g
        LEFT JOIN BL_3NF.CE_CITIES ci ON g.CITY_ID = ci.CITY_ID
        LEFT JOIN BL_3NF.CE_STATES st ON ci.STATE_ID = st.STATE_ID
        LEFT JOIN BL_3NF.CE_REGIONS reg ON st.REGION_ID = reg.REGION_ID
        LEFT JOIN BL_3NF.CE_COUNTRIES cnt ON reg.COUNTRY_ID = cnt.COUNTRY_ID
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_GEOGRAPHIES target
            WHERE target.ZIP_CODE = g.ZIP_CODE
        );
BEGIN
    FOR rec IN cur_geo LOOP
        INSERT INTO BL_DM.DIM_GEOGRAPHIES (
            GEOGRAPHY_SURR_ID, ZIP_CODE, CITY, STATE, REGION, COUNTRY, LATITUDE, LONGITUDE, SOURCE_SYSTEM, SOURCE_ENTITY
        ) VALUES (
            NEXTVAL('BL_DM.SEQ_DIM_GEOGRAPHIES'), rec.zip_code, rec.city, rec.state, rec.region, rec.country, rec.latitude, rec.longitude, 'BL_3NF', 'CE_GEOGRAPHIES'
        );
        v_rows := v_rows + 1;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_GEOGRAPHIES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_GEOGRAPHIES', 0, 'ERROR: ' || SQLERRM);
    COMMIT;
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.5 DIM_SELLERS
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_SELLERS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN
        SELECT
            s.seller_src_id,
            COALESCE(s.seller_rating, 0)                        AS rating,
            COALESCE(s.seller_category, 'N.A.')                AS seller_category,
            COALESCE(s.seller_tier, 'N.A.')                    AS seller_tier,
            COALESCE(s.seller_registration_dt, DATE '1990-01-01') AS seller_registration_date,
            COALESCE(ci.city_name, 'N.A.')                     AS seller_city,
            COALESCE(st.state_name, 'N.A.')                    AS seller_state,
            COALESCE(r.region_name, 'N.A.')                    AS seller_region
        FROM BL_3NF.CE_SELLERS s
        LEFT JOIN BL_3NF.CE_CITIES ci  ON s.city_id = ci.city_id
        LEFT JOIN BL_3NF.CE_STATES st  ON ci.state_id = st.state_id
        LEFT JOIN BL_3NF.CE_REGIONS r  ON st.region_id = r.region_id
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_SELLERS target
            WHERE target.SELLER_SRC_ID = s.seller_src_id
        )
    LOOP
        INSERT INTO BL_DM.DIM_SELLERS (
            SELLER_SRC_ID,
            RATING,
            SELLER_CATEGORY,
            SELLER_CITY,
            SELLER_STATE,
            SELLER_TIER,
            SELLER_REGISTRATION_DATE,
            SELLER_REGION,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        ) VALUES (
            rec.seller_src_id,
            rec.rating,
            rec.seller_category,
            rec.seller_city,
            rec.seller_state,
            rec.seller_tier,
            rec.seller_registration_date,
            rec.seller_region,
            'BL_3NF',
            'CE_SELLERS'
        );

        v_rows := v_rows + 1;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_SELLERS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_SELLERS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.6 DIM_CUSTOMERS_SCD
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_CUSTOMERS_SCD()
LANGUAGE plpgsql AS $$
DECLARE
    v_updated_rows INT := 0;
    v_inserted_rows INT := 0;
BEGIN
    -- 1. ZAMKNIĘCIE starej wersji wymiaru, jeśli zmienił się status w 3NF
    UPDATE BL_DM.DIM_CUSTOMERS_SCD target
    SET
        END_DT = CURRENT_DATE - INTERVAL '1 day',
        IS_ACTIVE = 'N'
    FROM BL_3NF.CE_CUSTOMERS_SCD src
    WHERE target.CUSTOMER_SRC_ID = src.CUSTOMER_SRC_ID
      AND target.IS_ACTIVE = 'Y'
      AND src.IS_ACTIVE = 'Y' -- bierzemy tylko AKTUALNY rekord z 3NF
      AND (
          target.LOYALTY_STATUS <> COALESCE(src.LOYALTY_STATUS, 'N.A.') OR
          target.AGE_GROUP      <> COALESCE(src.AGE_GROUP, 'N.A.')
      );

    GET DIAGNOSTICS v_updated_rows = ROW_COUNT;

    -- 2. WSTAWIANIE nowej wersji wymiaru (dla nowych klientów LUB zmienionych statusów)
    INSERT INTO BL_DM.DIM_CUSTOMERS_SCD (
        CUSTOMER_SURR_ID,
        CUSTOMER_SRC_ID,
        AGE_GROUP,
        LOYALTY_STATUS,
        GENDER,
        REGISTRATION_YEAR,
        START_DT,
        END_DT,
        IS_ACTIVE,
        SOURCE_SYSTEM,
        SOURCE_ENTITY
    )
    SELECT
        NEXTVAL('BL_DM.SEQ_DIM_CUSTOMERS'),
        src.CUSTOMER_SRC_ID,
        COALESCE(src.AGE_GROUP, 'N.A.'),
        COALESCE(src.LOYALTY_STATUS, 'N.A.'),
        CASE
            WHEN UPPER(src.GENDER) LIKE 'M%' THEN 'M'
            WHEN UPPER(src.GENDER) LIKE 'F%' THEN 'F'
            WHEN UPPER(src.GENDER) LIKE 'O%' THEN 'O'
            ELSE 'U'
        END,
        COALESCE(src.REGISTRATION_YEAR, 1900),
        CURRENT_DATE,
        DATE '9999-12-31',
        'Y',
        'BL_3NF',
        'CE_CUSTOMERS_SCD'
    FROM BL_3NF.CE_CUSTOMERS_SCD src
    WHERE src.IS_ACTIVE = 'Y' -- bierzemy tylko aktywną wersję z 3NF
      AND NOT EXISTS (
          SELECT 1
          FROM BL_DM.DIM_CUSTOMERS_SCD target
          WHERE target.CUSTOMER_SRC_ID = src.CUSTOMER_SRC_ID
            AND target.IS_ACTIVE = 'Y'
      );

    GET DIAGNOSTICS v_inserted_rows = ROW_COUNT;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_CUSTOMERS_SCD', v_updated_rows + v_inserted_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_CUSTOMERS_SCD', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
