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
