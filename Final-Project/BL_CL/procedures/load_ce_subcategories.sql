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
