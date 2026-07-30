CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_STATES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN SELECT * FROM BL_CL.FN_GET_NEW_STATES() LOOP

        -- 1. UPDATE (SCD1): Update existing record if any attribute has changed
        UPDATE BL_3NF.CE_STATES
        SET STATE_NAME    = rec.state_name,
            REGION_ID     = rec.region_id,
            SOURCE_SYSTEM = rec.source_system,
            SOURCE_ENTITY = rec.source_entity,
            UPDATE_DT     = CURRENT_TIMESTAMP
        WHERE LOWER(STATE_SRC_ID) = LOWER(rec.state_src_id)
          AND (
                 STATE_NAME    IS DISTINCT FROM rec.state_name
              OR REGION_ID     IS DISTINCT FROM rec.region_id
              OR SOURCE_SYSTEM IS DISTINCT FROM rec.source_system
              OR SOURCE_ENTITY IS DISTINCT FROM rec.source_entity
          );

        -- 2. INSERT: Insert new record if it does not exist in target
        IF NOT FOUND AND NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_STATES WHERE LOWER(STATE_SRC_ID) = LOWER(rec.state_src_id)
        ) THEN
            INSERT INTO BL_3NF.CE_STATES (
                STATE_ID, STATE_SRC_ID, STATE_NAME, REGION_ID,
                SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
            )
            VALUES (
                NEXTVAL('BL_3NF.SEQ_STATE_ID'), rec.state_src_id, rec.state_name, rec.region_id,
                rec.source_system, rec.source_entity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
            );
            v_rows := v_rows + 1;
        END IF;

    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_STATES', v_rows, 'SUCCESS');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_STATES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
