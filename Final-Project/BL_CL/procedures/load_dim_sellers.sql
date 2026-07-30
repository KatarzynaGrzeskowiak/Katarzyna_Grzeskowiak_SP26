CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_SELLERS()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
BEGIN
    FOR rec IN
        SELECT
            s.seller_src_id,
            COALESCE(s.seller_rating, 0)                          AS rating,
            COALESCE(s.seller_category, 'N.A.')                   AS seller_category,
            COALESCE(s.seller_tier, 'N.A.')                       AS seller_tier,
            COALESCE(s.seller_registration_dt, DATE '1990-01-01') AS seller_registration_date,
            COALESCE(ci.city_name, 'N.A.')                        AS seller_city,
            COALESCE(st.state_name, 'N.A.')                       AS seller_state,
            COALESCE(r.region_name, 'N.A.')                       AS seller_region
        FROM BL_3NF.CE_SELLERS s
        LEFT JOIN BL_3NF.CE_CITIES ci  ON s.city_id = ci.city_id
        LEFT JOIN BL_3NF.CE_STATES st  ON ci.state_id = st.state_id
        LEFT JOIN BL_3NF.CE_REGIONS r  ON st.region_id = r.region_id
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_SELLERS target
            WHERE target.SELLER_SRC_ID = s.seller_src_id
        )
    LOOP
        INSERT INTO BL_DM.DIM_SELLERS (
            SELLER_SRC_ID,
            RATING,
            SELLER_CATEGORY,
            SELLER_CITY,
            SELLER_STATE,
            SELLER_TIER,
            SELLER_REGISTRATION_DATE,
            SELLER_REGION,
            SOURCE_SYSTEM,
            SOURCE_ENTITY
        ) VALUES (
            rec.seller_src_id,
            rec.rating,
            rec.seller_category,
            rec.seller_city,
            rec.seller_state,
            rec.seller_tier,
            rec.seller_registration_date,
            rec.seller_region,
            'BL_3NF',
            'CE_SELLERS'
        );

        v_rows := v_rows + 1;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_SELLERS', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_SELLERS', 0, 'ERROR: ' || SQLERRM);
    RAISE;
END;
$$;
