CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_CITIES()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Perform bulk UPDATE for existing records where attributes changed (SCD1)
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_CITIES()
    )
    UPDATE BL_3NF.CE_CITIES tgt
    SET CITY_NAME     = src.city_name,
        STATE_ID      = src.state_id,
        SOURCE_SYSTEM = src.source_system,
        SOURCE_ENTITY = src.source_entity,
        UPDATE_DT     = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.CITY_SRC_ID) = LOWER(src.city_src_id)
      AND (
             tgt.CITY_NAME     IS DISTINCT FROM src.city_name
          OR tgt.STATE_ID      IS DISTINCT FROM src.state_id
          OR tgt.SOURCE_SYSTEM IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY IS DISTINCT FROM src.source_entity
      );

    -- 2. Perform bulk INSERT for new records that do not exist in target
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_CITIES()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_CITIES (
            CITY_ID, CITY_SRC_ID, CITY_NAME, STATE_ID,
            SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_CITY_ID'),
            src.city_src_id,
            src.city_name,
            src.state_id,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_CITIES tgt
            WHERE LOWER(tgt.CITY_SRC_ID) = LOWER(src.city_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Log execution
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CITIES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_CITIES', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
