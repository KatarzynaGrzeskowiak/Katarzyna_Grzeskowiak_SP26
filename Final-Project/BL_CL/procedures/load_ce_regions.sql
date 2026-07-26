CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_REGIONS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_REGIONS() LOOP

        -- 1. UPDATE (SCD1): Update existing record if any attribute has changed
        UPDATE BL_3NF.CE_REGIONS
        SET REGION_NAME   = rec.region_name,
            COUNTRY_ID    = rec.country_id,
            SOURCE_SYSTEM = rec.source_system,
            SOURCE_ENTITY = rec.source_entity,
            UPDATE_DT     = CURRENT_TIMESTAMP
        WHERE LOWER(REGION_SRC_ID) = LOWER(rec.region_src_id)
          AND (
                 REGION_NAME   IS DISTINCT FROM rec.region_name
              OR COUNTRY_ID    IS DISTINCT FROM rec.country_id
              OR SOURCE_SYSTEM IS DISTINCT FROM rec.source_system
              OR SOURCE_ENTITY IS DISTINCT FROM rec.source_entity
          );

        -- 2. INSERT: Insert new record if it does not exist in target
        IF NOT FOUND AND NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_REGIONS WHERE LOWER(REGION_SRC_ID) = LOWER(rec.region_src_id)
        ) THEN
            INSERT INTO BL_3NF.CE_REGIONS (
                REGION_ID, REGION_SRC_ID, REGION_NAME, COUNTRY_ID,
                SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_REGION_ID'), rec.region_src_id, rec.region_name, rec.country_id,
                rec.source_system, rec.source_entity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
            );
            v_rows := v_rows + 1;
        END IF;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_REGIONS', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_REGIONS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
