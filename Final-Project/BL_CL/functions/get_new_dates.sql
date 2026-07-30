CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_DATES()
RETURNS TABLE (
    date_src_id   VARCHAR,
    full_date_dt  DATE,
    day_of_week   VARCHAR,
    week_of_year  INT,
    month_id      INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_dates AS (
        SELECT date::TIMESTAMP AS raw_dt
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT date::TIMESTAMP AS raw_dt
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ),
    transformed_dates AS (
        SELECT DISTINCT
            raw_dt::date::varchar                                                           AS d_src_id,
            raw_dt::date                                                                    AS full_date,
            TRIM(TO_CHAR(raw_dt, 'Day'))::varchar                                           AS day_name,
            EXTRACT(WEEK FROM raw_dt)::integer                                              AS week_num,
            (EXTRACT(YEAR FROM raw_dt)::varchar || '-' || LPAD(EXTRACT(MONTH FROM raw_dt)::varchar, 2, '0'))::varchar AS month_src_id
        FROM raw_dates
    )
    SELECT
        src.d_src_id::varchar                          AS date_src_id,
        src.full_date::date                            AS full_date_dt,
        src.day_name::varchar                          AS day_of_week,
        src.week_num::integer                          AS week_of_year,
        COALESCE(m.MONTH_ID, -1)::integer              AS month_id,
        'sa_credit_debit+sa_boleto_voucher'::varchar   AS source_system,
        'src_credit_debit+src_boleto_voucher'::varchar AS source_entity
    FROM transformed_dates src
    LEFT JOIN BL_3NF.CE_MONTHS m ON m.MONTH_SRC_ID = src.month_src_id;
END;
$$;
