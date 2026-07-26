CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_PRODUCTS()
RETURNS TABLE (
    product_src_id             VARCHAR,
    subcategory_id             INT,
    product_name_length        INT,
    product_description_length INT,
    product_weight_g           NUMERIC,
    product_height_cm          NUMERIC,
    product_width_cm           NUMERIC,
    product_length_cm          NUMERIC,
    source_system              VARCHAR,
    source_entity              VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    WITH combined_src AS (
        SELECT
            product_id::varchar                             AS product_id,
            subcategory::varchar                            AS subcategory,
            name_length::numeric::integer                   AS name_length,         -- Rzutowanie przez numeric
            description_length::numeric::integer            AS description_length,  -- Rzutowanie przez numeric
            weight_g::numeric                               AS weight_g,
            height_cm::numeric                              AS height_cm,
            width_cm::numeric                               AS width_cm,
            length_cm::numeric                              AS length_cm,
            dwh_source_system::varchar                     AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar    AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE product_id IS NOT NULL

        UNION ALL

        SELECT
            product_id::varchar                             AS product_id,
            subcategory::varchar                            AS subcategory,
            name_length::numeric::integer                   AS name_length,         -- Rzutowanie przez numeric
            description_length::numeric::integer            AS description_length,  -- Rzutowanie przez numeric
            weight_g::numeric                               AS weight_g,
            height_cm::numeric                              AS height_cm,
            width_cm::numeric                               AS width_cm,
            length_cm::numeric                              AS length_cm,
            dwh_source_system::varchar                     AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE product_id IS NOT NULL
    ),
    dedup_src AS (
        SELECT DISTINCT ON (src.product_id)
            src.product_id                                  AS product_src_id,
            COALESCE(src.subcategory, 'n.a.')::varchar      AS subcategory_src_id,
            COALESCE(src.name_length, 0)::integer           AS product_name_length,
            COALESCE(src.description_length, 0)::integer    AS product_description_length,
            COALESCE(src.weight_g, 0.0)::numeric            AS product_weight_g,
            COALESCE(src.height_cm, 0.0)::numeric           AS product_height_cm,
            COALESCE(src.width_cm, 0.0)::numeric            AS product_width_cm,
            COALESCE(src.length_cm, 0.0)::numeric           AS product_length_cm,
            src.src_system                                  AS source_system,
            src.src_entity                                  AS source_entity
        FROM combined_src src
        ORDER BY src.product_id
    )
    SELECT
        d.product_src_id::varchar,
        COALESCE(sc.SUBCATEGORY_ID, -1)::integer            AS subcategory_id,
        d.product_name_length::integer,
        d.product_description_length::integer,
        d.product_weight_g::numeric,
        d.product_height_cm::numeric,
        d.product_width_cm::numeric,
        d.product_length_cm::numeric,
        d.source_system::varchar,
        d.source_entity::varchar
    FROM dedup_src d
    LEFT JOIN BL_3NF.CE_SUBCATEGORIES sc
           ON LOWER(sc.SUBCATEGORY_SRC_ID) = LOWER(d.subcategory_src_id);
END;
$$;
