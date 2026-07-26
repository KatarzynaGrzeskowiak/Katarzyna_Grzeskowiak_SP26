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
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (src.customer_id)
        src.customer_id AS customer_src_id,
        COALESCE(src.unique_id, 'n.a.')::varchar AS customer_unique_src_id,
        COALESCE(g.GEOGRAPHY_ID, -1)::integer AS geography_id,
        COALESCE(src.age_group, 'n.a.')::varchar AS age_group,
        COALESCE(src.loyalty_status, 'n.a.')::varchar AS loyalty_status,
        COALESCE(src.gender, 'n.a.')::varchar AS gender,
        COALESCE(src.customer_type, 'n.a.')::varchar AS customer_type,
        COALESCE(src.preferred_contact, 'n.a.')::varchar AS preferred_contact,
        COALESCE(src.registration_year, -1)::INT AS registration_year,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT customer_id, unique_id, zip_code, age_group, loyalty_status,
               CAST(NULL AS TEXT) AS gender, customer_type, preferred_contact, CAST(NULL AS INTEGER) AS registration_year,
               dwh_source_system AS src_system, 'sa_credit_debit.src_credit_debit' AS src_entity
        FROM sa_credit_debit.src_credit_debit
        UNION ALL
        SELECT customer_id, unique_id, zip_code, age_group, loyalty_status,
               gender, CAST(NULL AS TEXT) AS customer_type, CAST(NULL AS TEXT) AS preferred_contact, registration_year,
               dwh_source_system, 'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN (
        SELECT DISTINCT ON (GEOGRAPHY_SRC_ID) GEOGRAPHY_SRC_ID, GEOGRAPHY_ID FROM BL_3NF.CE_GEOGRAPHIES ORDER BY GEOGRAPHY_SRC_ID, GEOGRAPHY_ID
    ) g ON LOWER(g.GEOGRAPHY_SRC_ID) = LOWER(COALESCE(src.zip_code, 'n.a.'))
    WHERE src.customer_id IS NOT NULL
    ORDER BY src.customer_id;
END;
$$;
