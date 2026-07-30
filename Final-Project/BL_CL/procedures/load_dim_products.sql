CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_PRODUCTS()
LANGUAGE plpgsql AS $$
DECLARE
    rec BL_CL.TYPE_DIM_PRODUCT_REC;
    v_rows INT := 0;
    v_query TEXT;
    v_cur REFCURSOR;
BEGIN
    v_query := '
        SELECT
            p.PRODUCT_SRC_ID,
            COALESCE(c.CATEGORY_NAME, ''n.a.'') AS category,
            COALESCE(sc.SUBCATEGORY_NAME, ''n.a.'') AS subcategory,
            p.PRODUCT_NAME_LENGTH,
            p.PRODUCT_DESCRIPTION_LENGTH,
            p.PRODUCT_WEIGHT_G,
            p.PRODUCT_HEIGHT_CM,
            p.PRODUCT_WIDTH_CM,
            p.PRODUCT_LENGTH_CM
        FROM BL_3NF.CE_PRODUCTS p
        LEFT JOIN BL_3NF.CE_SUBCATEGORIES sc ON p.SUBCATEGORY_ID = sc.SUBCATEGORY_ID
        LEFT JOIN BL_3NF.CE_CATEGORIES c ON sc.CATEGORY_ID = c.CATEGORY_ID
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_PRODUCTS target
            WHERE target.PRODUCT_SRC_ID = p.PRODUCT_SRC_ID
        )';

    OPEN v_cur FOR EXECUTE v_query;
    LOOP
        FETCH v_cur INTO rec;
        EXIT WHEN NOT FOUND;

        INSERT INTO BL_DM.DIM_PRODUCTS (
            PRODUCT_SURR_ID,
            PRODUCT_SRC_ID,
            NAME_LENGTH,
            DESCRIPTION_LENGTH,
            WEIGHT_G,
            HEIGHT_CM,
            WIDTH_CM,
            LENGTH_CM,
            CATEGORY_NAME,
            SUBCATEGORY,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        ) VALUES (
            NEXTVAL('BL_DM.SEQ_DIM_PRODUCTS'),
            rec.product_src_id,
            rec.name_length,
            rec.description_length,
            rec.weight_g,
            rec.height_cm,
            rec.width_cm,
            rec.length_cm,
            rec.category,
            rec.subcategory,
            'BL_3NF',
            'CE_PRODUCTS'
        );
        v_rows := v_rows + 1;
    END LOOP;
    CLOSE v_cur;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PRODUCTS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_PRODUCTS', 0, 'ERROR: ' || SQLERRM);
    COMMIT;
    RAISE;
END;
$$;
