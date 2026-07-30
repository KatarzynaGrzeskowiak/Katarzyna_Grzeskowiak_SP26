CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CUSTOMERS_SCD()
LANGUAGE plpgsql AS $$
DECLARE
    v_updated_rows INT := 0;
    v_inserted_rows INT := 0;
BEGIN
    -- 1. Tworzymy fizycznie zdeduplikowaną tabelę tymczasową (bezwzględnie 1 wiersz na customer_unique_src_id)
    CREATE TEMP TABLE tmp_new_customers ON COMMIT DROP AS
    SELECT DISTINCT ON (customer_unique_src_id)
        customer_src_id,
        customer_unique_src_id,
        geography_id,
        age_group,
        loyalty_status,
        gender,
        customer_type,
        preferred_contact,
        registration_year,
        source_system,
        source_entity
    FROM BL_CL.FN_GET_NEW_CUSTOMERS();

    -- Indeks na tabeli temp dla maksymalnej wydajności i pewności złączeń
    CREATE INDEX idx_tmp_cust_id ON tmp_new_customers(customer_unique_src_id);

    -- 2. KROK UPDATE: Wygaszamy (IS_ACTIVE = 'N') aktywne rekordy, jeśli w stagingu zmieniły się dane
    WITH updated AS (
        UPDATE BL_3NF.CE_CUSTOMERS_SCD target
        SET END_DT = CURRENT_DATE - 1,
            IS_ACTIVE = 'N'
        FROM tmp_new_customers src
        WHERE target.CUSTOMER_UNIQUE_SRC_ID = src.customer_unique_src_id
          AND target.IS_ACTIVE = 'Y'
          AND (
              COALESCE(target.LOYALTY_STATUS, '') <> COALESCE(src.loyalty_status, '') OR
              COALESCE(target.AGE_GROUP, '')      <> COALESCE(src.age_group, '') OR
              COALESCE(target.GEOGRAPHY_ID, -1)   <> COALESCE(src.geography_id, -1)
          )
        RETURNING target.CUSTOMER_UNIQUE_SRC_ID
    )
    SELECT COUNT(*) INTO v_updated_rows FROM updated;

    -- 3. KROK INSERT: Wstawiamy nowe rekordy ('Y') TYLKO dla tych klientów, którzy NIE MAJĄ w tej chwili aktywnego rekordu 'Y'
    WITH new_rows AS (
        INSERT INTO BL_3NF.CE_CUSTOMERS_SCD (
            CUSTOMER_ID, CUSTOMER_SRC_ID, CUSTOMER_UNIQUE_SRC_ID, GEOGRAPHY_ID, AGE_GROUP, LOYALTY_STATUS,
            GENDER, CUSTOMER_TYPE, PREFERRED_CONTACT, REGISTRATION_YEAR,
            START_DT, END_DT, IS_ACTIVE, SOURCE_SYSTEM, SOURCE_ENTITY
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_CUSTOMER_ID'),
            src.customer_src_id,
            src.customer_unique_src_id,
            src.geography_id,
            src.age_group,
            src.loyalty_status,
            src.gender,
            src.customer_type,
            src.preferred_contact,
            src.registration_year,
            CURRENT_DATE,
            DATE '9999-12-31',
            'Y',
            src.source_system,
            src.source_entity
        FROM tmp_new_customers src
        WHERE NOT EXISTS (
            SELECT 1
            FROM BL_3NF.CE_CUSTOMERS_SCD target
            WHERE target.CUSTOMER_UNIQUE_SRC_ID = src.customer_unique_src_id
              AND target.IS_ACTIVE = 'Y'
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_inserted_rows FROM new_rows;

    CALL BL_CL.PR_INSERT_LOG(
        'PR_LOAD_CE_CUSTOMERS_SCD',
        v_inserted_rows,
        'SUCCESS (Updated/Expired: ' || v_updated_rows || ', Inserted: ' || v_inserted_rows || ')'
    );

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CUSTOMERS_SCD', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
