-- Task 1. Top 5 customer's highest sales across different sales channels


WITH cust_amount_sold AS(
-- Aggregate total sales per customer per channel
	SELECT s.cust_id,
		s.channel_id,
		SUM(s.amount_sold) AS amount_sold
	FROM sh.sales s
	GROUP BY s.cust_id, s.channel_id
),

cust_sales AS (
-- Calculate total sales per channel and customer share (sales percentage)
	SELECT c2.channel_desc AS channel_desc,
		c.cust_last_name AS cust_last_name,
		c.cust_first_name AS cust_first_name,
		cas.amount_sold,
        -- total sales per channel
		SUM(cas.amount_sold) OVER (PARTITION BY c2.channel_desc) AS total_sales_per_channel,
--KPI
		cas.amount_sold * 100.0 / SUM(cas.amount_sold) OVER (PARTITION BY c2.channel_desc) AS sales_percentage
	FROM cust_amount_sold cas
	INNER JOIN sh.customers c ON cas.cust_id = c.cust_id 
	INNER JOIN sh.channels c2 ON cas.channel_id = c2.channel_id
),

ranking AS (
-- Rank customers within each channel by sales amount
	SELECT channel_desc,
		cust_last_name,
		cust_first_name,
		ROUND(amount_sold,2) AS amount_sold,
		ROUND(sales_percentage,4)|| '%' AS sales_percentage,
		ROW_NUMBER () OVER (PARTITION BY channel_desc ORDER BY amount_sold DESC) AS cust_ranking
	FROM cust_sales
)

-- Select top 5 customers per channel
SELECT channel_desc,
		cust_last_name,
		cust_first_name,
		amount_sold,
		sales_percentage
FROM ranking
WHERE cust_ranking <=5
ORDER BY channel_desc, amount_sold DESC







--Task 2. Report that displays the total sales for all products in the Photo category in the Asian region for the year 2000.

CREATE EXTENSION IF NOT EXISTS tablefunc;

WITH crosstab_data AS (
    SELECT
        prod_name,
        -- if NULL -> 0 
        COALESCE("2000-Q1", 0) AS q1,
        COALESCE("2000-Q2", 0) AS q2,
        COALESCE("2000-Q3", 0) AS q3,
        COALESCE("2000-Q4", 0) AS q4
    FROM public.crosstab(
        $$
        SELECT
            p.prod_name,
            t.calendar_quarter_desc,
            ROUND(SUM(s.amount_sold), 2)
        FROM sh.sales s
        INNER JOIN sh.products p ON s.prod_id = p.prod_id
        INNER JOIN sh.customers c ON s.cust_id = c.cust_id
        INNER JOIN sh.countries co ON c.country_id = co.country_id
        INNER JOIN sh.times t ON s.time_id = t.time_id
        WHERE LOWER(p.prod_category) = 'photo'
          AND LOWER(co.country_region) = 'asia'
          AND t.calendar_year = 2000
        GROUP BY p.prod_name, t.calendar_quarter_desc
        ORDER BY p.prod_name
        $$,
        $$
        SELECT DISTINCT calendar_quarter_desc
        FROM sh.times
        WHERE calendar_year = 2000
        ORDER BY calendar_quarter_desc
        $$
    ) AS ct (
        prod_name TEXT,
        "2000-Q1" NUMERIC,
        "2000-Q2" NUMERIC,
        "2000-Q3" NUMERIC,
        "2000-Q4" NUMERIC
    )
)
SELECT
    prod_name,
    q1,
    q2,
    q3,
    q4,
    ROUND(q1 + q2 + q3 + q4, 2) AS YEAR_SUM
FROM crosstab_data
ORDER BY YEAR_SUM DESC;


-- Here I don't use window function in case: 
-- The crosstab function seems to require exactly three columns: row_name, category, and value,
-- where value should be a single aggregated number per product per quarter.
-- Since window functions do not reduce rows, passing them to crosstab may result
-- in duplicates and incorrect output. GROUP BY + SUM was used instead.



-- Task 3. Sales report for top 300 customers across sales channels (1998, 1999, 2001)


-- Assumptions:
-- 1. Top 300 customers are ranked separately for each sales channel and each year
-- 2. Only customers who ranked in top 300 in ALL THREE years within the same channel are included
-- 3. Sales are calculated per channel separately (not aggregated across channels)
-- 4. Only purchases made on the specific channel are included in the report
-- 5. Total sales are displayed with two decimal places
-- 6. [from Teams] For Task 3, you need to find the Top 300 customers in each sales channel
--    separately for each year (1998, 1999, and 2001). Only include customers who were
--    in the Top 300 for all three years within the same channel.



WITH customer_channel_sales AS (
    SELECT
        s.cust_id,
        s.channel_id,
        t.calendar_year,
        SUM(s.amount_sold) AS total_sales
    FROM sh.sales s
    INNER JOIN sh.times t ON s.time_id = t.time_id
    WHERE t.calendar_year IN (1998, 1999, 2001)
    GROUP BY s.cust_id, s.channel_id, t.calendar_year
),

customer_ranking AS (
    SELECT
        cust_id,
        channel_id,
        calendar_year,
        total_sales,
        RANK() OVER (PARTITION BY channel_id, calendar_year ORDER BY total_sales DESC) AS rnk
    FROM customer_channel_sales
),

top_300 AS (
    SELECT cust_id, channel_id, calendar_year
    FROM customer_ranking
    WHERE rnk <= 300
),

