CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SALE_ITEMS()
RETURNS TABLE (
    out_sale_item_src_id VARCHAR,
    out_sales_id         INT,
    out_product_id       INT,
    out_seller_id        INT,
    out_price            NUMERIC,
    out_freight_value    NUMERIC,
    out_product_cost     NUMERIC,
    out_shipping_cost    NUMERIC,
    out_source_system    VARCHAR,
    out_source_entity    VARCHAR
) LANGUAGE sql AS $$
    WITH raw_sale_items AS (
        SELECT (order_id || '-' || order_item_id)::varchar AS src_item_id,
               order_id::varchar AS src_order_id,
               product_id::varchar AS src_prod_id,
               seller_id::varchar AS src_sell_id,
               price::varchar AS price_str,
               freight_value::varchar AS freight_str,
               NULL::varchar AS prod_cost_str,
               NULL::varchar AS ship_cost_str,
               dwh_source_system::varchar AS sys_src,
               'sa_credit_debit.src_credit_debit'::varchar AS ent_src
        FROM sa_credit_debit.src_credit_debit
        WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL

        UNION ALL

        SELECT (order_id || '-' || order_item_id)::varchar AS src_item_id,
               order_id::varchar AS src_order_id,
               product_id::varchar AS src_prod_id,
               seller_id::varchar AS src_sell_id,
               price::varchar AS price_str,
               freight_value::varchar AS freight_str,
               product_cost::varchar AS prod_cost_str,
               shipping_cost::varchar AS ship_cost_str,
               dwh_source_system::varchar AS sys_src,
               'sa_boleto_voucher.src_boleto_voucher'::varchar AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL
    ),
    dedup_sale_items AS (
        SELECT DISTINCT ON (src_item_id) * FROM raw_sale_items ORDER BY src_item_id
    )
    SELECT
        src.src_item_id AS out_sale_item_src_id,
        COALESCE(s.SALES_ID, -1)::INT AS out_sales_id,
        COALESCE(p.PRODUCT_ID, -1)::INT AS out_product_id,
        COALESCE(sl.SELLER_ID, -1)::INT AS out_seller_id,

        -- Bezpieczne rzutowanie PRICE
        COALESCE(
            CASE
                WHEN REPLACE(src.price_str, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.price_str, ',', '.')::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_price,

        -- Bezpieczne rzutowanie FREIGHT_VALUE
        COALESCE(
            CASE
                WHEN REPLACE(src.freight_str, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.freight_str, ',', '.')::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_freight_value,

        -- Bezpieczne rzutowanie PRODUCT_COST
        CASE
            WHEN REPLACE(src.prod_cost_str, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$'
            THEN REPLACE(src.prod_cost_str, ',', '.')::NUMERIC(10,2)
            ELSE NULL
        END AS out_product_cost,

        -- Bezpieczne rzutowanie SHIPPING_COST
        CASE
            WHEN REPLACE(src.ship_cost_str, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$'
            THEN REPLACE(src.ship_cost_str, ',', '.')::NUMERIC(10,2)
            ELSE NULL
        END AS out_shipping_cost,

        src.sys_src AS out_source_system,
        src.ent_src AS out_source_entity
    FROM dedup_sale_items src
    -- ZABEZPIECZONE ZŁĄCZENIA 1-DO-1 (DISTINCT ON eliminuje mnożenie wierszy):
    LEFT JOIN (
        SELECT DISTINCT ON (SALES_SRC_ID) SALES_ID, SALES_SRC_ID
        FROM BL_3NF.CE_SALES
    ) s ON s.SALES_SRC_ID = src.src_order_id
    LEFT JOIN (
        SELECT DISTINCT ON (PRODUCT_SRC_ID) PRODUCT_ID, PRODUCT_SRC_ID
        FROM BL_3NF.CE_PRODUCTS
    ) p ON p.PRODUCT_SRC_ID = src.src_prod_id
    LEFT JOIN (
        SELECT DISTINCT ON (SELLER_SRC_ID) SELLER_ID, SELLER_SRC_ID
        FROM BL_3NF.CE_SELLERS
    ) sl ON sl.SELLER_SRC_ID = src.src_sell_id;
$$;
