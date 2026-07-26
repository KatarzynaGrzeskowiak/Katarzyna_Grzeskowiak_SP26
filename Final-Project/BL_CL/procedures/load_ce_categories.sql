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
