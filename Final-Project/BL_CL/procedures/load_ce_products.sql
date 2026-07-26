CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_CE_PRODUCTS()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    -- 1. Bulk UPDATE (SCD1): Aktualizacja istniejących produktów
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_PRODUCTS()
    )
    UPDATE BL_3NF.CE_PRODUCTS tgt
    SET SUBCATEGORY_ID             = src.subcategory_id,
        PRODUCT_NAME_LENGTH        = src.product_name_length,
        PRODUCT_DESCRIPTION_LENGTH = src.product_description_length,
        PRODUCT_WEIGHT_G           = src.product_weight_g,
        PRODUCT_HEIGHT_CM          = src.product_height_cm,
        PRODUCT_WIDTH_CM           = src.product_width_cm,
        PRODUCT_LENGTH_CM          = src.product_length_cm,
        SOURCE_SYSTEM              = src.source_system,
        SOURCE_ENTITY              = src.source_entity,
        UPDATE_DT                  = CURRENT_TIMESTAMP
    FROM src_data src
    WHERE LOWER(tgt.PRODUCT_SRC_ID) = LOWER(src.product_src_id)
      AND (
             tgt.SUBCATEGORY_ID             IS DISTINCT FROM src.subcategory_id
          OR tgt.PRODUCT_NAME_LENGTH        IS DISTINCT FROM src.product_name_length
          OR tgt.PRODUCT_DESCRIPTION_LENGTH IS DISTINCT FROM src.product_description_length
          OR tgt.PRODUCT_WEIGHT_G           IS DISTINCT FROM src.product_weight_g
          OR tgt.PRODUCT_HEIGHT_CM          IS DISTINCT FROM src.product_height_cm
          OR tgt.PRODUCT_WIDTH_CM           IS DISTINCT FROM src.product_width_cm
          OR tgt.PRODUCT_LENGTH_CM          IS DISTINCT FROM src.product_length_cm
          OR tgt.SOURCE_SYSTEM              IS DISTINCT FROM src.source_system
          OR tgt.SOURCE_ENTITY              IS DISTINCT FROM src.source_entity
      );

    -- 2. Bulk INSERT: Wstawianie nowych produktów
    WITH src_data AS (
        SELECT * FROM BL_CL.FN_GET_NEW_PRODUCTS()
    ),
    inserted_rows AS (
        INSERT INTO BL_3NF.CE_PRODUCTS (
            PRODUCT_ID, PRODUCT_SRC_ID, SUBCATEGORY_ID,
            PRODUCT_NAME_LENGTH, PRODUCT_DESCRIPTION_LENGTH,
            PRODUCT_WEIGHT_G, PRODUCT_HEIGHT_CM, PRODUCT_WIDTH_CM, PRODUCT_LENGTH_CM,
            SOURCE_SYSTEM, SOURCE_ENTITY, INSERT_DT, UPDATE_DT
        )
        SELECT
            NEXTVAL('BL_3NF.SEQ_PRODUCT_ID'),
            src.product_src_id,
            src.subcategory_id,
            src.product_name_length,
            src.product_description_length,
            src.product_weight_g,
            src.product_height_cm,
            src.product_width_cm,
            src.product_length_cm,
            src.source_system,
            src.source_entity,
            CURRENT_TIMESTAMP,
            CURRENT_TIMESTAMP
        FROM src_data src
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_3NF.CE_PRODUCTS tgt
            WHERE LOWER(tgt.PRODUCT_SRC_ID) = LOWER(src.product_src_id)
        )
        RETURNING 1
    )
    SELECT COUNT(*) INTO v_rows FROM inserted_rows;

    -- 3. Logowanie
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_PRODUCTS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_CE_PRODUCTS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
