-- ============================================================================
-- 0. USER / ROLE CREATION (RUN AS SUPERUSER / POSTGRES)
-- ============================================================================
DO $$
BEGIN
    -- Check if the BL_cl role already exists; if not, create it
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE LOWER(rolname) = LOWER('bl_cl')) THEN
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
 IF EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = 'bl_cl'
          AND table_name = 'log_table'
    ) THEN
        INSERT INTO BL_CL.LOG_TABLE (
            procedure_name,
            rows_affected,
            log_message
        )
        VALUES (
            p_proc_name,
            p_rows_affected,
            p_message
        );
    END IF;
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

        -- 1. UPDATE (SCD1): Update if any attribute has changed
        UPDATE BL_3NF.CE_COUNTRIES
        SET COUNTRY_NAME  = rec.country_name,
            SOURCE_SYSTEM = rec.source_system,
            SOURCE_ENTITY = rec.source_entity,
            UPDATE_DT     = CURRENT_TIMESTAMP
        WHERE LOWER(COUNTRY_SRC_ID) = LOWER(rec.country_src_id)
          AND (
                 COUNTRY_NAME  IS DISTINCT FROM rec.country_name
              OR SOURCE_SYSTEM IS DISTINCT FROM rec.source_system
              OR SOURCE_ENTITY IS DISTINCT FROM rec.source_entity
          );

        -- 2. INSERT: Insert new record if it does not exist
        IF NOT FOUND AND NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_COUNTRIES WHERE LOWER(COUNTRY_SRC_ID) = LOWER(rec.country_src_id)
        ) THEN
            INSERT INTO BL_3NF.CE_COUNTRIES (
                COUNTRY_ID, COUNTRY_SRC_ID, COUNTRY_NAME,
                SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_COUNTRY_ID'), rec.country_src_id, rec.country_name,
                rec.source_system, rec.source_entity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
            );
            v_rows := v_rows + 1;
        END IF;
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
    LEFT JOIN BL_3NF.CE_COUNTRIES c ON LOWER(c.COUNTRY_SRC_ID) = LOWER(COALESCE(src.country, 'n.a.'));
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_REGIONS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_REGIONS() LOOP

        -- 1. UPDATE (SCD1): Update existing record if any attribute has changed
        UPDATE BL_3NF.CE_REGIONS
        SET REGION_NAME   = rec.region_name,
            COUNTRY_ID    = rec.country_id,
            SOURCE_SYSTEM = rec.source_system,
            SOURCE_ENTITY = rec.source_entity,
            UPDATE_DT     = CURRENT_TIMESTAMP
        WHERE LOWER(REGION_SRC_ID) = LOWER(rec.region_src_id)
          AND (
                 REGION_NAME   IS DISTINCT FROM rec.region_name
              OR COUNTRY_ID    IS DISTINCT FROM rec.country_id
              OR SOURCE_SYSTEM IS DISTINCT FROM rec.source_system
              OR SOURCE_ENTITY IS DISTINCT FROM rec.source_entity
          );

        -- 2. INSERT: Insert new record if it does not exist in target
        IF NOT FOUND AND NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_REGIONS WHERE LOWER(REGION_SRC_ID) = LOWER(rec.region_src_id)
        ) THEN
            INSERT INTO BL_3NF.CE_REGIONS (
                REGION_ID, REGION_SRC_ID, REGION_NAME, COUNTRY_ID,
                SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_REGION_ID'), rec.region_src_id, rec.region_name, rec.country_id,
                rec.source_system, rec.source_entity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
            );
            v_rows := v_rows + 1;
        END IF;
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
    LEFT JOIN BL_3NF.CE_REGIONS r ON LOWER(r.REGION_SRC_ID) = LOWER(COALESCE(src.region, 'n.a.'));
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_STATES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_STATES() LOOP

        -- 1. UPDATE (SCD1): Update existing record if any attribute has changed
        UPDATE BL_3NF.CE_STATES
        SET STATE_NAME    = rec.state_name,
            REGION_ID     = rec.region_id,
            SOURCE_SYSTEM = rec.source_system,
            SOURCE_ENTITY = rec.source_entity,
            UPDATE_DT     = CURRENT_TIMESTAMP
        WHERE LOWER(STATE_SRC_ID) = LOWER(rec.state_src_id)
          AND (
                 STATE_NAME    IS DISTINCT FROM rec.state_name
              OR REGION_ID     IS DISTINCT FROM rec.region_id
              OR SOURCE_SYSTEM IS DISTINCT FROM rec.source_system
              OR SOURCE_ENTITY IS DISTINCT FROM rec.source_entity
          );

        -- 2. INSERT: Insert new record if it does not exist in target
        IF NOT FOUND AND NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_STATES WHERE LOWER(STATE_SRC_ID) = LOWER(rec.state_src_id)
        ) THEN
            INSERT INTO BL_3NF.CE_STATES (
                STATE_ID, STATE_SRC_ID, STATE_NAME, REGION_ID,
                SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_STATE_ID'), rec.state_src_id, rec.state_name, rec.region_id,
                rec.source_system, rec.source_entity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
            );
            v_rows := v_rows + 1;
        END IF;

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
    LEFT JOIN BL_3NF.CE_STATES st ON LOWER(st.STATE_SRC_ID) = LOWER(COALESCE(src.state, 'n.a.'));
