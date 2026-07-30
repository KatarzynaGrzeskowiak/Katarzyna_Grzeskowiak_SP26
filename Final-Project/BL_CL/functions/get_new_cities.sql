CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_CITIES()
RETURNS TABLE (
    city_src_id VARCHAR,
    city_name VARCHAR,
    state_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.city, 'n.a.')::varchar AS city_src_id,
        COALESCE(src.city, 'n.a.')::varchar AS city_name,
        COALESCE(st.STATE_ID, -1)::integer AS state_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            city,
            state,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            city,
            state,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_STATES st ON LOWER(st.STATE_SRC_ID) = LOWER(COALESCE(src.state, 'n.a.'));
END;
$$;
