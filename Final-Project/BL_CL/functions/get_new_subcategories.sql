CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SUBCATEGORIES()
RETURNS TABLE (
    subcategory_src_id VARCHAR,
    subcategory_name   VARCHAR,
    category_id        INT,
    source_system      VARCHAR,
    source_entity      VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH combined_src AS (
        SELECT
            subcategory,
            category,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE subcategory IS NOT NULL

        UNION ALL

        SELECT
            subcategory,
            category,
            dwh_source_system AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE subcategory IS NOT NULL
    ),
    dedup_src AS (
        SELECT DISTINCT ON (COALESCE(src.subcategory, 'n.a.'))
            COALESCE(src.subcategory, 'n.a.')::varchar AS subcategory_src_id,
            COALESCE(src.subcategory, 'n.a.')::varchar AS subcategory_name,
            COALESCE(src.category, 'n.a.')::varchar    AS category_src_id,
            src.src_system::varchar                    AS source_system,
            src.src_entity::varchar                    AS source_entity
        FROM combined_src src
    )
    SELECT
        d.subcategory_src_id,
        d.subcategory_name,
        COALESCE(c.CATEGORY_ID, -1)::integer AS category_id,
        d.source_system,
        d.source_entity
    FROM dedup_src d
    LEFT JOIN BL_3NF.CE_CATEGORIES c
           ON LOWER(c.CATEGORY_SRC_ID) = LOWER(d.category_src_id);
END;
$$;
