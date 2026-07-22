-- ============================================================================
-- ETL SCRIPT: DM FACT TABLE LOADING WITH RANGE PARTITIONING & IDEMPOTENCY TESTS
-- Target Table: BL_DM.FCT_SALES_DD
-- ============================================================================

-- ============================================================================
-- 1. TARGET FACT TABLE CREATION (PARTITIONED BY EVENT_DT)
-- ============================================================================
CREATE TABLE IF NOT EXISTS BL_DM.FCT_SALES_DD
(
    SALES_SURR_ID        BIGINT        NOT NULL,
    EVENT_DT            DATE          NOT NULL,
    TIME_SURR_ID        BIGINT        NOT NULL,
    CUSTOMER_SURR_ID    BIGINT        NOT NULL,
    PRODUCT_SURR_ID     BIGINT        NOT NULL,
    SELLER_SURR_ID      BIGINT        NOT NULL,
    GEOGRAPHY_SURR_ID   BIGINT        NOT NULL,
    PAYMENT_SURR_ID     BIGINT        NOT NULL,
    ORDER_SRC_ID        VARCHAR(100)  NOT NULL,
    ORDER_ITEM_SRC_ID   VARCHAR(100)  NOT NULL,
    PRICE               DECIMAL(10,2),
    FREIGHT_VALUE       DECIMAL(10,2),
    PAYMENT_VALUE       DECIMAL(10,2),
    PRODUCT_COST        DECIMAL(10,2),
    SHIPPING_COST       DECIMAL(10,2),
    PAYMENT_INSTALLMENTS INT,
    REVIEW_SCORE        DECIMAL(3,2),
    QUANTITY            INT,
    INSERT_DT           TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UPDATE_DT           TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_FCT_SALES_DD PRIMARY KEY (SALES_SURR_ID, EVENT_DT)
) PARTITION BY RANGE (EVENT_DT);

-- Staging table used for partition exchange / rolling window loading
CREATE TABLE IF NOT EXISTS BL_CL.STG_FCT_SALES_DD_TEMP (
    LIKE BL_DM.FCT_SALES_DD INCLUDING ALL
);

-- ============================================================================
-- 2. PROCEDURE: ROLLING WINDOW FACT LOAD (DETACH / ATTACH PARTITION)
-- ============================================================================
CREATE OR REPLACE PROCEDURE BL_CL.PR_LOAD_DM_FCT_SALES_DD(
    p_start_date DATE,
    p_end_date   DATE
)
LANGUAGE plpgsql AS $$
DECLARE
    v_partition_name VARCHAR(100);
    v_rows INT := 0;
