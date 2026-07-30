CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_SELLERS()
RETURNS TABLE (
    seller_src_id          VARCHAR,
    city_id                INT,
    seller_rating          NUMERIC,
    seller_category        VARCHAR,
    seller_tier            VARCHAR,
    seller_registration_dt DATE,
    seller_rating_count    INT,
    source_system          VARCHAR,
    source_entity          VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_sellers AS (
        SELECT
            seller_id,
            rating,
            seller_category,
            city AS city_name,
            CAST(NULL AS varchar) AS seller_tier,
            seller_registration_date::text AS seller_registration_date,
            seller_rating_count::text AS seller_rating_count,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit
        WHERE seller_id IS NOT NULL AND seller_id <> ''

        UNION ALL

        SELECT
            seller_id,
            rating,
            seller_category,
            seller_city AS city_name,
            seller_tier,
            CAST(NULL AS text) AS seller_registration_date,
            CAST(NULL AS text) AS seller_rating_count,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
        WHERE seller_id IS NOT NULL AND seller_id <> ''
    ),
    dedup_sellers AS (
        SELECT DISTINCT ON (src.seller_id)
            src.seller_id::varchar AS seller_id,
            src.rating,
            src.seller_category,
            src.city_name,
            src.seller_tier,
            src.seller_registration_date,
            src.seller_rating_count,
            src.src_system,
            src.src_entity
        FROM raw_sellers src
        ORDER BY src.seller_id
    )
    SELECT
        src.seller_id::varchar AS seller_src_id,
        COALESCE(ci.CITY_ID, -1)::integer AS city_id,
        CASE
            WHEN src.rating ~ '^-?[0-9]+([.,][0-9]+)?$' THEN REPLACE(src.rating, ',', '.')::NUMERIC(5,2)
            ELSE 0.00
        END AS seller_rating,
        COALESCE(src.seller_category, 'n.a.')::varchar AS seller_category,
        COALESCE(src.seller_tier, 'n.a.')::varchar AS seller_tier,
        CASE
            WHEN src.seller_registration_date IS NOT NULL AND src.seller_registration_date <> ''
            THEN src.seller_registration_date::TIMESTAMP::date
            ELSE DATE '1900-01-01'
        END AS seller_registration_dt,
        CASE
            WHEN src.seller_rating_count ~ '^[0-9]+$' THEN src.seller_rating_count::integer
            ELSE 0
        END AS seller_rating_count,
        src.src_system::varchar AS source_system,
        src.src_entity::varchar AS source_entity
    FROM dedup_sellers src
    LEFT JOIN (
        SELECT DISTINCT ON (LOWER(CITY_SRC_ID)) CITY_SRC_ID, CITY_ID
        FROM BL_3NF.CE_CITIES
        ORDER BY LOWER(CITY_SRC_ID), CITY_ID
    ) ci ON LOWER(ci.CITY_SRC_ID) = LOWER(COALESCE(src.city_name, 'n.a.'));
END;
$$;
