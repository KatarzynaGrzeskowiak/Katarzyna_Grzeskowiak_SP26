CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALE_ITEMS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Czyszczenie tabeli tymczasowej z poprzedniej sesji (jeśli istniała)
    DROP TABLE IF EXISTS tmp_sale_items_to_insert;

    -- 2. Pobranie z funkcji TYLKO tych pozycji, których jeszcze nie ma w CE_SALE_ITEMS
    CREATE TEMP TABLE tmp_sale_items_to_insert ON COMMIT DROP AS
    SELECT
        src.out_sale_item_src_id,
        src.out_sales_id,
        src.out_product_id,
        src.out_seller_id,
        src.out_price,
        src.out_freight_value,
        src.out_product_cost,
        src.out_shipping_cost,
        src.out_source_system,
        src.out_source_entity
    FROM BL_CL.FN_GET_NEW_SALE_ITEMS() src
    WHERE NOT EXISTS (
        SELECT 1
        FROM BL_3NF.CE_SALE_ITEMS tgt
        WHERE tgt.SALE_ITEM_SRC_ID = src.out_sale_item_src_id
    );

    -- 3. Pobranie sekwencji NEXTVAL tylko dla odfiltrowanych wierszy
    WITH inserted_rows AS (
        INSERT INTO BL_3NF.CE_SALE_ITEMS (
            SALE_ITEM_ID,
            SALE_ITEM_SRC_ID,
            SALES_ID,
            PRODUCT_ID,
            SELLER_ID,
            PRICE,
            FREIGHT_VALUE,
            PRODUCT_COST,
            SHIPPING_COST,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_SALE_ITEM_ID'),
            src.out_sale_item_src_id,
            src.out_sales_id,
            src.out_product_id,
            src.out_seller_id,
            src.out_price,
            src.out_freight_value,
            src.out_product_cost,
            src.out_shipping_cost,
            src.out_source_system,
            src.out_source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM tmp_sale_items_to_insert src
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 4. Jawne zwolnienie tabeli tymczasowej
    DROP TABLE IF EXISTS tmp_sale_items_to_insert;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALE_ITEMS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    DROP TABLE IF EXISTS tmp_sale_items_to_insert;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALE_ITEMS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
