/* =========================================================
   DIMENSIONAL LAYER - BL_DM

   ========================================================= */

CREATE SCHEMA IF NOT EXISTS BL_DM;

COMMIT;

/* =========================================================
   SEQUENCES
   ========================================================= */

CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_DIM_TIME_DAY START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_DIM_CUSTOMERS START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_DIM_PRODUCTS START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_DIM_SELLERS START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_DIM_GEOGRAPHIES START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_DIM_PAYMENTS START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE IF NOT EXISTS BL_DM.SEQ_FCT_SALES START WITH 1 INCREMENT BY 1;

COMMIT;


/* =========================================================
   DIM TIME
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.DIM_TIME_DAY
(
    TIME_SURR_ID   BIGINT      NOT NULL,

    EVENT_DT       DATE        NOT NULL,
    YEAR           INT,
    MONTH          INT,
    QUARTER        INT,
    DAY_OF_WEEK    VARCHAR(20),
    WEEK_OF_YEAR   INT,

    TA_INSERT_DT   TIMESTAMP    NOT NULL,
    TA_UPDATE_DT   TIMESTAMP    NOT NULL
);

INSERT INTO BL_DM.DIM_TIME_DAY
SELECT
    -1,
    DATE '1900-01-01',
    1900,
    1,
    1,
    'N.A.',
    0,
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
WHERE NOT EXISTS (
    SELECT 1 FROM BL_DM.DIM_TIME_DAY WHERE TIME_SURR_ID = -1
);

COMMIT;


/* =========================================================
   2. DIM CUSTOMERS (SCD2)
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.DIM_CUSTOMERS_SCD
(
    CUSTOMER_SURR_ID   BIGINT        NOT NULL,
    CUSTOMER_SRC_ID    VARCHAR(2000) NOT NULL,

    AGE_GROUP          VARCHAR(20),
    LOYALTY_STATUS     VARCHAR(20),
    GENDER             VARCHAR(1),
    REGISTRATION_YEAR  INT,

    START_DT           DATE         NOT NULL,
    END_DT             DATE         NOT NULL,
    IS_ACTIVE          VARCHAR(1)   NOT NULL,
    TA_INSERT_DT       TIMESTAMP    NOT NULL,
  	SOURCE_SYSTEM      VARCHAR(2000) NOT NULL,
   	SOURCE_ENTITY      VARCHAR(2000) NOT NULL

);

INSERT INTO BL_DM.DIM_CUSTOMERS_SCD
SELECT
    -1,
    'N.A.',

    'N.A.',
    'N.A.',
    'N',
    0,

    DATE '1990-01-01',
    DATE '9999-12-31',
    'Y',
    CURRENT_TIMESTAMP,
    'MANUAL',
    'MANUAL'
WHERE NOT EXISTS (
    SELECT 1 FROM BL_DM.DIM_CUSTOMERS_SCD WHERE CUSTOMER_SURR_ID = -1
);

COMMIT;


/* =========================================================
   3. DIM PRODUCTS
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.DIM_PRODUCTS
(
    PRODUCT_SURR_ID      BIGINT        NOT NULL,
    PRODUCT_SRC_ID       VARCHAR(2000) NOT NULL,

    NAME_LENGTH          INT          NOT NULL,
    DESCRIPTION_LENGTH   INT          NOT NULL,

	WEIGHT_G             DECIMAL(10,2) NOT NULL,
    HEIGHT_CM            DECIMAL(10,2) NOT NULL,
    WIDTH_CM             DECIMAL(10,2) NOT NULL,
    LENGTH_CM            DECIMAL(10,2) NOT NULL,

    CATEGORY_NAME        VARCHAR(100) NOT NULL,
    SUBCATEGORY          VARCHAR(100) NOT NULL,

  	SOURCE_SYSTEM        VARCHAR(2000) NOT NULL,
   	SOURCE_ENTITY        VARCHAR(2000) NOT NULL,
    TA_INSERT_DT         TIMESTAMP     NOT NULL,
    TA_UPDATE_DT         TIMESTAMP     NOT NULL
);

INSERT INTO BL_DM.DIM_PRODUCTS
SELECT
    -1,
    'N.A.',

    0,
    0,

    0,
    0,
    0,
    0,

    'N.A.',
    'N.A.',

    'MANUAL',
    'MANUAL',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
WHERE NOT EXISTS (
    SELECT 1 FROM BL_DM.DIM_PRODUCTS WHERE PRODUCT_SURR_ID = -1
);

COMMIT;


/* =========================================================
   4. DIM SELLERS
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.DIM_SELLERS
(
    SELLER_SURR_ID   			BIGINT        NOT NULL,
    SELLER_SRC_ID    			VARCHAR(2000) NOT NULL,

    RATING           			NUMERIC(3,2) NOT NULL,
    SELLER_CATEGORY  			VARCHAR(50)  NOT NULL,
    SELLER_CITY      			VARCHAR(100) NOT NULL,
    SELLER_STATE     			VARCHAR(10)  NOT NULL,
    SELLER_TIER      			VARCHAR(20)  NOT NULL,
	SELLER_REGISTRATION_DATE    DATE		 NOT NULL,
	SELLER_REGION				VARCHAR(20)  NOT NULL,

	SOURCE_SYSTEM        		VARCHAR(2000) NOT NULL,
   	SOURCE_ENTITY        		VARCHAR(2000) NOT NULL,
    TA_INSERT_DT    			TIMESTAMP     NOT NULL,
    TA_UPDATE_DT     			TIMESTAMP     NOT NULL
);

INSERT INTO BL_DM.DIM_SELLERS
SELECT
    -1,
    'N.A.',

    0,
    'N.A.',
    'N.A.',
    'N.A.',
    'N.A.',
    DATE '1990-01-01',
    'N.A.',

    'MANUAL',
    'MANUAL',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
WHERE NOT EXISTS (
    SELECT 1 FROM BL_DM.DIM_SELLERS WHERE SELLER_SURR_ID = -1
);

COMMIT;


/* =========================================================
   5. DIM GEOGRAPHY
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.DIM_GEOGRAPHIES
(
    GEOGRAPHY_SURR_ID BIGINT       NOT NULL,
    ZIP_CODE          VARCHAR(2000)  NOT NULL,

    CITY              VARCHAR(100) NOT NULL,
    STATE             VARCHAR(10)  NOT NULL,
    REGION            VARCHAR(50)  NOT NULL,
    COUNTRY           VARCHAR(50)  NOT NULL,
    LATITUDE          DECIMAL(9,6) NOT NULL,
    LONGITUDE         DECIMAL(9,6) NOT NULL,

	SOURCE_SYSTEM     VARCHAR(2000) NOT NULL,
   	SOURCE_ENTITY     VARCHAR(2000) NOT NULL,
    TA_INSERT_DT      TIMESTAMP     NOT NULL,
    TA_UPDATE_DT      TIMESTAMP     NOT NULL
);

INSERT INTO BL_DM.DIM_GEOGRAPHIES
SELECT
    -1,
    'N.A.',

    'N.A.',
    'N.A.',
    'N.A.',
    'N.A.',
    0,
    0,

    'MANUAL',
    'MANUAL',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
WHERE NOT EXISTS (
    SELECT 1 FROM BL_DM.DIM_GEOGRAPHIES WHERE GEOGRAPHY_SURR_ID = -1
);

COMMIT;


/* =========================================================
   6. DIM PAYMENTS
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.DIM_PAYMENTS
(
    PAYMENT_SURR_ID  	 BIGINT       	NOT NULL,
    PAYMENT_SRC_ID    	VARCHAR(2000) 	NOT NULL,

    PAYMENT_TYPE      	VARCHAR(50)  	NOT NULL,
    PAYMENT_INSTALMENTS INT 		 	NOT NULL,

    SOURCE_SYSTEM    	VARCHAR(2000) 	NOT NULL,
   	SOURCE_ENTITY     	VARCHAR(2000) 	NOT NULL,
    TA_INSERT_DT     	TIMESTAMP       NOT NULL,
    TA_UPDATE_DT     	TIMESTAMP       NOT NULL
);

INSERT INTO BL_DM.DIM_PAYMENTS
SELECT
    -1,
    'N.A.',

    'N.A.',
    0,

    'MANUAL',
    'MANUAL',
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
WHERE NOT EXISTS (
    SELECT 1 FROM BL_DM.DIM_PAYMENTS WHERE PAYMENT_SURR_ID = -1
);

COMMIT;


/* =========================================================
   7. FACT TABLE
   ========================================================= */
