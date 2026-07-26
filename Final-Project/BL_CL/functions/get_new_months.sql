CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_MONTHS()
RETURNS TABLE (
    month_src_id  VARCHAR,
    month_num     INT,
    quarter_id    INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH raw_dates AS (
        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(MONTH FROM date::TIMESTAMP)::INT   AS month_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(MONTH FROM date::TIMESTAMP)::INT   AS month_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ),
    dedup_months AS (
        SELECT DISTINCT
            (year_val::varchar || '-' || LPAD(month_val::varchar, 2, '0'))::varchar AS m_src_id,
            month_val::integer                                                      AS m_num,
            (year_val::varchar || '-Q' || quarter_val::varchar)::varchar            AS q_src_id
        FROM raw_dates
    )
    SELECT
        src.m_src_id::varchar                          AS month_src_id,
        src.m_num::integer                             AS month_num,
        COALESCE(q.QUARTER_ID, -1)::integer            AS quarter_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar   AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM dedup_months src
    LEFT JOIN BL_3NF.CE_QUARTERS q ON q.QUARTER_SRC_ID = src.q_src_id;
END;
$$;
