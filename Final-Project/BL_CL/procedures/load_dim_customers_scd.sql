CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_CUSTOMERS_SCD()
LANGUAGE plpgsql AS $$
DECLARE
    v_updated_rows INT := 0;
    v_inserted_rows INT := 0;
BEGIN
    -- 1. ZAMKNIĘCIE starej wersji wymiaru, jeśli zmienił się status w 3NF
    UPDATE BL_DM.DIM_CUSTOMERS_SCD target
    SET
        END_DT = CURRENT_DATE - INTERVAL '1 day',
        IS_ACTIVE = 'N'
    FROM BL_3NF.CE_CUSTOMERS_SCD src
    WHERE target.CUSTOMER_SRC_ID = src.CUSTOMER_SRC_ID
      AND target.IS_ACTIVE = 'Y'
      AND src.IS_ACTIVE = 'Y' -- bierzemy tylko AKTUALNY rekord z 3NF
      AND (
          target.LOYALTY_STATUS <> COALESCE(src.LOYALTY_STATUS, 'N.A.') OR
          target.AGE_GROUP      <> COALESCE(src.AGE_GROUP, 'N.A.')
      );

    GET DIAGNOSTICS v_updated_rows = ROW_COUNT;

    -- 2. Czyszczenie tabeli tymczasowej z poprzedniej sesji (jeśli istniała)
    DROP TABLE IF EXISTS tmp_cust_to_insert;

    -- 3. Pobranie z 3NF TYLKO tych klientów, dla których musimy wstawić nowy rekord (BEZ NEXTVAL)
    CREATE TEMP TABLE tmp_cust_to_insert ON COMMIT DROP AS
    SELECT
        src.CUSTOMER_SRC_ID,
        COALESCE(src.AGE_GROUP, 'N.A.') AS age_group,
        COALESCE(src.LOYALTY_STATUS, 'N.A.') AS loyalty_status,
        CASE
            WHEN UPPER(src.GENDER) LIKE 'M%' THEN 'M'
            WHEN UPPER(src.GENDER) LIKE 'F%' THEN 'F'
            WHEN UPPER(src.GENDER) LIKE 'O%' THEN 'O'
            ELSE 'U'
        END AS gender,
        COALESCE(src.REGISTRATION_YEAR, 1900) AS registration_year
    FROM BL_3NF.CE_CUSTOMERS_SCD src
    WHERE src.IS_ACTIVE = 'Y'
      AND NOT EXISTS (
          SELECT 1
          FROM BL_DM.DIM_CUSTOMERS_SCD target
          WHERE target.CUSTOMER_SRC_ID = src.CUSTOMER_SRC_ID
            AND target.IS_ACTIVE = 'Y'
      );

    -- 4. WSTAWIANIE - pobieramy NEXTVAL tylko dla odfiltrowanych wierszy!
    INSERT INTO BL_DM.DIM_CUSTOMERS_SCD (
        CUSTOMER_SURR_ID,
        CUSTOMER_SRC_ID,
        AGE_GROUP,
        LOYALTY_STATUS,
        GENDER,
        REGISTRATION_YEAR,
        START_DT,
        END_DT,
        IS_ACTIVE,
        SOURCE_SYSTEM,
        SOURCE_ENTITY
    )
    SELECT
        NEXTVAL('BL_DM.SEQ_DIM_CUSTOMERS'),
        tmp.CUSTOMER_SRC_ID,
        tmp.age_group,
        tmp.loyalty_status,
        tmp.gender,
        tmp.registration_year,
        CURRENT_DATE,
        DATE '9999-12-31',
        'Y',
        'BL_3NF',
        'CE_CUSTOMERS_SCD'
    FROM tmp_cust_to_insert tmp;

    GET DIAGNOSTICS v_inserted_rows = ROW_COUNT;

    -- 5. Usunięcie tabeli tymczasowej
    DROP TABLE IF EXISTS tmp_cust_to_insert;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_CUSTOMERS_SCD', v_updated_rows + v_inserted_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    DROP TABLE IF EXISTS tmp_cust_to_insert;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_CUSTOMERS_SCD', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
