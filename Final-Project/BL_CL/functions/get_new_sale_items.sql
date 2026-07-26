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
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_sale_items AS (
        -- Source System 1 (Credit/Debit) - Does not capture product/shipping costs
        SELECT
            (order_id || '-' || order_item_id)::text AS src_item_id,
            order_id::text                           AS src_order_id,
            product_id::text                         AS src_prod_id,
            seller_id::text                          AS src_sell_id,
            price::text                              AS price_str,
            freight_value::text                      AS freight_str,
            NULL::text                               AS prod_cost_str,
            NULL::text                               AS ship_cost_str,
            dwh_source_system::text                  AS sys_src,
            'sa_credit_debit.src_credit_debit'::varchar AS ent_src
        FROM sa_credit_debit.src_credit_debit
        WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL

        UNION ALL

        -- Source System 2 (Boleto/Voucher) - Captures explicit cost metrics
        SELECT
            (order_id || '-' || order_item_id)::text AS src_item_id,
            order_id::text                           AS src_order_id,
            product_id::text                         AS src_prod_id,
            seller_id::text                          AS src_sell_id,
            price::text                              AS price_str,
            freight_value::text                      AS freight_str,
            product_cost::text                       AS prod_cost_str,
            shipping_cost::text                      AS ship_cost_str,
            dwh_source_system::text                  AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL
    ),
    dedup_sale_items AS (
        -- Deduplicate line items by composite natural key (order_id + order_item_id)
        SELECT DISTINCT ON (src.src_item_id)
            src.src_item_id,
            src.src_order_id,
            src.src_prod_id,
            src.src_sell_id,
            src.price_str,
            src.freight_str,
            src.prod_cost_str,
            src.ship_cost_str,
            src.sys_src,
            src.ent_src
        FROM raw_sale_items src
        ORDER BY src.src_item_id
    )
    SELECT
        src.src_item_id::varchar                      AS out_sale_item_src_id,
        COALESCE(s.SALES_ID, -1)::INT                 AS out_sales_id,
        COALESCE(p.PRODUCT_ID, -1)::INT               AS out_product_id,
        COALESCE(sl.SELLER_ID, -1)::INT               AS out_seller_id,

        -- Safe CAST for Price
        COALESCE(
            CASE
                WHEN REPLACE(src.price_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.price_str, ',', '.')::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_price,

        -- Safe CAST for Freight Value
        COALESCE(
            CASE
                WHEN REPLACE(src.freight_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.freight_str, ',', '.')::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_freight_value,

        /*
            Data Warehousing Semantics Note:
            Using NULL::NUMERIC instead of 0 for missing cost attributes in System 1.
            NULL represents "missing/unknown data" (System 1 does not capture cost),
            whereas 0 represents an explicit financial value (e.g., zero cost or free item).
            Preserving NULL prevents skewing aggregated metrics like AVG() or Profit.
        */
        CASE
            WHEN REPLACE(src.prod_cost_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
            THEN REPLACE(src.prod_cost_str, ',', '.')::NUMERIC(10,2)
            ELSE NULL
        END AS out_product_cost,

        CASE
            WHEN REPLACE(src.ship_cost_str, ',', '.') ~ '^-?[0-9]+(\.[0-9]+)?$'
            THEN REPLACE(src.ship_cost_str, ',', '.')::NUMERIC(10,2)
            ELSE NULL
        END AS out_shipping_cost,

        src.sys_src::varchar                          AS out_source_system,
        src.ent_src::varchar                          AS out_source_entity
    FROM dedup_sale_items src
    -- FK Resolution: Parent sales order table
    LEFT JOIN BL_3NF.CE_SALES s
        ON LOWER(s.SALES_SRC_ID) = LOWER(src.src_order_id)
    -- FK Resolution: Product dimension
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(PRODUCT_SRC_ID)) PRODUCT_SRC_ID, PRODUCT_ID
        FROM BL_3NF.CE_PRODUCTS
        ORDER BY LOWER(PRODUCT_SRC_ID), PRODUCT_ID
    ) p ON LOWER(p.PRODUCT_SRC_ID) = LOWER(COALESCE(src.src_prod_id, 'n.a.'))
    -- FK Resolution: Seller dimension
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(SELLER_SRC_ID)) SELLER_SRC_ID, SELLER_ID
        FROM BL_3NF.CE_SELLERS
        ORDER BY LOWER(SELLER_SRC_ID), SELLER_ID
    ) sl ON LOWER(sl.SELLER_SRC_ID) = LOWER(COALESCE(src.src_sell_id, 'n.a.'));
END;
$$;
