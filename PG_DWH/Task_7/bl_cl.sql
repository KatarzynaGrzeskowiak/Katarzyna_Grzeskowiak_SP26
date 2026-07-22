-- ============================================================================
-- 0. USER / ROLE CREATION (RUN AS SUPERUSER / POSTGRES)
-- ============================================================================
DO $$
BEGIN
    -- Check if the BL_cl role already exists; if not, create it
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'bl_cl') THEN
        CREATE ROLE bl_cl WITH LOGIN PASSWORD 'cl_layer_password_2026';
    END IF;
END
$$;

-- ============================================================================
-- 1. SCHEMA PREPARATION AND PRIVILEGES
-- ============================================================================
CREATE SCHEMA IF NOT EXISTS BL_CL;

-- Grant permissions to the newly created role
GRANT USAGE ON SCHEMA BL_CL TO bl_cl;
GRANT USAGE ON SCHEMA BL_3NF TO bl_cl;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA BL_3NF TO bl_cl;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA BL_3NF TO bl_cl;

-- Create logging table for tracking procedure execution status
CREATE TABLE IF NOT EXISTS BL_CL.LOG_TABLE (
    log_id SERIAL PRIMARY KEY,
    procedure_name VARCHAR(100),
    rows_affected INT,
    log_message VARCHAR(255),
    log_datetime TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

GRANT SELECT, INSERT ON BL_CL.LOG_TABLE TO bl_cl;

-- ============================================================================
-- 2. LOGGING HELPER PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE BL_CL.PR_INSERT_LOG(
    p_proc_name VARCHAR,
    p_rows_affected INT,
    p_message VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO BL_CL.LOG_TABLE (procedure_name, rows_affected, log_message)
    VALUES (p_proc_name, p_rows_affected, p_message);
END;
$$;

-- ============================================================================
-- 3. FUNCTION AND PROCEDURE DEFINITIONS FOR EACH 3NF TABLE
-- ============================================================================

-------------------------------------------------------------------------------
-- 3.1 CE_COUNTRIES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_COUNTRIES()
RETURNS TABLE (
    country_src_id VARCHAR,
    country_name VARCHAR,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        src.clean_country::varchar AS country_src_id,
        src.clean_country::varchar AS country_name,
        -- Connecting if country exists in both
        STRING_AGG(DISTINCT src.src_system, ' + ')::varchar AS source_system,
        STRING_AGG(DISTINCT src.src_entity, ' + ')::varchar AS source_entity
    FROM (
        SELECT
            COALESCE(country, 'n.a.') AS clean_country,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit' AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        SELECT
            COALESCE(country, 'n.a.') AS clean_country,
            dwh_source_system AS src_system,
            'sa_boleto_voucher.src_boleto_voucher' AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_COUNTRIES tgt
        WHERE LOWER(tgt.COUNTRY_SRC_ID) = LOWER(src.clean_country)
    )
    GROUP BY src.clean_country;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_COUNTRIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_COUNTRIES() LOOP
        INSERT INTO BL_3NF.CE_COUNTRIES (COUNTRY_ID, COUNTRY_SRC_ID, COUNTRY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_COUNTRY_ID'), rec.country_src_id, rec.country_name, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_COUNTRIES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_COUNTRIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.2 CE_REGIONS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_REGIONS()
RETURNS TABLE (
    region_src_id VARCHAR,
    region_name VARCHAR,
    country_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.region, 'n.a.')::varchar AS region_src_id,
        COALESCE(src.region, 'n.a.')::varchar AS region_name,
        COALESCE(c.COUNTRY_ID, -1)::integer AS country_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            region,
            country,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            region,
            country,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_COUNTRIES c ON LOWER(c.COUNTRY_SRC_ID) = LOWER(COALESCE(src.country, 'n.a.'))
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_REGIONS tgt
        WHERE LOWER(tgt.REGION_SRC_ID) = LOWER(COALESCE(src.region, 'n.a.'))
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_REGIONS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_REGIONS() LOOP
        INSERT INTO BL_3NF.CE_REGIONS (REGION_ID, REGION_SRC_ID, REGION_NAME, COUNTRY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_REGION_ID'), rec.region_src_id, rec.region_name, rec.country_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_REGIONS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_REGIONS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.3 CE_STATES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_STATES()
RETURNS TABLE (
    state_src_id VARCHAR,
    state_name VARCHAR,
    region_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.state, 'n.a.')::varchar AS state_src_id,
        COALESCE(src.state, 'n.a.')::varchar AS state_name,
        COALESCE(r.REGION_ID, -1)::integer AS region_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            state,
            region,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            state,
            region,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_REGIONS r ON LOWER(r.REGION_SRC_ID) = LOWER(COALESCE(src.region, 'n.a.'))
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_STATES tgt
        WHERE LOWER(tgt.STATE_SRC_ID) = LOWER(COALESCE(src.state, 'n.a.'))
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_STATES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_STATES() LOOP
        INSERT INTO BL_3NF.CE_STATES (STATE_ID, STATE_SRC_ID, STATE_NAME, REGION_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_STATE_ID'), rec.state_src_id, rec.state_name, rec.region_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_STATES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_STATES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.4 CE_CITIES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_CITIES()
RETURNS TABLE (
    city_src_id VARCHAR,
    city_name VARCHAR,
    state_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.city, 'n.a.')::varchar AS city_src_id,
        COALESCE(src.city, 'n.a.')::varchar AS city_name,
        COALESCE(st.STATE_ID, -1)::integer AS state_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            city,
            state,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            city,
            state,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_STATES st ON LOWER(st.STATE_SRC_ID) = LOWER(COALESCE(src.state, 'n.a.'))
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_CITIES tgt
        WHERE LOWER(tgt.CITY_SRC_ID) = LOWER(COALESCE(src.city, 'n.a.'))
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CITIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_CITIES() LOOP
        INSERT INTO BL_3NF.CE_CITIES (CITY_ID, CITY_SRC_ID, CITY_NAME, STATE_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_CITY_ID'), rec.city_src_id, rec.city_name, rec.state_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CITIES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CITIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.5 CE_GEOGRAPHIES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_GEOGRAPHIES()
RETURNS TABLE (
    geography_src_id VARCHAR,
    zip_code VARCHAR,
    city_id INT,
    latitude NUMERIC,
    longitude NUMERIC,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.zip_code, 'n.a.')::varchar AS geography_src_id,
        COALESCE(src.zip_code, 'n.a.')::varchar AS zip_code,
        COALESCE(c.CITY_ID, -1)::integer AS city_id,
        0.0::numeric AS latitude,
        0.0::numeric AS longitude,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            zip_code,
            city,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            zip_code,
            city,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_CITIES c ON LOWER(c.CITY_SRC_ID) = LOWER(COALESCE(src.city, 'n.a.'))
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_GEOGRAPHIES tgt
        WHERE LOWER(tgt.GEOGRAPHY_SRC_ID) = LOWER(COALESCE(src.zip_code, 'n.a.'))
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_GEOGRAPHIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_GEOGRAPHIES() LOOP
        INSERT INTO BL_3NF.CE_GEOGRAPHIES (GEOGRAPHY_ID, GEOGRAPHY_SRC_ID, ZIP_CODE, CITY_ID, LATITUDE, LONGITUDE, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_GEOGRAPHY_ID'), rec.geography_src_id, rec.zip_code, rec.city_id, rec.latitude, rec.longitude, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_GEOGRAPHIES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_GEOGRAPHIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.6 CE_CATEGORIES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_CATEGORIES()
RETURNS TABLE (
    category_src_id VARCHAR,
    category_name VARCHAR,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.category, 'n.a.')::varchar AS category_src_id,
        COALESCE(src.category, 'n.a.')::varchar AS category_name,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
			category,
		 	dwh_source_system AS src_system,
 			'sa_credit_debit.src_credit_debit'::varchar AS src_entity
		FROM sa_credit_debit.src_credit_debit
        UNION
        SELECT category, dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'::varchar FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_CATEGORIES tgt
        WHERE LOWER(tgt.CATEGORY_SRC_ID) = LOWER(COALESCE(src.category, 'n.a.'))
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CATEGORIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_CATEGORIES() LOOP
        INSERT INTO BL_3NF.CE_CATEGORIES (CATEGORY_ID, CATEGORY_SRC_ID, CATEGORY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_CATEGORY_ID'), rec.category_src_id, rec.category_name, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CATEGORIES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CATEGORIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.7 CE_SUBCATEGORIES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SUBCATEGORIES()
RETURNS TABLE (
    subcategory_src_id VARCHAR,
    subcategory_name VARCHAR,
    category_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.subcategory, 'n.a.')::varchar AS subcategory_src_id,
        COALESCE(src.subcategory, 'n.a.')::varchar AS subcategory_name,
        COALESCE(c.CATEGORY_ID, -1)::integer AS category_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT subcategory, category, dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit'::varchar AS src_entity FROM sa_credit_debit.src_credit_debit
        UNION
        SELECT subcategory, category, dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'::varchar FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_CATEGORIES c ON LOWER(c.CATEGORY_SRC_ID) = LOWER(COALESCE(src.category, 'n.a.'))
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_SUBCATEGORIES tgt
        WHERE LOWER(tgt.SUBCATEGORY_SRC_ID) = LOWER(COALESCE(src.subcategory, 'n.a.'))
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SUBCATEGORIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_SUBCATEGORIES() LOOP
        INSERT INTO BL_3NF.CE_SUBCATEGORIES (SUBCATEGORY_ID, SUBCATEGORY_SRC_ID, SUBCATEGORY_NAME, CATEGORY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_SUBCATEGORY_ID'), rec.subcategory_src_id, rec.subcategory_name, rec.category_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SUBCATEGORIES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SUBCATEGORIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.8 CE_PRODUCTS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_PRODUCTS()
RETURNS TABLE (
    product_src_id VARCHAR,
    subcategory_id INT,
    product_name_length INT,
    product_description_length INT,
    product_weight_g NUMERIC,
    product_height_cm NUMERIC,
    product_width_cm NUMERIC,
    product_length_cm NUMERIC,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (src.product_id)
        src.product_id AS product_src_id,
        COALESCE(sc.SUBCATEGORY_ID, -1)::integer AS subcategory_id,
        COALESCE(src.name_length, 0)::INT AS product_name_length,
        COALESCE(src.description_length, 0)::INT AS product_description_length,
        COALESCE(src.weight_g, 0)::NUMERIC AS product_weight_g,
        COALESCE(src.height_cm, 0)::NUMERIC AS product_height_cm,
        COALESCE(src.width_cm, 0)::NUMERIC AS product_width_cm,
        COALESCE(src.length_cm, 0)::NUMERIC AS product_length_cm,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT product_id, subcategory, name_length, description_length, weight_g, height_cm, width_cm, length_cm, dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity FROM sa_credit_debit.src_credit_debit
        UNION ALL
        SELECT product_id, subcategory, name_length, description_length, weight_g, height_cm, width_cm, length_cm, dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher' FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_SUBCATEGORIES sc ON LOWER(sc.SUBCATEGORY_SRC_ID) = LOWER(COALESCE(src.subcategory, 'n.a.'))
    WHERE src.product_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_PRODUCTS tgt
        WHERE LOWER(tgt.PRODUCT_SRC_ID) = LOWER(src.product_id)
    )
    ORDER BY src.product_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_PRODUCTS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_PRODUCTS() LOOP
        INSERT INTO BL_3NF.CE_PRODUCTS (
            PRODUCT_ID, PRODUCT_SRC_ID, SUBCATEGORY_ID, PRODUCT_NAME_LENGTH, PRODUCT_DESCRIPTION_LENGTH,
            PRODUCT_WEIGHT_G, PRODUCT_HEIGHT_CM, PRODUCT_WIDTH_CM, PRODUCT_LENGTH_CM, SOURCE_SYSTEM, SOURCE_ENTITY
        )
        VALUES (
            NEXTVAL('BL_3NF.SEQ_PRODUCT_ID'), rec.product_src_id, rec.subcategory_id, rec.product_name_length, rec.product_description_length,
            rec.product_weight_g, rec.product_height_cm, rec.product_width_cm, rec.product_length_cm, rec.source_system, rec.source_entity
        );
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_PRODUCTS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_PRODUCTS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.9 CE_YEARS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_YEARS()
RETURNS TABLE (
    year_src_id VARCHAR,
    year_num INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    -- First, group into unique years, then generate the output.
    SELECT
        src.year_val::VARCHAR AS year_src_id,
        src.year_val::INT AS year_num,
        'sa_credit_debit+sa_boleto_voucher'::VARCHAR AS source_system,
        'src_credit_debit+src_boleto_voucher'::VARCHAR AS source_entity
    FROM (
        SELECT DISTINCT EXTRACT(YEAR FROM date)::INT AS year_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL

        UNION

        SELECT DISTINCT EXTRACT(YEAR FROM date)::INT AS year_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL
    ) src
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_YEARS tgt
        WHERE tgt.YEAR_SRC_ID = src.year_val::VARCHAR
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_YEARS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_YEARS() LOOP
        INSERT INTO BL_3NF.CE_YEARS (YEAR_ID, YEAR_SRC_ID, YEAR_NUM, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_YEAR_ID'), rec.year_src_id, rec.year_num, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_YEARS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_YEARS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.10 CE_QUARTERS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_QUARTERS()
RETURNS TABLE (
    quarter_src_id VARCHAR,
    quarter_num INT,
    year_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        src.q_src_id::varchar AS quarter_src_id,
        src.q_num::integer AS quarter_num,
        COALESCE(y.YEAR_ID, -1)::integer AS year_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM (
        SELECT DISTINCT
            (year_val::varchar || '-Q' || quarter_val::varchar)::varchar AS q_src_id,
            quarter_val::integer AS q_num,
            year_val::varchar AS year_src_id
        FROM (
            SELECT DISTINCT
                EXTRACT(YEAR FROM date)::INT AS year_val,
                EXTRACT(QUARTER FROM date)::INT AS quarter_val
            FROM sa_credit_debit.src_credit_debit
            WHERE date IS NOT NULL

            UNION

            SELECT DISTINCT
                EXTRACT(YEAR FROM date)::INT AS year_val,
                EXTRACT(QUARTER FROM date)::INT AS quarter_val
            FROM sa_boleto_voucher.src_boleto_voucher
            WHERE date IS NOT NULL
        ) inner_distinct
    ) src
    LEFT JOIN BL_3NF.CE_YEARS y ON y.YEAR_SRC_ID = src.year_src_id
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_QUARTERS tgt
        WHERE tgt.QUARTER_SRC_ID = src.q_src_id
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_QUARTERS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_QUARTERS() LOOP
        INSERT INTO BL_3NF.CE_QUARTERS (QUARTER_ID, QUARTER_SRC_ID, QUARTER_NUM, YEAR_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_QUARTER_ID'), rec.quarter_src_id, rec.quarter_num, rec.year_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_QUARTERS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_QUARTERS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.11 CE_MONTHS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_MONTHS()
RETURNS TABLE (
    month_src_id VARCHAR,
    month_num INT,
    quarter_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        src.m_src_id::varchar AS month_src_id,
        src.m_num::integer AS month_num,
        COALESCE(q.QUARTER_ID, -1)::integer AS quarter_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM (
        SELECT DISTINCT
            (year_val::varchar || '-' || LPAD(month_val::varchar, 2, '0'))::varchar AS m_src_id,
            month_val::integer AS m_num,
            (year_val::varchar || '-Q' || quarter_val::varchar)::varchar AS q_src_id
        FROM (
            SELECT DISTINCT
                EXTRACT(YEAR FROM date)::INT AS year_val,
                EXTRACT(MONTH FROM date)::INT AS month_val,
                EXTRACT(QUARTER FROM date)::INT AS quarter_val
            FROM sa_credit_debit.src_credit_debit
            WHERE date IS NOT NULL

            UNION

            SELECT DISTINCT
                EXTRACT(YEAR FROM date)::INT AS year_val,
                EXTRACT(MONTH FROM date)::INT AS month_val,
                EXTRACT(QUARTER FROM date)::INT AS quarter_val
            FROM sa_boleto_voucher.src_boleto_voucher
            WHERE date IS NOT NULL
        ) inner_distinct
    ) src
    LEFT JOIN BL_3NF.CE_QUARTERS q ON q.QUARTER_SRC_ID = src.q_src_id
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_MONTHS tgt
        WHERE tgt.MONTH_SRC_ID = src.m_src_id
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_MONTHS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_MONTHS() LOOP
        INSERT INTO BL_3NF.CE_MONTHS (MONTH_ID, MONTH_SRC_ID, MONTH_NUM, QUARTER_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_MONTH_ID'), rec.month_src_id, rec.month_num, rec.quarter_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_MONTHS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_MONTHS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.12 CE_DATES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_DATES()
RETURNS TABLE (
    date_src_id VARCHAR,
    full_date_dt DATE,
    day_of_week VARCHAR,
    week_of_year INT,
    month_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        src.d_src_id::varchar AS date_src_id,
        src.full_date::date AS full_date_dt,
        src.day_name::varchar AS day_of_week,
        src.week_num::integer AS week_of_year,
        COALESCE(m.MONTH_ID, -1)::integer AS month_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM (
        SELECT DISTINCT
            CAST(date AS varchar)::varchar AS d_src_id,
            date AS full_date,
            TO_CHAR(date, 'Day')::varchar AS day_name,
            CAST(EXTRACT(WEEK FROM date) AS integer) AS week_num,
            (CAST(EXTRACT(YEAR FROM date) AS varchar) || '-' || LPAD(CAST(EXTRACT(MONTH FROM date) AS varchar), 2, '0'))::varchar AS month_src_id
        FROM (
            SELECT date FROM sa_credit_debit.src_credit_debit WHERE date IS NOT NULL
            UNION
            SELECT date FROM sa_boleto_voucher.src_boleto_voucher WHERE date IS NOT NULL
        ) inner_union
    ) src
    LEFT JOIN BL_3NF.CE_MONTHS m ON m.MONTH_SRC_ID = src.month_src_id
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_DATES tgt
        WHERE tgt.DATE_SRC_ID = src.d_src_id
    );
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_DATES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_DATES() LOOP
        INSERT INTO BL_3NF.CE_DATES (DATE_ID, DATE_SRC_ID, FULL_DATE_DT, DAY_OF_WEEK, WEEK_OF_YEAR, MONTH_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_DATE_ID'), rec.date_src_id, rec.full_date_dt, rec.day_of_week, rec.week_of_year, rec.month_id, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_DATES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_DATES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.13 CE_SELLERS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SELLERS()
RETURNS TABLE (
    seller_src_id VARCHAR,
    city_id INT,
    seller_rating NUMERIC,
    seller_category VARCHAR,
    seller_tier VARCHAR,
    seller_registration_dt DATE,
    seller_rating_count INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (src.seller_id)
        src.seller_id::varchar AS seller_src_id,
        COALESCE(ci.CITY_ID, -1)::integer AS city_id,
        CASE
            WHEN src.rating ~ '^-?[0-9]+([.,][0-9]+)?$' THEN REPLACE(src.rating, ',', '.')::NUMERIC(5,2)
            ELSE 0
        END AS seller_rating,
        COALESCE(src.seller_category, 'n.a.')::varchar AS seller_category,
        COALESCE(src.seller_tier, 'n.a.')::varchar AS seller_tier,
        COALESCE(src.seller_registration_date, DATE '1900-01-01')::date AS seller_registration_dt,
        COALESCE(src.seller_rating_count, 0)::integer AS seller_rating_count,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            seller_id, rating, seller_category, city AS city_name,
            CAST(NULL AS varchar) AS seller_tier,
            seller_registration_date, seller_rating_count,
            dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        SELECT
            seller_id, rating, seller_category, seller_city AS city_name,
            seller_tier, CAST(NULL AS date) AS seller_registration_date, CAST(NULL AS integer) AS seller_rating_count,
            dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN (
        SELECT DISTINCT ON (CITY_SRC_ID) CITY_SRC_ID, CITY_ID
        FROM BL_3NF.CE_CITIES
        ORDER BY CITY_SRC_ID, CITY_ID
    ) ci ON LOWER(ci.CITY_SRC_ID) = LOWER(COALESCE(src.city_name, 'n.a.'))
    WHERE src.seller_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_SELLERS tgt
        WHERE LOWER(tgt.SELLER_SRC_ID) = LOWER(src.seller_id)
    )
    ORDER BY src.seller_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SELLERS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_SELLERS() LOOP
        INSERT INTO BL_3NF.CE_SELLERS (
            SELLER_ID, SELLER_SRC_ID, CITY_ID, SELLER_RATING, SELLER_CATEGORY, SELLER_TIER,
            SELLER_REGISTRATION_DT, SELLER_RATING_COUNT, SOURCE_SYSTEM, SOURCE_ENTITY
        )
        VALUES (
            NEXTVAL('BL_3NF.SEQ_SELLER_ID'), rec.seller_src_id, rec.city_id, rec.seller_rating, rec.seller_category, rec.seller_tier,
            rec.seller_registration_dt, rec.seller_rating_count, rec.source_system, rec.source_entity
        );
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SELLERS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SELLERS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.14 CE_PAYMENTS
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_PAYMENTS()
RETURNS TABLE (
    payment_src_id VARCHAR,
    payment_type_name VARCHAR,
    payment_type_desc VARCHAR,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (src.payment_type)
        src.payment_type::varchar AS payment_src_id,
        src.payment_type::varchar AS payment_type_name,
        (INITCAP(REPLACE(src.payment_type, '_', ' ')) || ' Payment')::varchar AS payment_type_desc,
        src.src_system::varchar AS src_system,
        src.src_entity::varchar AS src_entity
    FROM (
        SELECT
            COALESCE(payment_type, 'n.a.') AS payment_type,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        SELECT
            COALESCE(payment_type, 'n.a.'),
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    WHERE NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_PAYMENTS tgt
        WHERE LOWER(tgt.PAYMENT_SRC_ID) = LOWER(src.payment_type)
    )
    ORDER BY src.payment_type;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_PAYMENTS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_PAYMENTS() LOOP
        INSERT INTO BL_3NF.CE_PAYMENTS (PAYMENT_ID, PAYMENT_SRC_ID, PAYMENT_TYPE_NAME, PAYMENT_TYPE_DESC, SOURCE_SYSTEM, SOURCE_ENTITY)
        VALUES (NEXTVAL('BL_3NF.SEQ_PAYMENT_ID'), rec.payment_src_id, rec.payment_type_name, rec.payment_type_desc, rec.source_system, rec.source_entity);
        v_rows := v_rows + 1;
    END LOOP;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_PAYMENTS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_PAYMENTS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.15 CE_CUSTOMERS_SCD (Type 2 SCD Process)
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_CUSTOMERS()
RETURNS TABLE (
    customer_src_id VARCHAR,
    customer_unique_src_id VARCHAR,
    geography_id INT,
    age_group VARCHAR,
    loyalty_status VARCHAR,
    gender VARCHAR,
    customer_type VARCHAR,
    preferred_contact VARCHAR,
    registration_year INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (src.customer_id)
        src.customer_id AS customer_src_id,
        COALESCE(src.unique_id, 'n.a.')::varchar AS customer_unique_src_id,
        COALESCE(g.GEOGRAPHY_ID, -1)::integer AS geography_id,
        COALESCE(src.age_group, 'n.a.')::varchar AS age_group,
        COALESCE(src.loyalty_status, 'n.a.')::varchar AS loyalty_status,
        COALESCE(src.gender, 'n.a.')::varchar AS gender,
        COALESCE(src.customer_type, 'n.a.')::varchar AS customer_type,
        COALESCE(src.preferred_contact, 'n.a.')::varchar AS preferred_contact,
        COALESCE(src.registration_year, -1)::INT AS registration_year,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT customer_id, unique_id, zip_code, age_group, loyalty_status,
               CAST(NULL AS TEXT) AS gender, customer_type, preferred_contact, CAST(NULL AS INTEGER) AS registration_year,
               dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
        FROM sa_credit_debit.src_credit_debit
        UNION ALL
        SELECT customer_id, unique_id, zip_code, age_group, loyalty_status,
               gender, CAST(NULL AS TEXT) AS customer_type, CAST(NULL AS TEXT) AS preferred_contact, registration_year,
               dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN (
        SELECT DISTINCT ON (GEOGRAPHY_SRC_ID) GEOGRAPHY_SRC_ID, GEOGRAPHY_ID FROM BL_3NF.CE_GEOGRAPHIES ORDER BY GEOGRAPHY_SRC_ID, GEOGRAPHY_ID
    ) g ON LOWER(g.GEOGRAPHY_SRC_ID) = LOWER(COALESCE(src.zip_code, 'n.a.'))
    WHERE src.customer_id IS NOT NULL
    ORDER BY src.customer_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CUSTOMERS_SCD()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
    v_is_active_exists BOOLEAN;
BEGIN
    -- Loop through deduplicated staging customer records
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_CUSTOMERS() LOOP

        -- Check if active record with different loyalty_status exists
        SELECT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CUSTOMERS_SCD
            WHERE CUSTOMER_SRC_ID = rec.customer_src_id
              AND IS_ACTIVE = 'Y'
              AND LOYALTY_STATUS <> rec.loyalty_status
        ) INTO v_is_active_exists;

        -- If change in loyalty status is detected, expire the old active row
        IF v_is_active_exists THEN
            UPDATE BL_3NF.CE_CUSTOMERS_SCD
            SET END_DT = CURRENT_DATE - 1,
                IS_ACTIVE = 'N'
            WHERE CUSTOMER_SRC_ID = rec.customer_src_id
              AND IS_ACTIVE = 'Y';
        END IF;

        -- Insert if the customer is entirely new OR we just expired the previous loyalty version
        IF NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CUSTOMERS_SCD
            WHERE CUSTOMER_SRC_ID = rec.customer_src_id AND IS_ACTIVE = 'Y'
        ) THEN
            INSERT INTO BL_3NF.CE_CUSTOMERS_SCD (
                CUSTOMER_ID, CUSTOMER_SRC_ID, CUSTOMER_UNIQUE_SRC_ID, GEOGRAPHY_ID, AGE_GROUP, LOYALTY_STATUS,
                GENDER, CUSTOMER_TYPE, PREFERRED_CONTACT, REGISTRATION_YEAR,
                START_DT, END_DT, IS_ACTIVE, SOURCE_SYSTEM, SOURCE_ENTITY
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_CUSTOMER_ID'), rec.customer_src_id, rec.customer_unique_src_id, rec.geography_id, rec.age_group, rec.loyalty_status,
                rec.gender, rec.customer_type, rec.preferred_contact, rec.registration_year,
                CURRENT_DATE, DATE '9999-12-31', 'Y', rec.source_system, rec.source_entity
            );
            v_rows := v_rows + 1;
        END IF;

    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CUSTOMERS_SCD', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CUSTOMERS_SCD', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.16 CE_SALES
-------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION bl_cl.fn_get_new_sales()
RETURNS TABLE (
    out_sales_src_id VARCHAR,
    out_customer_id INT,
    out_payment_id INT,
    out_date_id INT,
    out_order_status VARCHAR,
    out_payment_value NUMERIC,
    out_payment_installments INT,
    out_review_score INT,
    out_source_system VARCHAR,
    out_source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (sub.src_id)
        sub.src_id::VARCHAR AS out_sales_src_id,
        COALESCE(cu.CUSTOMER_ID, -1)::INT AS out_customer_id,
        COALESCE(p.PAYMENT_ID, -1)::INT AS out_payment_id,
        COALESCE(d.DATE_ID, -1)::INT AS out_date_id,
        COALESCE(sub.status, 'n.a.')::VARCHAR AS out_order_status,
-- SAFE CAST FOR PAYMENT VALUE (handles "30.maj" and non-numeric garbage)
        COALESCE(
            CASE
                WHEN sub.pay_val ~ '^-?[0-9]+(\.[0-9]+)?$' THEN sub.pay_val::NUMERIC
                ELSE 0
            END, 0
        ) AS out_payment_value,

        -- SAFE CAST FOR INSTALLMENTS
        COALESCE(
            CASE
                WHEN sub.pay_inst ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ROUND(sub.pay_inst::NUMERIC)::INT
                ELSE 0
            END, 0
        ) AS out_payment_installments,

        -- SAFE CAST FOR REVIEW SCORE
        COALESCE(
            CASE
                WHEN sub.rev_score ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ROUND(sub.rev_score::NUMERIC)::INT
                ELSE 0
            END, 0
        ) AS out_review_score,
        sub.sys_src::VARCHAR AS out_source_system,
        sub.ent_src::VARCHAR AS out_source_entity
    FROM (
        SELECT
            order_id AS src_id,
            order_status AS status,
            date AS trans_date,
            customer_id AS cust_id,
            payment_type AS pay_type,
            payment_installments AS pay_inst,
            payment_value AS pay_val,
            review_score AS rev_score,
            dwh_source_system AS sys_src,
            'sa_credit_debit.src_credit_debit' AS ent_src
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        SELECT
            order_id AS src_id,
            order_status AS status,
            date AS trans_date,
            customer_id AS cust_id,
            payment_type AS pay_type,
            payment_installments AS pay_inst,
            payment_value AS pay_val,
            review_score AS rev_score,
            dwh_source_system AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher' AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
    ) sub
    LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD cu
        ON cu.CUSTOMER_SRC_ID = sub.cust_id
        AND cu.IS_ACTIVE = 'Y'
    LEFT JOIN (
        SELECT DISTINCT ON (PAYMENT_SRC_ID) PAYMENT_SRC_ID, PAYMENT_ID
        FROM BL_3NF.CE_PAYMENTS
        ORDER BY PAYMENT_SRC_ID, PAYMENT_ID
    ) p ON LOWER(p.PAYMENT_SRC_ID) = LOWER(COALESCE(sub.pay_type, 'n.a.'))
    LEFT JOIN (
        SELECT DISTINCT ON (DATE_SRC_ID) DATE_SRC_ID, DATE_ID
        FROM BL_3NF.CE_DATES
        ORDER BY DATE_SRC_ID, DATE_ID
    ) d ON d.DATE_SRC_ID = TO_CHAR(sub.trans_date::DATE, 'YYYY-MM-DD')
    WHERE sub.src_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_SALES tgt
        WHERE tgt.SALES_SRC_ID = sub.src_id
    )
    ORDER BY sub.src_id;
END;
$$;


CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_SALES() LOOP
        INSERT INTO BL_3NF.CE_SALES (
            SALES_ID, SALES_SRC_ID, CUSTOMER_ID, PAYMENT_ID, DATE_ID, ORDER_STATUS,
            PAYMENT_VALUE, PAYMENT_INSTALLMENTS, REVIEW_SCORE, SOURCE_SYSTEM, SOURCE_ENTITY
        )
        VALUES (
            NEXTVAL('BL_3NF.SEQ_SALES_ID'),
            rec.out_sales_src_id,
            rec.out_customer_id,
            rec.out_payment_id,
            rec.out_date_id,
            rec.out_order_status,
            rec.out_payment_value,
            rec.out_payment_installments,
            rec.out_review_score,
            rec.out_source_system,
            rec.out_source_entity
        );
        v_rows := v_rows + 1;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;


-------------------------------------------------------------------------------
-- 3.17 CE_SALE_ITEMS (Fact Items)
-------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION bl_cl.fn_get_new_sale_items()
RETURNS TABLE (
    out_sale_item_src_id VARCHAR,
    out_sales_id INT,
    out_product_id INT,
    out_seller_id INT,
    out_price NUMERIC,
    out_freight_value NUMERIC,
    out_product_cost NUMERIC,
    out_shipping_cost NUMERIC,
    out_source_system VARCHAR,
    out_source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (src.src_item_id)
        src.src_item_id::VARCHAR AS out_sale_item_src_id,
        COALESCE(s.SALES_ID, -1)::INT AS out_sales_id,
        COALESCE(p.PRODUCT_ID, -1)::INT AS out_product_id,
        COALESCE(sl.SELLER_ID, -1)::INT AS out_seller_id,
        src.price AS out_price,
        src.freight_value AS out_freight_value,
        src.prod_cost AS out_product_cost,
        src.ship_cost AS out_shipping_cost,
        src.sys_src::VARCHAR AS out_source_system,
        src.ent_src::VARCHAR AS out_source_entity
    FROM (
        -- System 1 (Credit/Debit) - Brak product_cost i shipping_cost
        SELECT
            (order_id || '-' || order_item_id) AS src_item_id,
            order_id AS src_order_id,
            product_id AS src_prod_id,
            seller_id AS src_sell_id,
            CASE WHEN price ~ '^-?[0-9]+(\.[0-9]+)?$' THEN price::NUMERIC ELSE 0 END AS price,
            CASE WHEN freight_value ~ '^-?[0-9]+(\.[0-9]+)?$' THEN freight_value::NUMERIC ELSE 0 END AS freight_value,
            NULL::NUMERIC AS prod_cost,
            NULL::NUMERIC AS ship_cost,
            dwh_source_system AS sys_src,
            'sa_credit_debit.src_credit_debit' AS ent_src
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        -- System 2 (Boleto/Voucher) - Bezpieczna konwersja VARCHAR -> NUMERIC dla kosztów
        SELECT
            (order_id || '-' || order_item_id) AS src_item_id,
            order_id AS src_order_id,
            product_id AS src_prod_id,
            seller_id AS src_sell_id,
            CASE WHEN price ~ '^-?[0-9]+(\.[0-9]+)?$' THEN price::NUMERIC ELSE 0 END AS price,
            CASE WHEN freight_value ~ '^-?[0-9]+(\.[0-9]+)?$' THEN freight_value::NUMERIC ELSE 0 END AS freight_value,
-- Using NULL::NUMERIC instead of 0 for missing cost attributes in System 1 (credit/debit).
-- In Data Warehousing semantics, NULL represents "missing/unknown data" (System 1 does not capture product/shipping costs),
-- whereas 0 represents a explicit financial value (e.g., free shipping or zero cost).
-- Preserving NULL prevents skewing business metrics like AVG() or aggregated profit calculations.
            CASE WHEN product_cost ~ '^-?[0-9]+(\.[0-9]+)?$' THEN product_cost::NUMERIC ELSE NULL END AS prod_cost,
            CASE WHEN shipping_cost ~ '^-?[0-9]+(\.[0-9]+)?$' THEN shipping_cost::NUMERIC ELSE NULL END AS ship_cost,
            dwh_source_system AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher' AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_SALES s ON s.SALES_SRC_ID = src.src_order_id
    LEFT JOIN BL_3NF.CE_PRODUCTS p ON p.PRODUCT_SRC_ID = src.src_prod_id
    LEFT JOIN BL_3NF.CE_SELLERS sl ON sl.SELLER_SRC_ID = src.src_sell_id
    WHERE src.src_item_id IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM BL_3NF.CE_SALE_ITEMS tgt
        WHERE tgt.SALE_ITEM_SRC_ID = src.src_item_id
    )
    ORDER BY src.src_item_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALE_ITEMS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM bl_cl.fn_get_new_sale_items() LOOP
        INSERT INTO BL_3NF.CE_SALE_ITEMS (
            SALE_ITEM_ID,
            SALE_ITEM_SRC_ID,
            SALES_ID,
            PRODUCT_ID,
            SELLER_ID,
            PRICE,
            FREIGHT_VALUE,
            PRODUCT_COST,
            SHIPPING_COST,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        )
        VALUES (
            NEXTVAL('BL_3NF.SEQ_SALE_ITEM_ID'),
            rec.out_sale_item_src_id,
            rec.out_sales_id,
            rec.out_product_id,
            rec.out_seller_id,
            rec.out_price,
            rec.out_freight_value,
            rec.out_product_cost,
            rec.out_shipping_cost,
            rec.out_source_system,
            rec.out_source_entity
        );
        v_rows := v_rows + 1;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALE_ITEMS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALE_ITEMS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-- ============================================================================
-- 4. DEFAULT ROWS INITIALIZATION (-1 / 'n.a.')
-- ============================================================================
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DEFAULT_3NF_ROWS()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows_affected INT := 0;
BEGIN
    -- 1. COUNTRIES
    INSERT INTO BL_3NF.CE_COUNTRIES (COUNTRY_ID, COUNTRY_SRC_ID, COUNTRY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_COUNTRIES WHERE COUNTRY_ID = -1);
    GET DIAGNOSTICS v_rows_affected = ROW_COUNT;

    -- 2. REGIONS
    INSERT INTO BL_3NF.CE_REGIONS (REGION_ID, REGION_SRC_ID, REGION_NAME, COUNTRY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_REGIONS WHERE REGION_ID = -1);

    -- 3. STATES
    INSERT INTO BL_3NF.CE_STATES (STATE_ID, STATE_SRC_ID, STATE_NAME, REGION_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_STATES WHERE STATE_ID = -1);

    -- 4. CITIES
    INSERT INTO BL_3NF.CE_CITIES (CITY_ID, CITY_SRC_ID, CITY_NAME, STATE_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_CITIES WHERE CITY_ID = -1);

    -- 5. GEOGRAPHIES
    INSERT INTO BL_3NF.CE_GEOGRAPHIES (GEOGRAPHY_ID, GEOGRAPHY_SRC_ID, ZIP_CODE, LATITUDE, LONGITUDE, CITY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', 0.0, 0.0, -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_GEOGRAPHIES WHERE GEOGRAPHY_ID = -1);

    -- 6. CATEGORIES
    INSERT INTO BL_3NF.CE_CATEGORIES (CATEGORY_ID, CATEGORY_SRC_ID, CATEGORY_NAME, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_CATEGORIES WHERE CATEGORY_ID = -1);

    -- 7. SUBCATEGORIES
    INSERT INTO BL_3NF.CE_SUBCATEGORIES (SUBCATEGORY_ID, SUBCATEGORY_SRC_ID, SUBCATEGORY_NAME, CATEGORY_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_SUBCATEGORIES WHERE SUBCATEGORY_ID = -1);

    -- 8. PRODUCTS
    INSERT INTO BL_3NF.CE_PRODUCTS (
        PRODUCT_ID, PRODUCT_SRC_ID, SUBCATEGORY_ID,
        PRODUCT_NAME_LENGTH, PRODUCT_DESCRIPTION_LENGTH,
        PRODUCT_WEIGHT_G, PRODUCT_HEIGHT_CM, PRODUCT_WIDTH_CM, PRODUCT_LENGTH_CM,
        SOURCE_SYSTEM, SOURCE_ENTITY
    )
    SELECT -1, 'n.a.', -1, 0, 0, 0, 0, 0, 0, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_PRODUCTS WHERE PRODUCT_ID = -1);

    -- 9. YEARS
    INSERT INTO BL_3NF.CE_YEARS (YEAR_ID, YEAR_SRC_ID, YEAR_NUM, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_YEARS WHERE YEAR_ID = -1);

    -- 10. QUARTERS
    INSERT INTO BL_3NF.CE_QUARTERS (QUARTER_ID, QUARTER_SRC_ID, QUARTER_NUM, YEAR_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', -1, -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_QUARTERS WHERE QUARTER_ID = -1);

    -- 11. MONTHS
    INSERT INTO BL_3NF.CE_MONTHS (MONTH_ID, MONTH_SRC_ID, MONTH_NUM, QUARTER_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', -1, -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_MONTHS WHERE MONTH_ID = -1);

    -- 12. DATES
    INSERT INTO BL_3NF.CE_DATES (DATE_ID, DATE_SRC_ID, FULL_DATE_DT, DAY_OF_WEEK, WEEK_OF_YEAR, MONTH_ID, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', DATE '1900-01-01', 'n.a.', -1, -1, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_DATES WHERE DATE_ID = -1);

    -- 13. SELLERS
    INSERT INTO BL_3NF.CE_SELLERS (
        SELLER_ID, SELLER_SRC_ID, CITY_ID, SELLER_RATING, SELLER_CATEGORY,
        SELLER_TIER, SELLER_REGISTRATION_DT, SELLER_RATING_COUNT, SOURCE_SYSTEM, SOURCE_ENTITY
    )
    SELECT -1, 'n.a.', -1, 0.00, 'n.a.', 'n.a.', DATE '1900-01-01', 0, 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_SELLERS WHERE SELLER_ID = -1);

    -- 14. PAYMENTS
    INSERT INTO BL_3NF.CE_PAYMENTS (PAYMENT_ID, PAYMENT_SRC_ID, PAYMENT_TYPE_NAME, PAYMENT_TYPE_DESC, SOURCE_SYSTEM, SOURCE_ENTITY)
    SELECT -1, 'n.a.', 'n.a.', 'n.a.', 'MANUAL', 'MANUAL'
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_PAYMENTS WHERE PAYMENT_ID = -1);

    -- 15. CUSTOMERS_SCD
    INSERT INTO BL_3NF.CE_CUSTOMERS_SCD (
        CUSTOMER_ID,
        CUSTOMER_SRC_ID,
        CUSTOMER_UNIQUE_SRC_ID,
        GEOGRAPHY_ID,
        AGE_GROUP,
        LOYALTY_STATUS,
        GENDER,
        CUSTOMER_TYPE,
        PREFERRED_CONTACT,
        REGISTRATION_YEAR,
        START_DT,
        END_DT,
        IS_ACTIVE,
        SOURCE_SYSTEM,
        SOURCE_ENTITY
    )
    SELECT
        -1,            -- CUSTOMER_ID
        'n.a.',        -- CUSTOMER_SRC_ID
        'n.a.',        -- CUSTOMER_UNIQUE_SRC_ID
        -1,            -- GEOGRAPHY_ID
        'n.a.',        -- AGE_GROUP
        'n.a.',        -- LOYALTY_STATUS
        'n.a.',        -- GENDER
        'n.a.',        -- CUSTOMER_TYPE
        'n.a.',        -- PREFERRED_CONTACT
        -1,            -- REGISTRATION_YEAR
        DATE '1900-01-01', -- START_DT
        DATE '9999-12-31', -- END_DT
        'Y',           -- IS_ACTIVE
        'MANUAL',      -- SOURCE_SYSTEM
        'MANUAL'       -- SOURCE_ENTITY
    WHERE NOT EXISTS (SELECT 1 FROM BL_3NF.CE_CUSTOMERS_SCD WHERE CUSTOMER_ID = -1);

    -- Logowanie sukcesu
    INSERT INTO BL_CL.LOG_TABLE (PROCEDURE_NAME, ROWS_AFFECTED, LOG_MESSAGE)
    VALUES ('PR_LOAD_DEFAULT_3NF_ROWS', v_rows_affected, 'Default -1 records loaded/verified successfully.');

EXCEPTION
    WHEN OTHERS THEN
        INSERT INTO BL_CL.LOG_TABLE (PROCEDURE_NAME, ROWS_AFFECTED, LOG_MESSAGE)
        VALUES ('PR_LOAD_DEFAULT_3NF_ROWS', 0, 'ERROR: ' || SQLERRM);
        RAISE;
END;
$$;
-- ============================================================================
-- 5. MASTER ORCHESTRATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE BL_CL.PR_ORCHESTRATE_BL_3NF_LOAD()
LANGUAGE plpgsql AS $$
BEGIN
    -- 1. Initialize default/non-applicable records
    CALL BL_CL.PR_LOAD_DEFAULT_3NF_ROWS();

    -- 2. Geographic Hierarchy
    CALL BL_CL.PR_LOAD_CE_COUNTRIES();
    CALL BL_CL.PR_LOAD_CE_REGIONS();
    CALL BL_CL.PR_LOAD_CE_STATES();
    CALL BL_CL.PR_LOAD_CE_CITIES();
    CALL BL_CL.PR_LOAD_CE_GEOGRAPHIES();

    -- 3. Product Hierarchy
    CALL BL_CL.PR_LOAD_CE_CATEGORIES();
    CALL BL_CL.PR_LOAD_CE_SUBCATEGORIES();
    CALL BL_CL.PR_LOAD_CE_PRODUCTS();

    -- 4. Calendar Hierarchy
    CALL BL_CL.PR_LOAD_CE_YEARS();
    CALL BL_CL.PR_LOAD_CE_QUARTERS();
    CALL BL_CL.PR_LOAD_CE_MONTHS();
    CALL BL_CL.PR_LOAD_CE_DATES();

    -- 5. Entities and SCD tables
    CALL BL_CL.PR_LOAD_CE_SELLERS();
    CALL BL_CL.PR_LOAD_CE_PAYMENTS();
    CALL BL_CL.PR_LOAD_CE_CUSTOMERS_SCD();

    -- 6. Sales Transaction Facts
    CALL BL_CL.PR_LOAD_CE_SALES();
    CALL BL_CL.PR_LOAD_CE_SALE_ITEMS();

    CALL BL_CL.PR_INSERT_LOG('PR_ORCHESTRATE_BL_3NF_LOAD', 17, 'PIPELINE RUN SUCCESSFULLY');
END;
$$;

-- ============================================================================
-- END OF PROCEDURAL SCRIPT
-- ============================================================================

-- 1. Optimization for Slowly Changing Dimension (SCD Type 2) on Customers
-- Prevents active record lookups from locking the ETL execution on CE_CUSTOMERS_SCD.
CREATE INDEX IF NOT EXISTS idx_ce_cust_scd_lookup
ON BL_3NF.CE_CUSTOMERS_SCD (CUSTOMER_SRC_ID, IS_ACTIVE);

-- 2. Optimization for CE_GEOGRAPHIES
-- Enhances speed during Customer and Seller staging table lookups and joins.
CREATE INDEX IF NOT EXISTS idx_ce_geographies_src
ON BL_3NF.CE_GEOGRAPHIES (lower(GEOGRAPHY_SRC_ID));

-- 3. Optimization for CE_SELLERS
-- Speeds up existence checks and joins on unique seller identifiers.
CREATE INDEX IF NOT EXISTS idx_ce_sellers_src
ON BL_3NF.CE_SELLERS (lower(SELLER_SRC_ID));

-- 4. Optimization for CE_PRODUCTS
-- Facilitates fast product catalog joins and subcategory mapping during ETL.
CREATE INDEX IF NOT EXISTS idx_ce_products_src
ON BL_3NF.CE_PRODUCTS (lower(PRODUCT_SRC_ID));
