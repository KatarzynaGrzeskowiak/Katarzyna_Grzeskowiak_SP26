CREATE OR REPLACE PROCEDURE sa_credit_debit.p_load_staging_data2()
LANGUAGE plpgsql
AS $$
DECLARE
    v_procedure_name CONSTANT VARCHAR(100) := 'sa_credit_debit.p_load_staging_data2';
    v_rows_affected  INTEGER := 0;
    v_total_rows     INTEGER := 0;
BEGIN
    -- Log Start
    INSERT INTO BL_CL.LOG_TABLE (procedure_name, rows_affected, log_message, log_datetime)
    VALUES (v_procedure_name, 0, 'Started Staging Layer data load', NOW());

    ------------------------------------------------------------
    -- KROK 0: Czyszczenie Stagingu (TRUNCATE) przed zasileniem!
    ------------------------------------------------------------
    EXECUTE 'TRUNCATE TABLE sa_credit_debit.src_credit_debit';
    EXECUTE 'TRUNCATE TABLE sa_boleto_voucher.src_boleto_voucher';

    ------------------------------------------------------------
    -- 1. Load data for Source System 1: Credit / Debit
    ------------------------------------------------------------
    INSERT INTO sa_credit_debit.src_credit_debit (
        order_id, order_item_id, date, year, month, quarter,
        day_of_week, week_of_year, "timestamp",
        zip_code, city, state, latitude, longitude, region, country,
        product_id, subcategory, category,
        name_length, description_length, weight_g, height_cm, width_cm, length_cm,
        customer_id, unique_id, age_group, loyalty_status, order_status,
        seller_id, rating, seller_category,
        price, freight_value, payment_type, payment_installments, payment_value,
        review_score, customer_type, preferred_contact,
        seller_registration_date, seller_rating_count, seller_region
    )
    SELECT
        order_id, order_item_id, date, year, month, quarter,
        day_of_week, week_of_year, "timestamp",
        zip_code, city, state, latitude, longitude, region, country,
        product_id, subcategory, category,
        name_length, description_length, weight_g, height_cm, width_cm, length_cm,
        customer_id, unique_id, age_group, loyalty_status, order_status,
        seller_id, rating, seller_category,
        price, freight_value, payment_type, payment_installments, payment_value,
        review_score, customer_type, preferred_contact,
        seller_registration_date, seller_rating_count, seller_region
    FROM sa_credit_debit.ext_credit_debit ext
    WHERE order_id IS NOT NULL AND order_id <> '';

    GET DIAGNOSTICS v_rows_affected = ROW_COUNT;
    v_total_rows := v_total_rows + v_rows_affected;

    INSERT INTO BL_CL.LOG_TABLE (procedure_name, rows_affected, log_message, log_datetime)
    VALUES (v_procedure_name, v_rows_affected, 'Source System 1 (Credit/Debit) loaded successfully', NOW());


    ------------------------------------------------------------
    -- 2. Load data for Source System 2: Boleto / Voucher
    ------------------------------------------------------------
    INSERT INTO sa_boleto_voucher.src_boleto_voucher (
        order_id, order_item_id, date, year, month, quarter,
        day_of_week, week_of_year, "timestamp",
        zip_code, city, state, latitude, longitude, region, country,
        product_id, subcategory, category,
        name_length, description_length, weight_g, height_cm, width_cm, length_cm,
        customer_id, unique_id, age_group, loyalty_status, order_status,
        seller_id, rating, seller_category,
        price, freight_value, product_cost, shipping_cost,
        payment_type, payment_installments, payment_value,
        review_score, gender, registration_year,
        seller_city, seller_state, seller_tier
    )
    SELECT
        order_id, order_item_id, date, year, month, quarter,
        day_of_week, week_of_year, "timestamp",
        zip_code, city, state, latitude, longitude, region, country,
        product_id, subcategory, category,
        name_length, description_length, weight_g, height_cm, width_cm, length_cm,
        customer_id, unique_id, age_group, loyalty_status, order_status,
        seller_id, rating, seller_category,
        price, freight_value, product_cost, shipping_cost,
        payment_type, payment_installments, payment_value,
        review_score, gender, registration_year,
        seller_city, seller_state, seller_tier
    FROM sa_boleto_voucher.ext_boleto_voucher ext
    WHERE order_id IS NOT NULL AND order_id <> '';

    GET DIAGNOSTICS v_rows_affected = ROW_COUNT;
    v_total_rows := v_total_rows + v_rows_affected;

    INSERT INTO BL_CL.LOG_TABLE (procedure_name, rows_affected, log_message, log_datetime)
    VALUES (v_procedure_name, v_rows_affected, 'Source System 2 (Boleto/Voucher) loaded successfully', NOW());

    -- Log completion
    INSERT INTO BL_CL.LOG_TABLE (procedure_name, rows_affected, log_message, log_datetime)
    VALUES (v_procedure_name, v_total_rows, 'Staging Layer load process completed successfully', NOW());

EXCEPTION
    WHEN OTHERS THEN
        INSERT INTO BL_CL.LOG_TABLE (procedure_name, rows_affected, log_message, log_datetime)
        VALUES (v_procedure_name, 0, 'ERROR: ' || SQLERRM, NOW());

        RAISE EXCEPTION 'Error occurred during Staging Layer load: %', SQLERRM;
END;
$$;
