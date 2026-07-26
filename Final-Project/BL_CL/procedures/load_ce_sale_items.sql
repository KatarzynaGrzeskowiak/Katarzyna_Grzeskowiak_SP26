CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SALE_ITEMS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- Perform high-performance set-based bulk insert
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SALE_ITEMS()
    ),
    inserted_rows AS (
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
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_SALE_ITEMS tgt
            WHERE LOWER(tgt.SALE_ITEM_SRC_ID) = LOWER(src.out_sale_item_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- Execution logging
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALE_ITEMS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SALE_ITEMS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
