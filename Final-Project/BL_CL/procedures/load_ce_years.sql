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