top_300_all_years AS (
    SELECT cust_id, channel_id
    FROM top_300
    GROUP BY cust_id, channel_id
    HAVING COUNT(DISTINCT calendar_year) = 3
)

SELECT
    ch.channel_desc,
    c.cust_id,
    c.cust_last_name,
    c.cust_first_name,
    ROUND(SUM(s.amount_sold)::numeric, 2) AS amount_sold
FROM sh.sales s
INNER JOIN sh.customers c ON s.cust_id = c.cust_id
INNER JOIN sh.channels ch ON s.channel_id = ch.channel_id
INNER JOIN sh.times t ON s.time_id = t.time_id
INNER JOIN top_300_all_years ta ON s.cust_id = ta.cust_id
    AND s.channel_id = ta.channel_id
WHERE t.calendar_year IN (1998, 1999, 2001)
GROUP BY ch.channel_desc, c.cust_id, c.cust_last_name, c.cust_first_name
ORDER BY ch.channel_desc, amount_sold DESC;


-- how many people in top_300 channel per year ?
SELECT channel_id, calendar_year, COUNT(*) 
FROM (
    SELECT cust_id, channel_id, calendar_year,
        RANK() OVER (PARTITION BY channel_id, calendar_year ORDER BY SUM(amount_sold) DESC) AS rnk
    FROM sh.sales s
    INNER JOIN sh.times t ON s.time_id = t.time_id
    WHERE t.calendar_year IN (1998, 1999, 2001)
    GROUP BY cust_id, channel_id, calendar_year
) ranked
WHERE rnk <= 300
GROUP BY channel_id, calendar_year
ORDER BY channel_id, calendar_year;

-- how many HAVING COUNT = 3 so they where in 300 each year?
SELECT channel_id, COUNT(*)
FROM (
    SELECT cust_id, channel_id
    FROM (
        SELECT cust_id, channel_id, calendar_year,
            RANK() OVER (PARTITION BY channel_id, calendar_year ORDER BY SUM(amount_sold) DESC) AS rnk
        FROM sh.sales s
        INNER JOIN sh.times t ON s.time_id = t.time_id
        WHERE t.calendar_year IN (1998, 1999, 2001)
        GROUP BY cust_id, channel_id, calendar_year
    ) ranked
    WHERE rnk <= 300
    GROUP BY cust_id, channel_id
    HAVING COUNT(DISTINCT calendar_year) = 3
) final
GROUP BY channel_id;





-- Task 4. A sales report for January 2000, February 2000, and March 2000 specifically for the Europe and Americas regions.

WITH regional_sales AS (
    -- Aggregate total sales per month per product category per region
    SELECT
        t.calendar_month_desc,
        p.prod_category,
        co.country_region,
        SUM(s.amount_sold) AS total_sales
    FROM sh.sales s
    INNER JOIN sh.times t ON s.time_id = t.time_id
    INNER JOIN sh.products p ON s.prod_id = p.prod_id
    INNER JOIN sh.customers c ON s.cust_id = c.cust_id
    INNER JOIN sh.countries co ON c.country_id = co.country_id
    WHERE t.calendar_month_desc IN ('2000-01', '2000-02', '2000-03')
      AND co.country_region IN ('Americas', 'Europe')
    GROUP BY t.calendar_month_desc, p.prod_category, co.country_region
)

SELECT
    calendar_month_desc,
    prod_category,
    ROUND(SUM(CASE WHEN LOWER(country_region) = 'americas' THEN total_sales END), 0) AS Americas_Sales,
    ROUND(SUM(CASE WHEN LOWER(country_region) = 'europe' THEN total_sales END), 0) AS Europe_Sales
FROM regional_sales
GROUP BY calendar_month_desc, prod_category
ORDER BY calendar_month_desc, prod_category;


-- -- Alternative solution using a window function instead of GROUP BY in the CTE.
-- SUM() OVER (PARTITION BY calendar_month_desc, prod_category, country_region)
-- produces the same aggregated totals but retains all rows, requiring an additional
-- GROUP BY in the final SELECT. I think that The GROUP BY + SUM approach in the primary solution
-- is more preferable as it is more straightforward and avoids unnecessary row duplication.


WITH regional_sales AS (
    SELECT
        t.calendar_month_desc,
        p.prod_category,
        co.country_region,
        SUM(s.amount_sold) OVER (PARTITION BY t.calendar_month_desc, p.prod_category, co.country_region) AS total_sales
    FROM sh.sales s
    INNER JOIN sh.times t ON s.time_id = t.time_id
    INNER JOIN sh.products p ON s.prod_id = p.prod_id
    INNER JOIN sh.customers c ON s.cust_id = c.cust_id
    INNER JOIN sh.countries co ON c.country_id = co.country_id
    WHERE t.calendar_month_desc IN ('2000-01', '2000-02', '2000-03')
      AND co.country_region IN ('Americas', 'Europe')
)

SELECT DISTINCT
    calendar_month_desc,
    prod_category,
    ROUND(MAX(CASE WHEN LOWER(country_region) = 'americas' THEN total_sales END), 0) AS Americas_Sales,
    ROUND(MAX(CASE WHEN LOWER(country_region) = 'europe' THEN total_sales END), 0) AS Europe_Sales
FROM regional_sales
GROUP BY calendar_month_desc, prod_category
ORDER BY calendar_month_desc, prod_category;
