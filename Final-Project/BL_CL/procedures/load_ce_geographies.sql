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
