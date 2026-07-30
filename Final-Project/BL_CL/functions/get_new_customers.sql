CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_CUSTOMERS()
RETURNS TABLE (
    customer_src_id VARCHAR,
    customer_unique_src_id VARCHAR,
    geography_id INT,
    age_group VARCHAR,
    loyalty_status VARCHAR,
    gender VARCHAR,
    customer_type VARCHAR,
    preferred_contact VARCHAR,
    registration_year INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE sql AS $$
    WITH unia_staging AS (
        SELECT
            LOWER(TRIM(s.unique_id))::varchar AS unique_id,
            s.zip_code::varchar AS zip_code,
            s.age_group::varchar AS age_group,
            s.loyalty_status::varchar AS loyalty_status,
            CAST(NULL AS VARCHAR) AS gender,
            s.customer_type::varchar AS customer_type,
            s.preferred_contact::varchar AS preferred_contact,
            CAST(NULL AS INTEGER) AS registration_year,
            s.dwh_source_system::varchar AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit s
        WHERE s.unique_id IS NOT NULL AND TRIM(s.unique_id) <> ''

        UNION ALL

        SELECT
            LOWER(TRIM(b.unique_id))::varchar AS unique_id,
            b.zip_code::varchar AS zip_code,
            b.age_group::varchar AS age_group,
            b.loyalty_status::varchar AS loyalty_status,
            b.gender::varchar AS gender,
            CAST(NULL AS VARCHAR) AS customer_type,
            CAST(NULL AS VARCHAR) AS preferred_contact,
            b.registration_year::integer AS registration_year,
            b.dwh_source_system::varchar AS src_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar AS src_entity
        FROM sa_boleto_voucher.src_boleto_voucher b
        WHERE b.unique_id IS NOT NULL AND TRIM(b.unique_id) <> ''
    ),
    -- Agregujemy dane tak, aby z całego stagingu został TYLKO 1 REKORD na unique_id
    dedup AS (
        SELECT
            src.unique_id,
            MAX(COALESCE(src.zip_code, 'n.a.'))::varchar AS zip_code,
            MAX(COALESCE(src.age_group, 'n.a.'))::varchar AS age_group,
            MAX(COALESCE(src.loyalty_status, 'n.a.'))::varchar AS loyalty_status,
            MAX(COALESCE(src.gender, 'n.a.'))::varchar AS gender,
            MAX(COALESCE(src.customer_type, 'n.a.'))::varchar AS customer_type,
            MAX(COALESCE(src.preferred_contact, 'n.a.'))::varchar AS preferred_contact,
            MAX(COALESCE(src.registration_year, -1))::integer AS registration_year,
            MAX(src.src_system)::varchar AS src_system,
            MAX(src.src_entity)::varchar AS src_entity
        FROM unia_staging src
        GROUP BY src.unique_id
    )
    SELECT
        d.unique_id AS customer_src_id,
        d.unique_id AS customer_unique_src_id,
        COALESCE(g.GEOGRAPHY_ID, -1)::integer AS geography_id,
        d.age_group,
        d.loyalty_status,
        d.gender,
        d.customer_type,
        d.preferred_contact,
        d.registration_year,
        d.src_system AS source_system,
        d.src_entity AS source_entity
    FROM dedup d
    LEFT JOIN BL_3NF.CE_GEOGRAPHIES g
           ON LOWER(TRIM(g.GEOGRAPHY_SRC_ID)) = LOWER(TRIM(d.zip_code));
$$;
