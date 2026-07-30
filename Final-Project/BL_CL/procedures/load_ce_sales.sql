CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Sprzątamy tabelę tymczasową, jeśli została z poprzedniej sesji
    DROP TABLE IF EXISTS tmp_sales_to_insert;

    -- 2. Zapisujemy do pamięci tymczasowej TYLKO TE wiersze, których jeszcze nie ma w CE_SALES
    CREATE TEMP TABLE tmp_sales_to_insert ON COMMIT DROP AS
    SELECT
        src.out_sales_src_id,
        src.out_customer_id,
        src.out_payment_id,
        src.out_date_id,
        src.out_order_status,
        src.out_payment_value,
        src.out_payment_installments,
        src.out_review_score,
        src.out_source_system,
        src.out_source_entity
    FROM BL_CL.FN_GET_NEW_SALES() src
    WHERE NOT EXISTS (
        SELECT 1
        FROM BL_3NF.CE_SALES tgt
        WHERE tgt.SALES_SRC_ID = src.out_sales_src_id
    );

    -- 3. Dopiero dla odfiltrowanych wierszy pobieramy numery z sekwencji
    WITH inserted_rows AS (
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
        FROM tmp_sales_to_insert src
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 4. Sprzątamy tabelę tymczasową
    DROP TABLE IF EXISTS tmp_sales_to_insert;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    DROP TABLE IF EXISTS tmp_sales_to_insert;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
