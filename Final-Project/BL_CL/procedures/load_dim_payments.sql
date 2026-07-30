CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_PAYMENTS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- Use the native MERGE statement for set-based processing (available in PostgreSQL 15+)
    MERGE INTO BL_DM.DIM_PAYMENTS tgt
    USING (
        SELECT DISTINCT
            PAYMENT_SRC_ID    AS payment_src_id,
            PAYMENT_TYPE_NAME AS payment_type,
            PAYMENT_TYPE_DESC AS payment_type_desc
        FROM BL_3NF.CE_PAYMENTS
    ) src
    ON (tgt.PAYMENT_SRC_ID = src.payment_src_id)

    -- MATCHED clause: Update existing records if attributes changed (SCD Type 1)
    WHEN MATCHED AND (
           tgt.PAYMENT_TYPE      IS DISTINCT FROM src.payment_type
        OR tgt.PAYMENT_TYPE_DESC IS DISTINCT FROM src.payment_type_desc
    ) THEN
        UPDATE SET
            PAYMENT_TYPE      = src.payment_type,
            PAYMENT_TYPE_DESC = src.payment_type_desc

    -- NOT MATCHED clause: Insert brand new payment records into the dimension table
    WHEN NOT MATCHED THEN
        INSERT (
            PAYMENT_SURR_ID,
            PAYMENT_SRC_ID,
            PAYMENT_TYPE,
            PAYMENT_TYPE_DESC,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        )
        VALUES (
            NEXTVAL('BL_DM.SEQ_DIM_PAYMENTS'),
            src.payment_src_id,
            src.payment_type,
            src.payment_type_desc,
            'BL_3NF',
            'CE_PAYMENTS'
        );

    -- Capture the total number of affected rows (inserted or updated)
    GET DIAGNOSTICS v_rows = ROW_COUNT;

    -- Log successful execution with the affected rows count
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PAYMENTS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    -- Log error details if any exception occurs during the execution
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PAYMENTS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
