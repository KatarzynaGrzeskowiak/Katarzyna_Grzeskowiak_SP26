-- ============================================================
--
-- Purpose:
--   Creates and populates the DIM_DATES dimension.
--
-- Description:
--   DIM_DATES is a static dimension that is generated once
--   and is independent from the source systems. It provides
--   calendar attributes required for analytical reporting.
--
-- ============================================================

-- =====================================================================
-- STEP 0. SCHEMA
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS BL_DM;

---------------------------------------------------------------
-- STEP 1. Create table (only once)
---------------------------------------------------------------

CREATE TABLE IF NOT EXISTS BL_DM.DIM_DATES
(
    -----------------------------------------------------------
    -- Keys
    -----------------------------------------------------------

    DATE_SURR_ID      INT PRIMARY KEY,
    DATE_SRC_ID       DATE NOT NULL UNIQUE,

    -----------------------------------------------------------
    -- Calendar attributes
    -----------------------------------------------------------

    CALENDAR_YEAR         SMALLINT NOT NULL,
    CALENDAR_QUARTER      SMALLINT NOT NULL,
    CALENDAR_MONTH        SMALLINT NOT NULL,

    MONTH_NAME            VARCHAR(15) NOT NULL,

    WEEK_OF_YEAR          SMALLINT NOT NULL,

    DAY_OF_MONTH          SMALLINT NOT NULL,
    DAY_OF_WEEK           SMALLINT NOT NULL,

    DAY_NAME              VARCHAR(15) NOT NULL,

    IS_WEEKEND            CHAR(1) NOT NULL,
    IS_WEEKDAY            CHAR(1) NOT NULL,

    QUARTER_LABEL         VARCHAR(8) NOT NULL,
    MONTH_YEAR_LABEL      VARCHAR(10) NOT NULL,

    -----------------------------------------------------------
    -- Audit columns
    -----------------------------------------------------------

    INSERT_DT             TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UPDATE_DT             TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);


---------------------------------------------------------------
-- STEP 2. Configure calendar period
---------------------------------------------------------------

WITH PARAMETERS AS
(
  SELECT
    DATE '2024-01-01' AS START_DATE,
    DATE '2026-12-31' AS END_DATE
),

---------------------------------------------------------------
-- Generate one record for every calendar day
---------------------------------------------------------------

DATE_SERIES AS
(
  SELECT
      GENERATE_SERIES
      (
          (SELECT START_DATE FROM PARAMETERS),
          (SELECT END_DATE FROM PARAMETERS),
          INTERVAL '1 day'
      )::DATE AS CALENDAR_DATE
)

---------------------------------------------------------------
-- Populate dimension
---------------------------------------------------------------

INSERT INTO BL_DM.DIM_DATES
(
    DATE_SURR_ID,
    DATE_SRC_ID,

    CALENDAR_YEAR,
    CALENDAR_QUARTER,
    CALENDAR_MONTH,

    MONTH_NAME,

    WEEK_OF_YEAR,

    DAY_OF_MONTH,
    DAY_OF_WEEK,

    DAY_NAME,

    IS_WEEKEND,
    IS_WEEKDAY,

    QUARTER_LABEL,
    MONTH_YEAR_LABEL
)

SELECT

    -----------------------------------------------------------
    -- Surrogate Key (YYYYMMDD)
    -----------------------------------------------------------

    TO_CHAR(CALENDAR_DATE,'YYYYMMDD')::INT,

    -----------------------------------------------------------
    -- Natural Key
    -----------------------------------------------------------

    CALENDAR_DATE,

    -----------------------------------------------------------
    -- Calendar hierarchy
    -----------------------------------------------------------

    EXTRACT(YEAR FROM CALENDAR_DATE),

    EXTRACT(QUARTER FROM CALENDAR_DATE),

    EXTRACT(MONTH FROM CALENDAR_DATE),

    TRIM(TO_CHAR(CALENDAR_DATE,'Month')),

    EXTRACT(WEEK FROM CALENDAR_DATE),

    EXTRACT(DAY FROM CALENDAR_DATE),

    EXTRACT(ISODOW FROM CALENDAR_DATE),

    TRIM(TO_CHAR(CALENDAR_DATE,'Day')),

    -----------------------------------------------------------
    -- Flags
    -----------------------------------------------------------

    CASE
        WHEN EXTRACT(ISODOW FROM CALENDAR_DATE) IN (6,7)
        THEN 'Y'
        ELSE 'N'
    END,

    CASE
        WHEN EXTRACT(ISODOW FROM CALENDAR_DATE) IN (1,2,3,4,5)
        THEN 'Y'
        ELSE 'N'
    END,

    -----------------------------------------------------------
    -- Display labels
    -----------------------------------------------------------

    CONCAT(
        'Q',
        EXTRACT(QUARTER FROM CALENDAR_DATE),
        ' ',
        EXTRACT(YEAR FROM CALENDAR_DATE)
    ),

    TO_CHAR(CALENDAR_DATE,'Mon YYYY')

FROM DATE_SERIES

---------------------------------------------------------------
-- Safe for multiple executions
---------------------------------------------------------------

ON CONFLICT (DATE_SURR_ID)
DO NOTHING;


---------------------------------------------------------------
-- STEP 3. Verification
---------------------------------------------------------------

SELECT
    COUNT(*) AS TOTAL_ROWS,
    MIN(DATE_SRC_ID) AS FIRST_DATE,
    MAX(DATE_SRC_ID) AS LAST_DATE
FROM BL_DM.DIM_DATES;

SELECT *
FROM BL_DM.DIM_DATES
ORDER BY DATE_SURR_ID
LIMIT 10;
