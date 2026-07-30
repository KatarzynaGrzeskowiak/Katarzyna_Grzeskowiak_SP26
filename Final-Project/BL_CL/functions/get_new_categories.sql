CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_CATEGORIES()
RETURNS TABLE (
    category_src_id VARCHAR,
    category_name   VARCHAR,
    source_system   VARCHAR,
    source_entity   VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH combined_src AS (
        SELECT
            category,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE category IS NOT NULL

        UNION ALL

        SELECT
            category,
            dwh_source_system AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE category IS NOT NULL
    )
    SELECT DISTINCT ON (COALESCE(src.category, 'n.a.'))
        COALESCE(src.category, 'n.a.')::varchar AS category_src_id,
        COALESCE(src.category, 'n.a.')::varchar AS category_name,
        src.src_system::varchar                 AS source_system,
        src.src_entity::varchar                 AS source_entity
    FROM combined_src src;
END;
$$;