BEGIN
    -- Format dynamic partition name based on target year and month (e.g., fct_sales_2026_10)
    v_partition_name := 'fct_sales_' || to_char(p_start_date, 'YYYY_MM');

    -- Step 1: Clean staging temporary table for the current batch
    TRUNCATE TABLE BL_CL.STG_FCT_SALES_DD_TEMP;

    -- Step 2: Extract, join 3NF core entities, map surrogate keys, and load into staging
    -- Using DISTINCT ON to prevent Primary Key constraint violations from SCD duplicate matches
    INSERT INTO BL_CL.STG_FCT_SALES_DD_TEMP (
        SALES_SURR_ID, EVENT_DT, TIME_SURR_ID, CUSTOMER_SURR_ID, PRODUCT_SURR_ID,
        SELLER_SURR_ID, GEOGRAPHY_SURR_ID, PAYMENT_SURR_ID, ORDER_SRC_ID, ORDER_ITEM_SRC_ID,
        PRICE, FREIGHT_VALUE, PAYMENT_VALUE, PRODUCT_COST, SHIPPING_COST,
        PAYMENT_INSTALLMENTS, REVIEW_SCORE, QUANTITY, INSERT_DT, UPDATE_DT
    )
    SELECT DISTINCT ON (si.SALE_ITEM_ID, d.DATE_SRC_ID::DATE)
        si.SALE_ITEM_ID                          AS SALES_SURR_ID,
        d.DATE_SRC_ID::DATE                      AS EVENT_DT,
        COALESCE(dt.TIME_SURR_ID, -1)            AS TIME_SURR_ID,
        COALESCE(c.CUSTOMER_SURR_ID, -1)         AS CUSTOMER_SURR_ID,
        COALESCE(p.PRODUCT_SURR_ID, -1)          AS PRODUCT_SURR_ID,
        COALESCE(s.SELLER_SURR_ID, -1)           AS SELLER_SURR_ID,
        COALESCE(g.GEOGRAPHY_SURR_ID, -1)        AS GEOGRAPHY_SURR_ID,
        COALESCE(pay.PAYMENT_SURR_ID, -1)        AS PAYMENT_SURR_ID,
        COALESCE(sa.SALES_SRC_ID, 'n.a.')        AS ORDER_SRC_ID,
        COALESCE(si.SALE_ITEM_SRC_ID, 'n.a.')    AS ORDER_ITEM_SRC_ID,
        si.PRICE,
        si.FREIGHT_VALUE,
        sa.PAYMENT_VALUE,
        si.PRODUCT_COST,
        si.SHIPPING_COST,
        sa.PAYMENT_INSTALLMENTS,
        sa.REVIEW_SCORE,
        1                                        AS QUANTITY,
        CURRENT_TIMESTAMP,
        CURRENT_TIMESTAMP
    FROM BL_3NF.CE_SALE_ITEMS si
    JOIN BL_3NF.CE_SALES sa
        ON sa.SALES_ID = si.SALES_ID
    JOIN BL_3NF.CE_DATES d
        ON d.DATE_ID = sa.DATE_ID
    -- Map surrogate keys from Data Mart dimension tables
    LEFT JOIN BL_DM.DIM_TIME_DAY dt
        ON dt.EVENT_DT = d.DATE_SRC_ID::DATE
    LEFT JOIN BL_3NF.CE_CUSTOMERS_SCD cu_3nf
        ON cu_3nf.CUSTOMER_ID = sa.CUSTOMER_ID
    LEFT JOIN BL_DM.DIM_CUSTOMERS_SCD c
        ON c.CUSTOMER_SRC_ID = cu_3nf.CUSTOMER_SRC_ID
       AND d.DATE_SRC_ID::DATE BETWEEN c.START_DT AND c.END_DT
    LEFT JOIN BL_3NF.CE_PRODUCTS pr_3nf
        ON pr_3nf.PRODUCT_ID = si.PRODUCT_ID
    LEFT JOIN BL_DM.DIM_PRODUCTS p
        ON p.PRODUCT_SRC_ID = pr_3nf.PRODUCT_SRC_ID
    LEFT JOIN BL_3NF.CE_SELLERS sl_3nf
        ON sl_3nf.SELLER_ID = si.SELLER_ID
    LEFT JOIN BL_DM.DIM_SELLERS s
        ON s.SELLER_SRC_ID = sl_3nf.SELLER_SRC_ID
    LEFT JOIN BL_3NF.CE_PAYMENTS py_3nf
        ON py_3nf.PAYMENT_ID = sa.PAYMENT_ID
    LEFT JOIN BL_DM.DIM_PAYMENTS pay
        ON pay.PAYMENT_SRC_ID = py_3nf.PAYMENT_SRC_ID
    LEFT JOIN BL_DM.DIM_GEOGRAPHIES g
        ON g.GEOGRAPHY_SURR_ID = -1
    WHERE d.DATE_SRC_ID <> 'n.a.'
      AND d.DATE_SRC_ID::DATE >= p_start_date
      AND d.DATE_SRC_ID::DATE <  p_end_date
    ORDER BY si.SALE_ITEM_ID, d.DATE_SRC_ID::DATE, c.START_DT DESC NULLS LAST;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    -- Step 3: Dynamically create monthly partition table if it does not exist
    EXECUTE format(
        'CREATE TABLE IF NOT EXISTS BL_DM.%I PARTITION OF BL_DM.FCT_SALES_DD FOR VALUES FROM (%L) TO (%L);',
        v_partition_name, p_start_date, p_end_date
    );

    -- Step 4: Detach partition if currently attached to allow safe reload
    BEGIN
        EXECUTE format('ALTER TABLE BL_DM.FCT_SALES_DD DETACH PARTITION BL_DM.%I;', v_partition_name);
    EXCEPTION WHEN OTHERS THEN
        -- Safely ignore error if the partition was not previously attached
    END;

    -- Step 5: Truncate partition, load fresh staging data, and re-attach partition
    EXECUTE format('TRUNCATE TABLE BL_DM.%I;', v_partition_name);
    EXECUTE format('INSERT INTO BL_DM.%I SELECT * FROM BL_CL.STG_FCT_SALES_DD_TEMP;', v_partition_name);
    EXECUTE format('ALTER TABLE BL_DM.FCT_SALES_DD ATTACH PARTITION BL_DM.%I FOR VALUES FROM (%L) TO (%L);',
        v_partition_name, p_start_date, p_end_date);

    -- Step 6: Log successful execution with affected row count
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DM_FCT_SALES_DD', v_rows, 'SUCCESS: DM Fact Partition Loaded & Attached');
EXCEPTION WHEN OTHERS THEN
    CALL BL_CL.PR_INSERT_LOG('PR_LOAD_DM_FCT_SALES_DD', 0, 'FAILED: ' || SQLERRM);
    RAISE;
END;
$$;



-- ============================================================================
-- 3. DATA QUALITY & RECONCILIATION TEST FUNCTIONS
-- ============================================================================

-- Test 1: Duplicate check on target DM fact table
CREATE OR REPLACE FUNCTION BL_CL.FN_TEST_CHECK_DM_DUPLICATES()
RETURNS TABLE (
    order_src_id VARCHAR,
    order_item_src_id VARCHAR,
    duplicate_count BIGINT
)
LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT
        ORDER_SRC_ID,
        ORDER_ITEM_SRC_ID,
        COUNT(*) AS duplicate_count
    FROM BL_DM.FCT_SALES_DD
    GROUP BY ORDER_SRC_ID, ORDER_ITEM_SRC_ID
    HAVING COUNT(*) > 1;
END;
$$;

-- Test 2: Business key reconciliation (3NF vs DM)
CREATE OR REPLACE FUNCTION BL_CL.FN_TEST_RECONCILE_BUSINESS_KEYS()
RETURNS TABLE (
    missing_keys_count BIGINT
)
LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT COUNT(*) FROM (
        SELECT ORDER_SRC_ID, ORDER_ITEM_SRC_ID FROM BL_3NF.CE_SALES_TRANSACTIONS
        EXCEPT
        SELECT ORDER_SRC_ID, ORDER_ITEM_SRC_ID FROM BL_DM.FCT_SALES_DD
    ) missing;
END;
$$;
