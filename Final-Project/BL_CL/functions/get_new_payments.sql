CREATE OR REPLACE FUNCTION BL_CL.FN_GET_NEW_PAYMENTS()
RETURNS TABLE (
    payment_src_id    VARCHAR,
    payment_type_name VARCHAR,
    payment_type_desc VARCHAR,
    source_system     VARCHAR,
    source_entity     VARCHAR
) LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    WITH raw_payments AS (
        SELECT
            COALESCE(payment_type, 'n.a.') AS payment_type,
            dwh_source_system AS src_system,
            'sa_credit_debit.src_credit_debit'::varchar AS src_entity
        FROM sa_credit_debit.src_credit_debit

        UNION ALL

        SELECT
            COALESCE(payment_type, 'n.a.'),
            dwh_source_system,
            'sa_boleto_voucher.src_boleto_voucher'::varchar
        FROM sa_boleto_voucher.src_boleto_voucher
    ),
    dedup_payments AS (
        SELECT DISTINCT ON (src.payment_type)
            src.payment_type,
            src.src_system,
            src.src_entity
        FROM raw_payments src
        ORDER BY src.payment_type
    )
    SELECT
        src.payment_type::varchar AS payment_src_id,
        src.payment_type::varchar AS payment_type_name,
        (INITCAP(REPLACE(src.payment_type, '_', ' ')) || ' Payment')::varchar AS payment_type_desc,
        src.src_system::varchar AS source_system,
        src.src_entity::varchar AS source_entity
    FROM dedup_payments src;
END;
$$;
