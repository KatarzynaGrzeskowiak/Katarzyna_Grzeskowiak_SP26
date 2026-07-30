CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DIM_TIME_DAY()
LANGUAGE plpgsql AS $$
DECLARE
    v_rows INT := 0;
    v_cursor REFCURSOR;
    v_sql TEXT;
    v_rec RECORD;
BEGIN
    v_sql := '
        SELECT
            TO_CHAR(FULL_DATE_DT, ''YYYYMMDD'')::INT AS time_surr_id,
            FULL_DATE_DT AS event_dt,
            EXTRACT(YEAR FROM FULL_DATE_DT)::INT AS year,
            EXTRACT(MONTH FROM FULL_DATE_DT)::INT AS month,
            EXTRACT(QUARTER FROM FULL_DATE_DT)::INT AS quarter,
            TRIM(DAY_OF_WEEK)::VARCHAR AS day_of_week,
            WEEK_OF_YEAR AS week_of_year
        FROM BL_3NF.CE_DATES d
        WHERE NOT EXISTS (
            SELECT 1 FROM BL_DM.DIM_TIME_DAY target
            WHERE target.TIME_SURR_ID = TO_CHAR(d.FULL_DATE_DT, ''YYYYMMDD'')::INT
        )';

    OPEN v_cursor FOR EXECUTE v_sql;
    LOOP
        FETCH v_cursor INTO v_rec;
        EXIT WHEN NOT FOUND;

        INSERT INTO BL_DM.DIM_TIME_DAY (
            TIME_SURR_ID, EVENT_DT, YEAR, MONTH, QUARTER, DAY_OF_WEEK, WEEK_OF_YEAR
        ) VALUES (
            v_rec.time_surr_id, v_rec.event_dt, v_rec.year, v_rec.month, v_rec.quarter, v_rec.day_of_week, v_rec.week_of_year
        );
        v_rows := v_rows + 1;
    END LOOP;
    CLOSE v_cursor;

    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_TIME_DAY', v_rows, 'SUCCESS');

EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DIM_TIME_DAY', 0, 'ERROR: ' || SQLERRM);
    COMMIT;
    RAISE;
END;
$$;
