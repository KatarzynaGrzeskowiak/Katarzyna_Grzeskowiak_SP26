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
