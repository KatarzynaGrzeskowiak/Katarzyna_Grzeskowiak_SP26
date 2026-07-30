CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SALES()
RETURNS TABLE (
    out_sales_src_id         VARCHAR,
    out_customer_id          INT,
    out_payment_id           INT,
    out_geography_id         INT,
    out_date_id              INT,
    out_order_status         VARCHAR,
    out_payment_value        NUMERIC,
    out_payment_installments INT,
    out_review_score         INT,
    out_source_system        VARCHAR,
    out_source_entity        VARCHAR
) LANGUAGE sql AS $$
    WITH raw_sales AS (
        -- Source 1: Credit & Debit
        SELECT
            order_id::varchar                             AS src_order_id,
            customer_id::varchar                          AS src_cust_id,
            payment_type::varchar                         AS src_pay_type,
            zip_code::varchar                             AS src_zip,
            date::varchar                                 AS trans_date,
            order_status::varchar                         AS src_order_status,
            payment_value::varchar                        AS pay_val_str,
            payment_installments::varchar                 AS pay_inst_str,
            review_score::varchar                         AS rev_score_str,
            dwh_source_system::varchar                    AS sys_src,
            'sa_credit_debit.src_credit_debit'::varchar  AS ent_src
        FROM sa_credit_debit.src_credit_debit
        WHERE order_id IS NOT NULL

        UNION ALL

        -- Source 2: Boleto & Voucher
        SELECT
            order_id::varchar                             AS src_order_id,
            customer_id::varchar                          AS src_cust_id,
            payment_type::varchar                         AS src_pay_type,
            zip_code::varchar                             AS src_zip,
            date::varchar                                 AS trans_date,
            order_status::varchar                         AS src_order_status,
            payment_value::varchar                        AS pay_val_str,
            payment_installments::varchar                 AS pay_inst_str,
            review_score::varchar                         AS rev_score_str,
            dwh_source_system::varchar                    AS sys_src,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS ent_src
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE order_id IS NOT NULL
    ),
    dedup_sales AS (
        SELECT DISTINCT ON (src_order_id) *
        FROM raw_sales
        ORDER BY src_order_id
    )
    SELECT
        src.src_order_id                  AS out_sales_src_id,
        COALESCE(c.CUSTOMER_ID, -1)::INT  AS out_customer_id,
        COALESCE(p.PAYMENT_ID, -1)::INT   AS out_payment_id,
        COALESCE(g.GEOGRAPHY_ID, -1)::INT AS out_geography_id,
        COALESCE(d.DATE_ID, -1)::INT       AS out_date_id,
        COALESCE(src.src_order_status, 'n.a.') AS out_order_status,

        -- Safe cast PAYMENT_VALUE
        COALESCE(
            CASE
                WHEN REPLACE(src.pay_val_str, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$'
                THEN REPLACE(src.pay_val_str, ',', '.')::NUMERIC
                ELSE 0.00
            END, 0.00
        ) AS out_payment_value,

        -- Safe cast PAYMENT_INSTALLMENTS
        COALESCE(
            CASE
                WHEN src.pay_inst_str ~ '^[0-9]+$'
                THEN src.pay_inst_str::INT
                ELSE 0
            END, 0
        ) AS out_payment_installments,

        -- Safe cast REVIEW_SCORE
        COALESCE(
            CASE
                WHEN src.rev_score_str ~ '^[0-9]+$'
                THEN src.rev_score_str::INT
                ELSE 0
            END, 0
        ) AS out_review_score,

        src.sys_src AS out_source_system,
        src.ent_src AS out_source_entity
    FROM dedup_sales src

    -- LEFT JOINs do wymiarów 3NF po ID biznesowych:
    LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD c
        ON c.CUSTOMER_SRC_ID = src.src_cust_id
       AND c.IS_ACTIVE = 'Y'

    LEFT JOIN BL_3NF.CE_PAYMENTS p
        ON p.PAYMENT_SRC_ID = src.src_pay_type

    LEFT JOIN BL_3NF.CE_GEOGRAPHIES g
        ON g.GEOGRAPHY_SRC_ID = src.src_zip

    -- Złączenie z CE_DATES (DD.MM.YYYY -> YYYY-MM-DD):
    LEFT JOIN BL_3NF.CE_DATES d
        ON d.DATE_SRC_ID = CASE
            WHEN src.trans_date ~ '^\d{2}\.\d{2}\.\d{4}'
            THEN TO_CHAR(TO_DATE(src.trans_date, 'DD.MM.YYYY'), 'YYYY-MM-DD')
            ELSE 'n.a.'
        END;
$$;