CREATE TABLE IF NOT EXISTS BL_DM.FCT_SALES_DD
(
    SALES_SURR_ID       BIGINT      NOT NULL,

    EVENT_DT            DATE        NOT NULL,

    TIME_SURR_ID        BIGINT      NOT NULL,
    CUSTOMER_SURR_ID    BIGINT      NOT NULL,
    PRODUCT_SURR_ID     BIGINT      NOT NULL,
    SELLER_SURR_ID      BIGINT      NOT NULL,
    GEOGRAPHY_SURR_ID   BIGINT      NOT NULL,
    PAYMENT_SURR_ID     BIGINT      NOT NULL,

    ORDER_SRC_ID        VARCHAR(100) NOT NULL,
    ORDER_ITEM_SRC_ID   VARCHAR(100) NOT NULL,

    PRICE               DECIMAL(10,2),
    FREIGHT_VALUE       DECIMAL(10,2),
    PAYMENT_VALUE       DECIMAL(10,2),
    PRODUCT_COST        DECIMAL(10,2),
    SHIPPING_COST       DECIMAL(10,2),

    PAYMENT_INSTALLMENTS INT,
    REVIEW_SCORE        DECIMAL(3,2),
    QUANTITY            INT,

    INSERT_DT           TIMESTAMP NOT NULL,
    UPDATE_DT           TIMESTAMP NOT NULL
);

COMMIT;
