CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_GEOGRAPHIES()
LANGUAGE plpgsql AS $$
DECLARE
    rec RECORD;
    v_rows INT := 0;
    cur_geo CURSOR FOR
        SELECT
            g.ZIP_CODE,
            COALESCE(ci.CITY_NAME, 'n.a.') AS city,
            COALESCE(st.STATE_NAME, 'n.a.') AS state,
            COALESCE(reg.REGION_NAME, 'n.a.') AS region,
            COALESCE(cnt.COUNTRY_NAME, 'n.a.') AS country,
            g.LATITUDE,
            g.LONGITUDE
        FROM BL_3NF.CE_GEOGRAPHIES g
        LEFT JOIN BL_3NF.CE_CITIES ci ON g.CITY_ID = ci.CITY_ID
        LEFT JOIN BL_3NF.CE_STATES st ON ci.STATE_ID = st.STATE_ID
        LEFT JOIN BL_3NF.CE_REGIONS reg ON st.REGION_ID = reg.REGION_ID
        LEFT JOIN BL_3NF.CE_COUNTRIES cnt ON reg.COUNTRY_ID = cnt.COUNTRY_ID
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_GEOGRAPHIES target
            WHERE target.ZIP_CODE = g.ZIP_CODE
        );
BEGIN
    FOR rec IN cur_geo LOOP
        INSERT INTO BL_DM.DIM_GEOGRAPHIES (
            GEOGRAPHY_SURR_ID, ZIP_CODE, CITY, STATE, REGION, COUNTRY, LATITUDE, LONGITUDE, SOURCE_SYSTEM, SOURCE_ENTITY
        ) VALUES (
            NEXTVAL('BL_DM.SEQ_DIM_GEOGRAPHIES'), rec.zip_code, rec.city, rec.state, rec.region, rec.country, rec.latitude, rec.longitude, 'BL_3NF', 'CE_GEOGRAPHIES'
        );
        v_rows := v_rows + 1;
    END LOOP;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_GEOGRAPHIES', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_GEOGRAPHIES', 0, 'ERROR: ' || SQLERRM);
    COMMIT;
    RAISE;
END;
$$;