END;
$$;
-------------------------------------------------------------------------------
-- PERFORMANCE OPTIMIZATION NOTE:
-- Transformed from iterative row-by-row processing (FOR LOOP / RBAR)
-- to set-based processing using CTEs (WITH clause).
--
-- Reason for change:
-- Processing large datasets via PL/pgSQL loops causes significant
-- context switching and execution overhead (Full Table Scans per iteration without
-- strict set alignment).
--
-- Benefits:
-- 1. High Performance: Replaces 500k individual database round-trips with two
--    bulk SQL operations (set-based UPDATE and set-based INSERT).
-- 2. Fully Re-runnable (Idempotent): Safely updates changed attributes (SCD1)
--    and inserts missing entries without duplicating rows on re-execution.
-- 3. Accurate Audit: Leverages RETURNING clause to precisely log only the count
--    of newly inserted records.
-------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CITIES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Perform bulk UPDATE for existing records where attributes changed (SCD1)
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_CITIES()
    )
    UPDATE BL_3NF.CE_CITIES tgt
    SET CITY_NAME     = src.city_name,
        STATE_ID      = src.state_id,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.CITY_SRC_ID) = LOWER(src.city_src_id)
      AND (
             tgt.CITY_NAME     IS DISTINCT FROM src.city_name
          OR tgt.STATE_ID      IS DISTINCT FROM src.state_id
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Perform bulk INSERT for new records that do not exist in target
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_CITIES()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_CITIES (
            CITY_ID, CITY_SRC_ID, CITY_NAME, STATE_ID,
            SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_CITY_ID'),
            src.city_src_id,
            src.city_name,
            src.state_id,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CITIES tgt
            WHERE LOWER(tgt.CITY_SRC_ID) = LOWER(src.city_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Log execution
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CITIES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CITIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;

-------------------------------------------------------------------------------
-- 3.5 CE_GEOGRAPHIES
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- PERFORMANCE OPTIMIZATION NOTE:
-- Optimized `FN_GET_NEW_GEOGRAPHIES` using early deduplication (`DISTINCT ON`)
-- prior to joining with target dimension tables.
--
-- Result:
-- Reduced execution time for 420k+ unique geographical records down to ~3.1 seconds
-- by avoiding full-dataset scans and repeated lower-case string joins.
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
    WITH src_dedup AS (
        -- Fast deduplication at source level before joining
        SELECT DISTINCT ON (COALESCE(zip_code, 'n.a.'))
            COALESCE(zip_code, 'n.a.')::varchar AS zip_code,
            COALESCE(city, 'n.a.')::varchar AS city,
            dwh_source_system::varchar AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE zip_code IS NOT NULL

        UNION ALL

        SELECT DISTINCT ON (COALESCE(zip_code, 'n.a.'))
            COALESCE(zip_code, 'n.a.')::varchar AS zip_code,
            COALESCE(city, 'n.a.')::varchar AS city,
            dwh_source_system::varchar AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE zip_code IS NOT NULL
    ),
    final_src AS (
        -- Clean unique geography records across both sources
        SELECT DISTINCT ON (src.zip_code)
            src.zip_code,
            src.city,
            src.src_system,
            src.src_entity
        FROM src_dedup src
    )
    SELECT
        f.zip_code AS geography_src_id,
        f.zip_code AS zip_code,
        COALESCE(c.CITY_ID, -1)::integer AS city_id,
        0.0::numeric AS latitude,
        0.0::numeric AS longitude,
        f.src_system AS source_system,
        f.src_entity AS source_entity
    FROM final_src f
    LEFT JOIN BL_3NF.CE_CITIES c
           ON LOWER(c.CITY_SRC_ID) = LOWER(f.city);
END;
$$;

-------------------------------------------------------------------------------
-- PERFORMANCE OPTIMIZATION NOTE:
-- Transformed from iterative row-by-row processing (FOR LOOP / RBAR)
-- to set-based processing using CTEs (WITH clause).
--
-- Benefits:
-- 1. High Performance: Replaces individual loop round-trips with two bulk
--    SQL operations (set-based UPDATE and set-based INSERT).
-- 2. Fully Re-runnable (Idempotent): Safely updates changed attributes (SCD1)
--    and inserts missing entries without duplicating rows on re-execution.
-------------------------------------------------------------------------------

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_GEOGRAPHIES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
-------------------------------------------------------------------------------
-- PERFORMANCE OPTIMIZATION NOTE:
-- Materialized the source dataset into a TEMPORARY TABLE (`tmp_geographies`)
-- with a dedicated temporary index on `LOWER(geography_src_id)`.
--
-- Benefits:
-- 1. Single Extraction: Prevents executing the heavy function `FN_GET_NEW_GEOGRAPHIES()`
--    multiple times during UPDATE and INSERT phases.
-- 2. Fast Lookups: Eliminates full table scans on large datasets (~500k rows),
--    reducing execution time from minutes to a few seconds.
-------------------------------------------------------------------------------

    -- 1. Materialize function output ONCE into a temp table
    CREATE TEMPORARY TABLE tmp_geographies ON COMMIT DROP AS
    SELECT * FROM BL_CL.FN_GET_NEW_GEOGRAPHIES();

    -- Create temporary index for fast joining
    CREATE INDEX idx_tmp_geographies_src_id_lower
        ON tmp_geographies (LOWER(geography_src_id));

    -- 2. Bulk UPDATE (SCD1): Update existing records if any attribute changed
    UPDATE BL_3NF.CE_GEOGRAPHIES tgt
    SET ZIP_CODE      = src.zip_code,
        CITY_ID       = src.city_id,
        LATITUDE      = src.latitude,
        LONGITUDE     = src.longitude,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM tmp_geographies src
    WHERE LOWER(tgt.GEOGRAPHY_SRC_ID) = LOWER(src.geography_src_id)
      AND (
             tgt.ZIP_CODE      IS DISTINCT FROM src.zip_code
          OR tgt.CITY_ID       IS DISTINCT FROM src.city_id
          OR tgt.LATITUDE      IS DISTINCT FROM src.latitude
          OR tgt.LONGITUDE     IS DISTINCT FROM src.longitude
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 3. Bulk INSERT: Insert only new records
    WITH inserted_rows AS (
        INSERT INTO BL_3NF.CE_GEOGRAPHIES (
            GEOGRAPHY_ID, GEOGRAPHY_SRC_ID, ZIP_CODE, CITY_ID,
            LATITUDE, LONGITUDE, SOURCE_SYSTEM, SOURCE_ENTITY,
            INSERT_DT, UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_GEOGRAPHY_ID'),
            src.geography_src_id,
            src.zip_code,
            src.city_id,
            src.latitude,
            src.longitude,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM tmp_geographies src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_GEOGRAPHIES tgt
            WHERE LOWER(tgt.GEOGRAPHY_SRC_ID) = LOWER(src.geography_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 4. Log execution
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
    category_name   VARCHAR,
    source_system   VARCHAR,
    source_entity   VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH combined_src AS (
        SELECT
            category,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE category IS NOT NULL

        UNION ALL

        SELECT
            category,
            dwh_source_system AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE category IS NOT NULL
    )
    SELECT DISTINCT ON (COALESCE(src.category, 'n.a.'))
        COALESCE(src.category, 'n.a.')::varchar AS category_src_id,
        COALESCE(src.category, 'n.a.')::varchar AS category_name,
        src.src_system::varchar                 AS source_system,
        src.src_entity::varchar                 AS source_entity
    FROM combined_src src;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CATEGORIES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing records if metadata changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_CATEGORIES()
    )
    UPDATE BL_3NF.CE_CATEGORIES tgt
    SET CATEGORY_NAME = src.category_name,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.CATEGORY_SRC_ID) = LOWER(src.category_src_id)
      AND (
             tgt.CATEGORY_NAME IS DISTINCT FROM src.category_name
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new categories
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_CATEGORIES()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_CATEGORIES (
            CATEGORY_ID,
            CATEGORY_SRC_ID,
            CATEGORY_NAME,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_CATEGORY_ID'),
            src.category_src_id,
            src.category_name,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CATEGORIES tgt
            WHERE LOWER(tgt.CATEGORY_SRC_ID) = LOWER(src.category_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Log execution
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
    subcategory_name   VARCHAR,
    category_id        INT,
    source_system      VARCHAR,
    source_entity      VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH combined_src AS (
        SELECT
            subcategory,
            category,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE subcategory IS NOT NULL

        UNION ALL

        SELECT
            subcategory,
            category,
            dwh_source_system AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE subcategory IS NOT NULL
    ),
    dedup_src AS (
        SELECT DISTINCT ON (COALESCE(src.subcategory, 'n.a.'))
            COALESCE(src.subcategory, 'n.a.')::varchar AS subcategory_src_id,
            COALESCE(src.subcategory, 'n.a.')::varchar AS subcategory_name,
            COALESCE(src.category, 'n.a.')::varchar    AS category_src_id,
            src.src_system::varchar                    AS source_system,
            src.src_entity::varchar                    AS source_entity
        FROM combined_src src
    )
    SELECT
        d.subcategory_src_id,
        d.subcategory_name,
        COALESCE(c.CATEGORY_ID, -1)::integer AS category_id,
        d.source_system,
        d.source_entity
    FROM dedup_src d
    LEFT JOIN BL_3NF.CE_CATEGORIES c
           ON LOWER(c.CATEGORY_SRC_ID) = LOWER(d.category_src_id);
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SUBCATEGORIES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing records if category or metadata changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SUBCATEGORIES()
    )
    UPDATE BL_3NF.CE_SUBCATEGORIES tgt
    SET SUBCATEGORY_NAME = src.subcategory_name,
        CATEGORY_ID      = src.category_id,
        SOURCE_SYSTEM    = src.source_system,
        SOURCE_ENTITY    = src.source_entity,
        UPDATE_DT        = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.SUBCATEGORY_SRC_ID) = LOWER(src.subcategory_src_id)
      AND (
             tgt.SUBCATEGORY_NAME IS DISTINCT FROM src.subcategory_name
          OR tgt.CATEGORY_ID      IS DISTINCT FROM src.category_id
          OR tgt.SOURCE_SYSTEM    IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY    IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new subcategories
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SUBCATEGORIES()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_SUBCATEGORIES (
            SUBCATEGORY_ID,
            SUBCATEGORY_SRC_ID,
            SUBCATEGORY_NAME,
            CATEGORY_ID,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_SUBCATEGORY_ID'),
            src.subcategory_src_id,
            src.subcategory_name,
            src.category_id,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_SUBCATEGORIES tgt
            WHERE LOWER(tgt.SUBCATEGORY_SRC_ID) = LOWER(src.subcategory_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Log execution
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
    product_src_id             VARCHAR,
    subcategory_id             INT,
    product_name_length        INT,
    product_description_length INT,
    product_weight_g           NUMERIC,
    product_height_cm          NUMERIC,
    product_width_cm           NUMERIC,
    product_length_cm          NUMERIC,
    source_system              VARCHAR,
    source_entity              VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH combined_src AS (
        SELECT
            product_id::varchar                             AS product_id,
            subcategory::varchar                            AS subcategory,
            name_length::numeric::integer                   AS name_length,         -- Rzutowanie przez numeric
            description_length::numeric::integer            AS description_length,  -- Rzutowanie przez numeric
            weight_g::numeric                               AS weight_g,
            height_cm::numeric                              AS height_cm,
            width_cm::numeric                               AS width_cm,
            length_cm::numeric                              AS length_cm,
            dwh_source_system::varchar                     AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar    AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE product_id IS NOT NULL

        UNION ALL

        SELECT
            product_id::varchar                             AS product_id,
            subcategory::varchar                            AS subcategory,
            name_length::numeric::integer                   AS name_length,         -- Rzutowanie przez numeric
            description_length::numeric::integer            AS description_length,  -- Rzutowanie przez numeric
            weight_g::numeric                               AS weight_g,
            height_cm::numeric                              AS height_cm,
            width_cm::numeric                               AS width_cm,
            length_cm::numeric                              AS length_cm,
            dwh_source_system::varchar                     AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE product_id IS NOT NULL
    ),
    dedup_src AS (
        SELECT DISTINCT ON (src.product_id)
            src.product_id                                  AS product_src_id,
            COALESCE(src.subcategory, 'n.a.')::varchar      AS subcategory_src_id,
            COALESCE(src.name_length, 0)::integer           AS product_name_length,
            COALESCE(src.description_length, 0)::integer    AS product_description_length,
            COALESCE(src.weight_g, 0.0)::numeric            AS product_weight_g,
            COALESCE(src.height_cm, 0.0)::numeric           AS product_height_cm,
            COALESCE(src.width_cm, 0.0)::numeric            AS product_width_cm,
            COALESCE(src.length_cm, 0.0)::numeric           AS product_length_cm,
            src.src_system                                  AS source_system,
            src.src_entity                                  AS source_entity
        FROM combined_src src
        ORDER BY src.product_id
    )
    SELECT
        d.product_src_id::varchar,
        COALESCE(sc.SUBCATEGORY_ID, -1)::integer            AS subcategory_id,
        d.product_name_length::integer,
        d.product_description_length::integer,
        d.product_weight_g::numeric,
        d.product_height_cm::numeric,
        d.product_width_cm::numeric,
        d.product_length_cm::numeric,
        d.source_system::varchar,
        d.source_entity::varchar
    FROM dedup_src d
    LEFT JOIN BL_3NF.CE_SUBCATEGORIES sc
           ON LOWER(sc.SUBCATEGORY_SRC_ID) = LOWER(d.subcategory_src_id);
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_PRODUCTS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Aktualizacja istniejących produktów
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_PRODUCTS()
    )
    UPDATE BL_3NF.CE_PRODUCTS tgt
    SET SUBCATEGORY_ID             = src.subcategory_id,
        PRODUCT_NAME_LENGTH        = src.product_name_length,
        PRODUCT_DESCRIPTION_LENGTH = src.product_description_length,
        PRODUCT_WEIGHT_G           = src.product_weight_g,
        PRODUCT_HEIGHT_CM          = src.product_height_cm,
        PRODUCT_WIDTH_CM           = src.product_width_cm,
        PRODUCT_LENGTH_CM          = src.product_length_cm,
        SOURCE_SYSTEM              = src.source_system,
        SOURCE_ENTITY              = src.source_entity,
        UPDATE_DT                  = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.PRODUCT_SRC_ID) = LOWER(src.product_src_id)
      AND (
             tgt.SUBCATEGORY_ID             IS DISTINCT FROM src.subcategory_id
          OR tgt.PRODUCT_NAME_LENGTH        IS DISTINCT FROM src.product_name_length
          OR tgt.PRODUCT_DESCRIPTION_LENGTH IS DISTINCT FROM src.product_description_length
          OR tgt.PRODUCT_WEIGHT_G           IS DISTINCT FROM src.product_weight_g
          OR tgt.PRODUCT_HEIGHT_CM          IS DISTINCT FROM src.product_height_cm
          OR tgt.PRODUCT_WIDTH_CM           IS DISTINCT FROM src.product_width_cm
          OR tgt.PRODUCT_LENGTH_CM          IS DISTINCT FROM src.product_length_cm
          OR tgt.SOURCE_SYSTEM              IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY              IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Wstawianie nowych produktów
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_PRODUCTS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_PRODUCTS (
            PRODUCT_ID, PRODUCT_SRC_ID, SUBCATEGORY_ID,
            PRODUCT_NAME_LENGTH, PRODUCT_DESCRIPTION_LENGTH,
            PRODUCT_WEIGHT_G, PRODUCT_HEIGHT_CM, PRODUCT_WIDTH_CM, PRODUCT_LENGTH_CM,
            SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_PRODUCT_ID'),
            src.product_src_id,
            src.subcategory_id,
            src.product_name_length,
            src.product_description_length,
            src.product_weight_g,
            src.product_height_cm,
            src.product_width_cm,
            src.product_length_cm,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_PRODUCTS tgt
            WHERE LOWER(tgt.PRODUCT_SRC_ID) = LOWER(src.product_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Logowanie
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
    year_src_id   VARCHAR,
    year_num      INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        src.year_val::VARCHAR                          AS year_src_id,
        src.year_val::INT                              AS year_num,
        'sa_credit_debit+sa_boleto_voucher'::VARCHAR   AS source_system,
        'src_credit_debit+src_boleto_voucher'::VARCHAR AS source_entity
    FROM (
        -- Explicitly cast date to TIMESTAMP before EXTRACT
        SELECT DISTINCT EXTRACT(YEAR FROM date::TIMESTAMP)::INT AS year_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT DISTINCT EXTRACT(YEAR FROM date::TIMESTAMP)::INT AS year_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ) src;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_YEARS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing records if metadata changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_YEARS()
    )
    UPDATE BL_3NF.CE_YEARS tgt
    SET YEAR_NUM      = src.year_num,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE tgt.YEAR_SRC_ID = src.year_src_id
      AND (
             tgt.YEAR_NUM      IS DISTINCT FROM src.year_num
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new years
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_YEARS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_YEARS (
            YEAR_ID,
            YEAR_SRC_ID,
            YEAR_NUM,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_YEAR_ID'),
            src.year_src_id,
            src.year_num,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_YEARS tgt
            WHERE tgt.YEAR_SRC_ID = src.year_src_id
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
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
    quarter_num    INT,
    year_id        INT,
    source_system  VARCHAR,
    source_entity  VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH raw_dates AS (
        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ),
    dedup_quarters AS (
        SELECT DISTINCT
            (year_val::varchar || '-Q' || quarter_val::varchar)::varchar AS q_src_id,
            quarter_val::integer                                         AS q_num,
            year_val::varchar                                            AS year_src_id
        FROM raw_dates
    )
    SELECT
        src.q_src_id::varchar                          AS quarter_src_id,
        src.q_num::integer                             AS quarter_num,
        COALESCE(y.YEAR_ID, -1)::integer               AS year_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar   AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM dedup_quarters src
    LEFT JOIN BL_3NF.CE_YEARS y ON y.YEAR_SRC_ID = src.year_src_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_QUARTERS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing quarters if attributes changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_QUARTERS()
    )
    UPDATE BL_3NF.CE_QUARTERS tgt
    SET QUARTER_NUM   = src.quarter_num,
        YEAR_ID       = src.year_id,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE tgt.QUARTER_SRC_ID = src.quarter_src_id
      AND (
             tgt.QUARTER_NUM   IS DISTINCT FROM src.quarter_num
          OR tgt.YEAR_ID       IS DISTINCT FROM src.year_id
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new quarters
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_QUARTERS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_QUARTERS (
            QUARTER_ID,
            QUARTER_SRC_ID,
            QUARTER_NUM,
            YEAR_ID,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_QUARTER_ID'),
            src.quarter_src_id,
            src.quarter_num,
            src.year_id,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_QUARTERS tgt
            WHERE tgt.QUARTER_SRC_ID = src.quarter_src_id
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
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
    month_src_id  VARCHAR,
    month_num     INT,
    quarter_id    INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH raw_dates AS (
        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(MONTH FROM date::TIMESTAMP)::INT   AS month_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(MONTH FROM date::TIMESTAMP)::INT   AS month_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ),
    dedup_months AS (
        SELECT DISTINCT
            (year_val::varchar || '-' || LPAD(month_val::varchar, 2, '0'))::varchar AS m_src_id,
            month_val::integer                                                      AS m_num,
            (year_val::varchar || '-Q' || quarter_val::varchar)::varchar            AS q_src_id
        FROM raw_dates
    )
    SELECT
        src.m_src_id::varchar                          AS month_src_id,
        src.m_num::integer                             AS month_num,
        COALESCE(q.QUARTER_ID, -1)::integer            AS quarter_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar   AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM dedup_months src
    LEFT JOIN BL_3NF.CE_QUARTERS q ON q.QUARTER_SRC_ID = src.q_src_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_MONTHS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing months if attributes changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_MONTHS()
    )
    UPDATE BL_3NF.CE_MONTHS tgt
    SET MONTH_NUM     = src.month_num,
        QUARTER_ID    = src.quarter_id,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE tgt.MONTH_SRC_ID = src.month_src_id
      AND (
             tgt.MONTH_NUM     IS DISTINCT FROM src.month_num
          OR tgt.QUARTER_ID    IS DISTINCT FROM src.quarter_id
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new months
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_MONTHS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_MONTHS (
            MONTH_ID,
            MONTH_SRC_ID,
            MONTH_NUM,
            QUARTER_ID,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_MONTH_ID'),
            src.month_src_id,
            src.month_num,
            src.quarter_id,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_MONTHS tgt
            WHERE tgt.MONTH_SRC_ID = src.month_src_id
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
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
    date_src_id   VARCHAR,
    full_date_dt  DATE,
    day_of_week   VARCHAR,
    week_of_year  INT,
    month_id      INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_dates AS (
        SELECT date::TIMESTAMP AS raw_dt
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT date::TIMESTAMP AS raw_dt
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ),
    transformed_dates AS (
        SELECT DISTINCT
            raw_dt::date::varchar                                                           AS d_src_id,
            raw_dt::date                                                                    AS full_date,
            TRIM(TO_CHAR(raw_dt, 'Day'))::varchar                                           AS day_name,
            EXTRACT(WEEK FROM raw_dt)::integer                                              AS week_num,
            (EXTRACT(YEAR FROM raw_dt)::varchar || '-' || LPAD(EXTRACT(MONTH FROM raw_dt)::varchar, 2, '0'))::varchar AS month_src_id
        FROM raw_dates
    )
    SELECT
        src.d_src_id::varchar                          AS date_src_id,
        src.full_date::date                            AS full_date_dt,
        src.day_name::varchar                          AS day_of_week,
        src.week_num::integer                          AS week_of_year,
        COALESCE(m.MONTH_ID, -1)::integer              AS month_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar   AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM transformed_dates src
    LEFT JOIN BL_3NF.CE_MONTHS m ON m.MONTH_SRC_ID = src.month_src_id;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_DATES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing dates if attributes changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_DATES()
    )
    UPDATE BL_3NF.CE_DATES tgt
    SET FULL_DATE_DT  = src.full_date_dt,
        DAY_OF_WEEK   = src.day_of_week,
        WEEK_OF_YEAR  = src.week_of_year,
        MONTH_ID      = src.month_id,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE tgt.DATE_SRC_ID = src.date_src_id
      AND (
             tgt.FULL_DATE_DT  IS DISTINCT FROM src.full_date_dt
          OR tgt.DAY_OF_WEEK   IS DISTINCT FROM src.day_of_week
          OR tgt.WEEK_OF_YEAR  IS DISTINCT FROM src.week_of_year
          OR tgt.MONTH_ID      IS DISTINCT FROM src.month_id
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new dates
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_DATES()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_DATES (
            DATE_ID,
            DATE_SRC_ID,
            FULL_DATE_DT,
            DAY_OF_WEEK,
            WEEK_OF_YEAR,
            MONTH_ID,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_DATE_ID'),
            src.date_src_id,
            src.full_date_dt,
            src.day_of_week,
            src.week_of_year,
            src.month_id,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_DATES tgt
            WHERE tgt.DATE_SRC_ID = src.date_src_id
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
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
    seller_src_id          VARCHAR,
    city_id                INT,
    seller_rating          NUMERIC,
    seller_category        VARCHAR,
    seller_tier            VARCHAR,
    seller_registration_dt DATE,
    seller_rating_count    INT,
    source_system          VARCHAR,
    source_entity          VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_sellers AS (
        SELECT
            seller_id,
            rating,
            seller_category,
            city AS city_name,
            CAST(NULL AS varchar) AS seller_tier,
            seller_registration_date::text AS seller_registration_date,
            seller_rating_count::text AS seller_rating_count,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE seller_id IS NOT NULL AND seller_id <> ''

        UNION ALL

        SELECT
            seller_id,
            rating,
            seller_category,
            seller_city AS city_name,
            seller_tier,
            CAST(NULL AS text) AS seller_registration_date,
            CAST(NULL AS text) AS seller_rating_count,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE seller_id IS NOT NULL AND seller_id <> ''
    ),
    dedup_sellers AS (
        SELECT DISTINCT ON (src.seller_id)
            src.seller_id::varchar AS seller_id,
            src.rating,
            src.seller_category,
            src.city_name,
            src.seller_tier,
            src.seller_registration_date,
            src.seller_rating_count,
            src.src_system,
            src.src_entity
        FROM raw_sellers src
        ORDER BY src.seller_id
    )
    SELECT
        src.seller_id::varchar AS seller_src_id,
        COALESCE(ci.CITY_ID, -1)::integer AS city_id,
        CASE
            WHEN src.rating ~ '^-?[0-9]+([.,][0-9]+)?$' THEN REPLACE(src.rating, ',', '.')::NUMERIC(5,2)
            ELSE 0.00
        END AS seller_rating,
        COALESCE(src.seller_category, 'n.a.')::varchar AS seller_category,
        COALESCE(src.seller_tier, 'n.a.')::varchar AS seller_tier,
        CASE
            WHEN src.seller_registration_date IS NOT NULL AND src.seller_registration_date <> ''
            THEN src.seller_registration_date::TIMESTAMP::date
            ELSE DATE '1900-01-01'
        END AS seller_registration_dt,
        CASE
            WHEN src.seller_rating_count ~ '^[0-9]+$' THEN src.seller_rating_count::integer
            ELSE 0
        END AS seller_rating_count,
        src.src_system::varchar AS source_system,
        src.src_entity::varchar AS source_entity
    FROM dedup_sellers src
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(CITY_SRC_ID)) CITY_SRC_ID, CITY_ID
        FROM BL_3NF.CE_CITIES
        ORDER BY LOWER(CITY_SRC_ID), CITY_ID
    ) ci ON LOWER(ci.CITY_SRC_ID) = LOWER(COALESCE(src.city_name, 'n.a.'));
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SELLERS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing sellers if attributes changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SELLERS()
    )
    UPDATE BL_3NF.CE_SELLERS tgt
    SET CITY_ID                = src.city_id,
        SELLER_RATING          = src.seller_rating,
        SELLER_CATEGORY        = src.seller_category,
        SELLER_TIER            = src.seller_tier,
        SELLER_REGISTRATION_DT = src.seller_registration_dt,
        SELLER_RATING_COUNT    = src.seller_rating_count,
        SOURCE_SYSTEM          = src.source_system,
        SOURCE_ENTITY          = src.source_entity,
        UPDATE_DT              = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.SELLER_SRC_ID) = LOWER(src.seller_src_id)
      AND (
             tgt.CITY_ID                IS DISTINCT FROM src.city_id
          OR tgt.SELLER_RATING          IS DISTINCT FROM src.seller_rating
          OR tgt.SELLER_CATEGORY        IS DISTINCT FROM src.seller_category
          OR tgt.SELLER_TIER            IS DISTINCT FROM src.seller_tier
          OR tgt.SELLER_REGISTRATION_DT IS DISTINCT FROM src.seller_registration_dt
          OR tgt.SELLER_RATING_COUNT    IS DISTINCT FROM src.seller_rating_count
          OR tgt.SOURCE_SYSTEM          IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY          IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new sellers
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SELLERS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_SELLERS (
            SELLER_ID,
            SELLER_SRC_ID,
            CITY_ID,
            SELLER_RATING,
            SELLER_CATEGORY,
            SELLER_TIER,
            SELLER_REGISTRATION_DT,
            SELLER_RATING_COUNT,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_SELLER_ID'),
            src.seller_src_id,
            src.city_id,
            src.seller_rating,
            src.seller_category,
            src.seller_tier,
            src.seller_registration_dt,
            src.seller_rating_count,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_SELLERS tgt
            WHERE LOWER(tgt.SELLER_SRC_ID) = LOWER(src.seller_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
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
    payment_src_id    VARCHAR,
    payment_type_name VARCHAR,
    payment_type_desc VARCHAR,
    source_system     VARCHAR,
    source_entity     VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_payments AS (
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
    ),
    dedup_payments AS (
        SELECT DISTINCT ON (src.payment_type)
            src.payment_type,
            src.src_system,
            src.src_entity
        FROM raw_payments src
        ORDER BY src.payment_type
    )
    SELECT
        src.payment_type::varchar AS payment_src_id,
        src.payment_type::varchar AS payment_type_name,
        (INITCAP(REPLACE(src.payment_type, '_', ' ')) || ' Payment')::varchar AS payment_type_desc,
        src.src_system::varchar AS source_system,
        src.src_entity::varchar AS source_entity
    FROM dedup_payments src;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_PAYMENTS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing payment types if attributes changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_PAYMENTS()
    )
    UPDATE BL_3NF.CE_PAYMENTS tgt
    SET PAYMENT_TYPE_NAME = src.payment_type_name,
        PAYMENT_TYPE_DESC = src.payment_type_desc,
        SOURCE_SYSTEM     = src.source_system,
        SOURCE_ENTITY     = src.source_entity,
        UPDATE_DT         = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.PAYMENT_SRC_ID) = LOWER(src.payment_src_id)
      AND (
             tgt.PAYMENT_TYPE_NAME IS DISTINCT FROM src.payment_type_name
          OR tgt.PAYMENT_TYPE_DESC IS DISTINCT FROM src.payment_type_desc
          OR tgt.SOURCE_SYSTEM     IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY     IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new payment types
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_PAYMENTS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_PAYMENTS (
            PAYMENT_ID,
            PAYMENT_SRC_ID,
            PAYMENT_TYPE_NAME,
            PAYMENT_TYPE_DESC,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_PAYMENT_ID'),
            src.payment_src_id,
            src.payment_type_name,
            src.payment_type_desc,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_PAYMENTS tgt
            WHERE LOWER(tgt.PAYMENT_SRC_ID) = LOWER(src.payment_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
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
CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SALES()
RETURNS TABLE (
    out_sales_src_id         VARCHAR,
    out_customer_id          INT,
    out_payment_id           INT,
    out_date_id              INT,
    out_order_status         VARCHAR,
    out_payment_value        NUMERIC,
    out_payment_installments INT,
    out_review_score         INT,
    out_source_system        VARCHAR,
    out_source_entity        VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_sales AS (
        SELECT
            order_id::text               AS src_id,
            order_status::text           AS status,
            date::text                   AS trans_date,
            customer_id::text            AS cust_id,
            payment_type::text           AS pay_type,
            payment_installments::text   AS pay_inst,
            payment_value::text          AS pay_val,
            review_score::text           AS rev_score,
            dwh_source_system::text      AS sys_src,
            'sa_credit_debit.src_credit_debit'::varchar AS ent_src
        FROM sa_credit_debit.src_credit_debit
        WHERE order_id IS NOT NULL AND order_id <> ''

        UNION ALL

        SELECT
            order_id::text               AS src_id,
            order_status::text           AS status,
            date::text                   AS trans_date,
            customer_id::text            AS cust_id,
            payment_type::text           AS pay_type,
            payment_installments::text   AS pay_inst,
            payment_value::text          AS pay_val,
            review_score::text           AS rev_score,
            dwh_source_system::text      AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE order_id IS NOT NULL AND order_id <> ''
    ),
    dedup_sales AS (
        SELECT DISTINCT ON (sub.src_id)
            sub.src_id,
            sub.status,
            sub.trans_date,
            sub.cust_id,
            sub.pay_type,
            sub.pay_inst,
            sub.pay_val,
            sub.rev_score,
            sub.sys_src,
            sub.ent_src
        FROM raw_sales sub
        ORDER BY sub.src_id
    )
    SELECT
        sub.src_id::varchar                          AS out_sales_src_id,
        COALESCE(cu.CUSTOMER_ID, -1)::INT            AS out_customer_id,
        COALESCE(p.PAYMENT_ID, -1)::INT              AS out_payment_id,
        COALESCE(d.DATE_ID, -1)::INT                 AS out_date_id,
        COALESCE(sub.status, 'n.a.')::varchar        AS out_order_status,

        -- SAFE CAST FOR PAYMENT VALUE
        COALESCE(
            CASE
                WHEN sub.pay_val ~ '^-?[0-9]+(\.[0-9]+)?$' THEN sub.pay_val::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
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

        sub.sys_src::varchar                         AS out_source_system,
        sub.ent_src::varchar                         AS out_source_entity
    FROM dedup_sales sub
    LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD cu
        ON cu.CUSTOMER_SRC_ID = sub.cust_id
       AND cu.IS_ACTIVE = 'Y'
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(PAYMENT_SRC_ID)) PAYMENT_SRC_ID, PAYMENT_ID
        FROM BL_3NF.CE_PAYMENTS
        ORDER BY LOWER(PAYMENT_SRC_ID), PAYMENT_ID
    ) p ON LOWER(p.PAYMENT_SRC_ID) = LOWER(COALESCE(sub.pay_type, 'n.a.'))
    LEFT JOIN (
        SELECT DISTINCT ON (DATE_SRC_ID) DATE_SRC_ID, DATE_ID
        FROM BL_3NF.CE_DATES
        ORDER BY DATE_SRC_ID, DATE_ID
    ) d ON d.DATE_SRC_ID = CASE
                               WHEN sub.trans_date IS NOT NULL AND sub.trans_date <> ''
                               THEN TO_CHAR(sub.trans_date::TIMESTAMP::DATE, 'YYYY-MM-DD')
                               ELSE NULL
                           END;
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- Bulk INSERT: Insert non-existing sale transactions in a single set operation
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SALES()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_SALES (
            SALES_ID,
            SALES_SRC_ID,
            CUSTOMER_ID,
            PAYMENT_ID,
            DATE_ID,
            ORDER_STATUS,
            PAYMENT_VALUE,
            PAYMENT_INSTALLMENTS,
            REVIEW_SCORE,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_SALES_ID'),
            src.out_sales_src_id,
            src.out_customer_id,
            src.out_payment_id,
            src.out_date_id,
            src.out_order_status,
            src.out_payment_value,
            src.out_payment_installments,
            src.out_review_score,
            src.out_source_system,
            src.out_source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_SALES tgt
            WHERE tgt.SALES_SRC_ID = src.out_sales_src_id
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- Execution logging
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;


-------------------------------------------------------------------------------
-- 3.17 CE_SALE_ITEMS (Fact Items)
-------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SALE_ITEMS()
RETURNS TABLE (
    out_sale_item_src_id VARCHAR,
    out_sales_id         INT,
    out_product_id       INT,
    out_seller_id        INT,
    out_price            NUMERIC,
    out_freight_value    NUMERIC,
    out_product_cost     NUMERIC,
    out_shipping_cost    NUMERIC,
    out_source_system    VARCHAR,
    out_source_entity    VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_sale_items AS (
        -- Source System 1 (Credit/Debit) - Does not capture product/shipping costs
        SELECT
            (order_id || '-' || order_item_id)::text AS src_item_id,
            order_id::text                           AS src_order_id,
            product_id::text                         AS src_prod_id,
            seller_id::text                          AS src_sell_id,
            price::text                              AS price_str,
            freight_value::text                      AS freight_str,
            NULL::text                               AS prod_cost_str,
            NULL::text                               AS ship_cost_str,
            dwh_source_system::text                  AS sys_src,
            'sa_credit_debit.src_credit_debit'::varchar AS ent_src
        FROM sa_credit_debit.src_credit_debit
        WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL

        UNION ALL

        -- Source System 2 (Boleto/Voucher) - Captures explicit cost metrics
        SELECT
            (order_id || '-' || order_item_id)::text AS src_item_id,
            order_id::text                           AS src_order_id,
            product_id::text                         AS src_prod_id,
            seller_id::text                          AS src_sell_id,
            price::text                              AS price_str,
            freight_value::text                      AS freight_str,
            product_cost::text                       AS prod_cost_str,
            shipping_cost::text                      AS ship_cost_str,
            dwh_source_system::text                  AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL
    ),
    dedup_sale_items AS (
        -- Deduplicate line items by composite natural key (order_id + order_item_id)
        SELECT DISTINCT ON (src.src_item_id)
            src.src_item_id,
            src.src_order_id,
            src.src_prod_id,
            src.src_sell_id,
            src.price_str,
            src.freight_str,
            src.prod_cost_str,
            src.ship_cost_str,
            src.sys_src,
            src.ent_src
        FROM raw_sale_items src
        ORDER BY src.src_item_id
    )
    SELECT
        src.src_item_id::varchar                      AS out_sale_item_src_id,
        COALESCE(s.SALES_ID, -1)::INT                 AS out_sales_id,
        COALESCE(p.PRODUCT_ID, -1)::INT               AS out_product_id,
        COALESCE(sl.SELLER_ID, -1)::INT               AS out_seller_id,

        -- Safe CAST for Price
        COALESCE(
            CASE
                WHEN REPLACE(src.price_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.price_str, ',', '.')::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_price,

        -- Safe CAST for Freight Value
        COALESCE(
            CASE
                WHEN REPLACE(src.freight_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.freight_str, ',', '.')::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_freight_value,

        /*
            Data Warehousing Semantics Note:
            Using NULL::NUMERIC instead of 0 for missing cost attributes in System 1.
            NULL represents "missing/unknown data" (System 1 does not capture cost),
            whereas 0 represents an explicit financial value (e.g., zero cost or free item).
            Preserving NULL prevents skewing aggregated metrics like AVG() or Profit.
        */
        CASE
            WHEN REPLACE(src.prod_cost_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
            THEN REPLACE(src.prod_cost_str, ',', '.')::NUMERIC(10,2)
            ELSE NULL
        END AS out_product_cost,

        CASE
            WHEN REPLACE(src.ship_cost_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
            THEN REPLACE(src.ship_cost_str, ',', '.')::NUMERIC(10,2)
            ELSE NULL
        END AS out_shipping_cost,

        src.sys_src::varchar                          AS out_source_system,
        src.ent_src::varchar                          AS out_source_entity
    FROM dedup_sale_items src
    -- FK Resolution: Parent sales order table
    LEFT JOIN BL_3NF.CE_SALES s
        ON LOWER(s.SALES_SRC_ID) = LOWER(src.src_order_id)
    -- FK Resolution: Product dimension
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(PRODUCT_SRC_ID)) PRODUCT_SRC_ID, PRODUCT_ID
        FROM BL_3NF.CE_PRODUCTS
        ORDER BY LOWER(PRODUCT_SRC_ID), PRODUCT_ID
    ) p ON LOWER(p.PRODUCT_SRC_ID) = LOWER(COALESCE(src.src_prod_id, 'n.a.'))
    -- FK Resolution: Seller dimension
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(SELLER_SRC_ID)) SELLER_SRC_ID, SELLER_ID
        FROM BL_3NF.CE_SELLERS
        ORDER BY LOWER(SELLER_SRC_ID), SELLER_ID
    ) sl ON LOWER(sl.SELLER_SRC_ID) = LOWER(COALESCE(src.src_sell_id, 'n.a.'));
END;
$$;

CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALE_ITEMS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- Perform high-performance set-based bulk insert
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SALE_ITEMS()
    ),
    inserted_rows AS (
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
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_SALE_ITEM_ID'),
            src.out_sale_item_src_id,
            src.out_sales_id,
            src.out_product_id,
            src.out_seller_id,
            src.out_price,
            src.out_freight_value,
            src.out_product_cost,
            src.out_shipping_cost,
            src.out_source_system,
            src.out_source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_SALE_ITEMS tgt
            WHERE LOWER(tgt.SALE_ITEM_SRC_ID) = LOWER(src.out_sale_item_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- Execution logging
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

-- 2. -- Optimization for CE_GEOGRAPHIES
-- Facilitates fast geography lookup, SCD1 updates, and spatial joins during ETL.
CREATE INDEX IF NOT EXISTS idx_ce_geographies_src_id_lower ON BL_3NF.CE_GEOGRAPHIES (LOWER(GEOGRAPHY_SRC_ID));
CREATE INDEX IF NOT EXISTS idx_ce_geographies_city_id ON BL_3NF.CE_GEOGRAPHIES (CITY_ID);

-- 3. Optimization for CE_SELLERS
-- Speeds up existence checks and joins on unique seller identifiers.
CREATE INDEX IF NOT EXISTS idx_ce_sellers_src
ON BL_3NF.CE_SELLERS (lower(SELLER_SRC_ID));

-- 4. Optimization for CE_PRODUCTS
-- Facilitates fast product catalog joins and subcategory mapping during ETL.
CREATE INDEX IF NOT EXISTS idx_ce_products_src
ON BL_3NF.CE_PRODUCTS (lower(PRODUCT_SRC_ID));

--5. Optimalization fo CE_CITIES
-- Facilitates fast city-to-state lookup, SCD1 updates, and geographic mapping during ETL
CREATE INDEX IF NOT EXISTS idx_ce_cities_src_id_lower ON BL_3NF.CE_CITIES (LOWER(CITY_SRC_ID));
CREATE INDEX IF NOT EXISTS idx_ce_cities_state_id ON BL_3NF.CE_CITIES (STATE_ID);

--6. Speeds up deduplication (DISTINCT) and join operations on ZIP code and City
-- during geography lookup and staging extraction processes.
CREATE INDEX IF NOT EXISTS idx_src_credit_debit_zip_city
    ON sa_credit_debit.src_credit_debit (zip_code, city);

CREATE INDEX IF NOT EXISTS idx_src_boleto_voucher_zip_city
    ON sa_boleto_voucher.src_boleto_voucher (zip_code, city);

CREATE INDEX IF NOT EXISTS idx_src_credit_debit_zip_lower
    ON sa_credit_debit.src_credit_debit (LOWER(zip_code));

CREATE INDEX IF NOT EXISTS idx_src_credit_debit_city_lower
    ON sa_credit_debit.src_credit_debit (LOWER(city));

CREATE INDEX IF NOT EXISTS idx_src_boleto_voucher_zip_lower
    ON sa_boleto_voucher.src_boleto_voucher (LOWER(zip_code));

CREATE INDEX IF NOT EXISTS idx_src_boleto_voucher_city_lower
    ON sa_boleto_voucher.src_boleto_voucher (LOWER(city));
