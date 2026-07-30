CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_QUARTERS()
RETURNS TABLE (
    quarter_src_id VARCHAR,
    quarter_num    INT,
    year_id        INT,
    source_system  VARCHAR,
    source_entity  VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH raw_dates AS (
        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT
            EXTRACT(YEAR FROM date::TIMESTAMP)::INT    AS year_val,
            EXTRACT(QUARTER FROM date::TIMESTAMP)::INT AS quarter_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ),
    dedup_quarters AS (
        SELECT DISTINCT
            (year_val::varchar || '-Q' || quarter_val::varchar)::varchar AS q_src_id,
            quarter_val::integer                                         AS q_num,
            year_val::varchar                                            AS year_src_id
        FROM raw_dates
    )
    SELECT
        src.q_src_id::varchar                          AS quarter_src_id,
        src.q_num::integer                             AS quarter_num,
        COALESCE(y.YEAR_ID, -1)::integer               AS year_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar   AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM dedup_quarters src
    LEFT JOIN BL_3NF.CE_YEARS y ON y.YEAR_SRC_ID = src.year_src_id;
END;
$$;
