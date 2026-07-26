CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CUSTOMERS_SCD()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
    v_is_active_exists BOOLEAN;
BEGIN
    -- Loop through deduplicated staging customer records
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_CUSTOMERS() LOOP

        -- Check if active record with different loyalty_status exists
        SELECT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CUSTOMERS_SCD
            WHERE CUSTOMER_SRC_ID = rec.customer_src_id
              AND IS_ACTIVE = 'Y'
              AND LOYALTY_STATUS <> rec.loyalty_status
        ) INTO v_is_active_exists;

        -- If change in loyalty status is detected, expire the old active row
        IF v_is_active_exists THEN
            UPDATE BL_3NF.CE_CUSTOMERS_SCD
            SET END_DT = CURRENT_DATE - 1,
                IS_ACTIVE = 'N'
            WHERE CUSTOMER_SRC_ID = rec.customer_src_id
              AND IS_ACTIVE = 'Y';
        END IF;

        -- Insert if the customer is entirely new OR we just expired the previous loyalty version
        IF NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CUSTOMERS_SCD
            WHERE CUSTOMER_SRC_ID = rec.customer_src_id AND IS_ACTIVE = 'Y'
        ) THEN
            INSERT INTO BL_3NF.CE_CUSTOMERS_SCD (
                CUSTOMER_ID, CUSTOMER_SRC_ID, CUSTOMER_UNIQUE_SRC_ID, GEOGRAPHY_ID, AGE_GROUP, LOYALTY_STATUS,
                GENDER, CUSTOMER_TYPE, PREFERRED_CONTACT, REGISTRATION_YEAR,
                START_DT, END_DT, IS_ACTIVE, SOURCE_SYSTEM, SOURCE_ENTITY
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_CUSTOMER_ID'), rec.customer_src_id, rec.customer_unique_src_id, rec.geography_id, rec.age_group, rec.loyalty_status,
                rec.gender, rec.customer_type, rec.preferred_contact, rec.registration_year,
                CURRENT_DATE, DATE '9999-12-31', 'Y', rec.source_system, rec.source_entity
            );
            v_rows := v_rows + 1;
        END IF;

    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CUSTOMERS_SCD', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CUSTOMERS_SCD', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
