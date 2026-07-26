CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_COUNTRIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
   FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_COUNTRIES() LOOP

        -- 1. UPDATE (SCD1): Update if any attribute has changed
        UPDATE BL_3NF.CE_COUNTRIES
        SET COUNTRY_NAME  = rec.country_name,
            SOURCE_SYSTEM = rec.source_system,
            SOURCE_ENTITY = rec.source_entity,
            UPDATE_DT     = CURRENT_TIMESTAMP
        WHERE LOWER(COUNTRY_SRC_ID) = LOWER(rec.country_src_id)
          AND (
                 COUNTRY_NAME  IS DISTINCT FROM rec.country_name
              OR SOURCE_SYSTEM IS DISTINCT FROM rec.source_system
              OR SOURCE_ENTITY IS DISTINCT FROM rec.source_entity
          );

        -- 2. INSERT: Insert new record if it does not exist
        IF NOT FOUND AND NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_COUNTRIES WHERE LOWER(COUNTRY_SRC_ID) = LOWER(rec.country_src_id)
        ) THEN
            INSERT INTO BL_3NF.CE_COUNTRIES (
                COUNTRY_ID, COUNTRY_SRC_ID, COUNTRY_NAME,
                SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_COUNTRY_ID'), rec.country_src_id, rec.country_name,
                rec.source_system, rec.source_entity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
            );
            v_rows := v_rows + 1;
        END IF;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_COUNTRIES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_COUNTRIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
