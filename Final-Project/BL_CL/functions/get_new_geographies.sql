CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_GEOGRAPHIES()
RETURNS TABLE (
    geography_src_id VARCHAR,
    zip_code VARCHAR,
    city_id INT,
    latitude NUMERIC,
    longitude NUMERIC,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH src_dedup AS (
        -- Fast deduplication at source level before joining
        SELECT DISTINCT ON (COALESCE(zip_code, 'n.a.'))
            COALESCE(zip_code, 'n.a.')::varchar AS zip_code,
            COALESCE(city, 'n.a.')::varchar AS city,
            dwh_source_system::varchar AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE zip_code IS NOT NULL

        UNION ALL

        SELECT DISTINCT ON (COALESCE(zip_code, 'n.a.'))
            COALESCE(zip_code, 'n.a.')::varchar AS zip_code,
            COALESCE(city, 'n.a.')::varchar AS city,
            dwh_source_system::varchar AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE zip_code IS NOT NULL
    ),
    final_src AS (
        -- Clean unique geography records across both sources
        SELECT DISTINCT ON (src.zip_code)
            src.zip_code,
            src.city,
            src.src_system,
            src.src_entity
        FROM src_dedup src
    )
    SELECT
        f.zip_code AS geography_src_id,
        f.zip_code AS zip_code,
        COALESCE(c.CITY_ID, -1)::integer AS city_id,
        0.0::numeric AS latitude,
        0.0::numeric AS longitude,
        f.src_system AS source_system,
        f.src_entity AS source_entity
    FROM final_src f
    LEFT JOIN BL_3NF.CE_CITIES c
           ON LOWER(c.CITY_SRC_ID) = LOWER(f.city);
END;
$$;
