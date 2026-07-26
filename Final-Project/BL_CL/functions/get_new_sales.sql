CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SALES()
RETURNS TABLE (
    out_sales_src_id         VARCHAR,
    out_customer_id          INT,
    out_payment_id           INT,
    out_date_id              INT,
    out_order_status         VARCHAR,
    out_payment_value        NUMERIC,
    out_payment_installments INT,
    out_review_score         INT,
    out_source_system        VARCHAR,
    out_source_entity        VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_sales AS (
        SELECT
            order_id::text               AS src_id,
            order_status::text           AS status,
            date::text                   AS trans_date,
            customer_id::text            AS cust_id,
            payment_type::text           AS pay_type,
            payment_installments::text   AS pay_inst,
            payment_value::text          AS pay_val,
            review_score::text           AS rev_score,
            dwh_source_system::text      AS sys_src,
            'sa_credit_debit.src_credit_debit'::varchar AS ent_src
        FROM sa_credit_debit.src_credit_debit
        WHERE order_id IS NOT NULL AND order_id <> ''

        UNION ALL

        SELECT
            order_id::text               AS src_id,
            order_status::text           AS status,
            date::text                   AS trans_date,
            customer_id::text            AS cust_id,
            payment_type::text           AS pay_type,
            payment_installments::text   AS pay_inst,
            payment_value::text          AS pay_val,
            review_score::text           AS rev_score,
            dwh_source_system::text      AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE order_id IS NOT NULL AND order_id <> ''
    ),
    dedup_sales AS (
        SELECT DISTINCT ON (sub.src_id)
            sub.src_id,
            sub.status,
            sub.trans_date,
            sub.cust_id,
            sub.pay_type,
            sub.pay_inst,
            sub.pay_val,
            sub.rev_score,
            sub.sys_src,
            sub.ent_src
        FROM raw_sales sub
        ORDER BY sub.src_id
    )
    SELECT
        sub.src_id::varchar                          AS out_sales_src_id,
        COALESCE(cu.CUSTOMER_ID, -1)::INT            AS out_customer_id,
        COALESCE(p.PAYMENT_ID, -1)::INT              AS out_payment_id,
        COALESCE(d.DATE_ID, -1)::INT                 AS out_date_id,
        COALESCE(sub.status, 'n.a.')::varchar        AS out_order_status,

        -- SAFE CAST FOR PAYMENT VALUE
        COALESCE(
            CASE
                WHEN sub.pay_val ~ '^-?[0-9]+(\.[0-9]+)?$' THEN sub.pay_val::NUMERIC(10,2)
                ELSE 0.00
            END, 0.00
        ) AS out_payment_value,

        -- SAFE CAST FOR INSTALLMENTS
        COALESCE(
            CASE
                WHEN sub.pay_inst ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ROUND(sub.pay_inst::NUMERIC)::INT
                ELSE 0
            END, 0
        ) AS out_payment_installments,

        -- SAFE CAST FOR REVIEW SCORE
        COALESCE(
            CASE
                WHEN sub.rev_score ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ROUND(sub.rev_score::NUMERIC)::INT
                ELSE 0
            END, 0
        ) AS out_review_score,

        sub.sys_src::varchar                         AS out_source_system,
        sub.ent_src::varchar                         AS out_source_entity
    FROM dedup_sales sub
    LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD cu
        ON cu.CUSTOMER_SRC_ID = sub.cust_id
       AND cu.IS_ACTIVE = 'Y'
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(PAYMENT_SRC_ID)) PAYMENT_SRC_ID, PAYMENT_ID
        FROM BL_3NF.CE_PAYMENTS
        ORDER BY LOWER(PAYMENT_SRC_ID), PAYMENT_ID
    ) p ON LOWER(p.PAYMENT_SRC_ID) = LOWER(COALESCE(sub.pay_type, 'n.a.'))
    LEFT JOIN (
        SELECT DISTINCT ON (DATE_SRC_ID) DATE_SRC_ID, DATE_ID
        FROM BL_3NF.CE_DATES
        ORDER BY DATE_SRC_ID, DATE_ID
    ) d ON d.DATE_SRC_ID = CASE
                               WHEN sub.trans_date IS NOT NULL AND sub.trans_date <> ''
                               THEN TO_CHAR(sub.trans_date::TIMESTAMP::DATE, 'YYYY-MM-DD')
                               ELSE NULL
                           END;
END;
$$;
