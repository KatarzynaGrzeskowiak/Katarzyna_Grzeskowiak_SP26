CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_SELLERS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Update existing sellers if attributes changed
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SELLERS()
    )
    UPDATE BL_3NF.CE_SELLERS tgt
    SET CITY_ID                = src.city_id,
        SELLER_RATING          = src.seller_rating,
        SELLER_CATEGORY        = src.seller_category,
        SELLER_TIER            = src.seller_tier,
        SELLER_REGISTRATION_DT = src.seller_registration_dt,
        SELLER_RATING_COUNT    = src.seller_rating_count,
        SOURCE_SYSTEM          = src.source_system,
        SOURCE_ENTITY          = src.source_entity,
        UPDATE_DT              = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.SELLER_SRC_ID) = LOWER(src.seller_src_id)
      AND (
             tgt.CITY_ID                IS DISTINCT FROM src.city_id
          OR tgt.SELLER_RATING          IS DISTINCT FROM src.seller_rating
          OR tgt.SELLER_CATEGORY        IS DISTINCT FROM src.seller_category
          OR tgt.SELLER_TIER            IS DISTINCT FROM src.seller_tier
          OR tgt.SELLER_REGISTRATION_DT IS DISTINCT FROM src.seller_registration_dt
          OR tgt.SELLER_RATING_COUNT    IS DISTINCT FROM src.seller_rating_count
          OR tgt.SOURCE_SYSTEM          IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY          IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Insert brand new sellers
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_SELLERS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_SELLERS (
            SELLER_ID,
            SELLER_SRC_ID,
            CITY_ID,
            SELLER_RATING,
            SELLER_CATEGORY,
            SELLER_TIER,
            SELLER_REGISTRATION_DT,
            SELLER_RATING_COUNT,
            SOURCE_SYSTEM,
            SOURCE_ENTITY,
            INSERT_DT,
            UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_SELLER_ID'),
            src.seller_src_id,
            src.city_id,
            src.seller_rating,
            src.seller_category,
            src.seller_tier,
            src.seller_registration_dt,
            src.seller_rating_count,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_SELLERS tgt
            WHERE LOWER(tgt.SELLER_SRC_ID) = LOWER(src.seller_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Execution logging
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SELLERS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_SELLERS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
