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
