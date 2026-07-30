CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_YEARS()
RETURNS TABLE (
    year_src_id   VARCHAR,
    year_num      INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        src.year_val::VARCHAR                          AS year_src_id,
        src.year_val::INT                              AS year_num,
        'sa_credit_debit+sa_boleto_voucher'::VARCHAR   AS source_system,
        'src_credit_debit+src_boleto_voucher'::VARCHAR AS source_entity
    FROM (
        -- Explicitly cast date to TIMESTAMP before EXTRACT
        SELECT DISTINCT EXTRACT(YEAR FROM date::TIMESTAMP)::INT AS year_val
        FROM sa_credit_debit.src_credit_debit
        WHERE date IS NOT NULL AND date <> ''

        UNION

        SELECT DISTINCT EXTRACT(YEAR FROM date::TIMESTAMP)::INT AS year_val
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE date IS NOT NULL AND date <> ''
    ) src;
END;
$$;
