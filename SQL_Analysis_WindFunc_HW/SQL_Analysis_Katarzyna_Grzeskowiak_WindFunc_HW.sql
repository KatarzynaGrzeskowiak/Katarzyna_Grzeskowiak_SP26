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
    FROM crosstab(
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



