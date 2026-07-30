CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_STATES()
RETURNS TABLE (
    state_src_id VARCHAR,
    state_name VARCHAR,
    region_id INT,
    source_system VARCHAR,
    source_entity VARCHAR
) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT
        COALESCE(src.state, 'n.a.')::varchar AS state_src_id,
        COALESCE(src.state, 'n.a.')::varchar AS state_name,
        COALESCE(r.REGION_ID, -1)::integer AS region_id,
        src.src_system::varchar,
        src.src_entity::varchar
    FROM (
        SELECT
            state,
            region,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION

        SELECT
            state,
            region,
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ) src
    LEFT JOIN BL_3NF.CE_REGIONS r ON LOWER(r.REGION_SRC_ID) = LOWER(COALESCE(src.region, 'n.a.'));
END;
$$;
