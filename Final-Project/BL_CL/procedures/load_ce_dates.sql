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
