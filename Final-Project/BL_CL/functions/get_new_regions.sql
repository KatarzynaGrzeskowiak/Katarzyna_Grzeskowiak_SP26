CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_REGIONS()
RETURNS TABLE (
    region_src_id VARCHAR,
    region_name VARCHAR,
    country_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.region, 'n.a.')::varchar AS region_src_id,
        COALESCE(src.region, 'n.a.')::varchar AS region_name,
        COALESCE(c.COUNTRY_ID, -1)::integer AS country_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            region,
            country,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            region,
            country,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_COUNTRIES c ON LOWER(c.COUNTRY_SRC_ID) = LOWER(COALESCE(src.country, 'n.a.'));
END;
$$;
