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
