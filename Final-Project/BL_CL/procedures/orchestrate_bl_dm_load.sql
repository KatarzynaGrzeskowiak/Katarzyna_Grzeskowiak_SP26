CREATE OR REPLACE PROCEDURE BL_CL.PR_ORCHESTRATE_BL_DM_LOAD()
LANGUAGE plpgsql AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_end_time   TIMESTAMP;
BEGIN
    CALL BL_CL.PR_INSERT_LOG('PR_ORCHESTRATE_BL_DM_LOAD', 0, 'START: DM Layer Loading Process');

    -- 1. Ładowanie wymiarów (Order-independent or logical dependencies)
    RAISE NOTICE 'Loading DIM_TIME_DAY...';
    CALL BL_CL.PR_LOAD_DIM_TIME_DAY();

    RAISE NOTICE 'Loading DIM_PRODUCTS...';
    CALL BL_CL.PR_LOAD_DIM_PRODUCTS();

    RAISE NOTICE 'Loading DIM_PAYMENTS...';
    CALL BL_CL.PR_LOAD_DIM_PAYMENTS();

    RAISE NOTICE 'Loading DIM_GEOGRAPHIES...';
    CALL BL_CL.PR_LOAD_DIM_GEOGRAPHIES();

    RAISE NOTICE 'Loading DIM_SELLERS...';
    CALL BL_CL.PR_LOAD_DIM_SELLERS();

    RAISE NOTICE 'Loading DIM_CUSTOMERS_SCD...';
    CALL BL_CL.PR_LOAD_DIM_CUSTOMERS_SCD();

    -- 2. Ładowanie tabeli faktów (Wymaga wcześniejszego zasilenia wszystkich wymiarów)
    RAISE NOTICE 'Loading FCT_SALES_DD...';
    CALL BL_CL.PR_LOAD_DM_FCT_SALES_DD('2026-04-01'::DATE, '2026-05-01'::DATE);

    v_end_time := clock_timestamp();
    CALL BL_CL.PR_INSERT_LOG(
        'PR_ORCHESTRATE_BL_DM_LOAD',
        0,
        'SUCCESS: Entire DM Layer loaded successfully in ' ||
        ROUND(EXTRACT(EPOCH FROM (v_end_time - v_start_time))::numeric, 2) || ' seconds'
    );

EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_ORCHESTRATE_BL_DM_LOAD', 0, 'FATAL ERROR: ' || SQLERRM);
    RAISE NOTICE 'DM Load failed: %', SQLERRM;
    RAISE;
END;
$$;
