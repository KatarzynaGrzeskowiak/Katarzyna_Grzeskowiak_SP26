CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_COUNTRIES()
RETURNS TABLE (
    country_src_id VARCHAR,
    country_name VARCHAR,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        src.clean_country::varchar AS country_src_id,
        src.clean_country::varchar AS country_name,
        -- Connecting if country exists in both
        STRING_AGG(DISTINCT src.src_system, ' + ')::varchar AS source_system,
        STRING_AGG(DISTINCT src.src_entity, ' + ')::varchar AS source_entity
    FROM (
        SELECT
            COALESCE(country, 'n.a.') AS clean_country,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit' AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        SELECT
            COALESCE(country, 'n.a.') AS clean_country,
            dwh_source_system AS src_system,
            'sa_boleto_voucher.src_boleto_voucher' AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    GROUP BY src.clean_country;
END;
$$;
