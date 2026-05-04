WITH cust_amount_sold AS(
	SELECT s.cust_id,
		s.channel_id,
		SUM(s.amount_sold) AS amount_sold
	FROM sh.sales s
	GROUP BY s.cust_id, s.channel_id
),

cust_sales AS (
	SELECT c2.channel_desc AS channel_desc,
		c.cust_last_name AS cust_last_name,
		c.cust_first_name AS cust_first_name,
		cas.amount_sold,
		SUM(cas.amount_sold) OVER (PARTITION BY c2.channel_desc) AS total_sales_per_channel,
		SUM(cas.amount_sold) OVER (PARTITION BY c2.channel_desc, c.cust_last_name, c.cust_first_name)*100.0 / SUM(cas.amount_sold) OVER (PARTITION BY c2.channel_desc) AS sales_percentage
	FROM cust_amount_sold cas
	INNER JOIN sh.customers c ON cas.cust_id = c.cust_id 
	INNER JOIN sh.channels c2 ON cas.channel_id = c2.channel_id
),

ranking AS (

	SELECT channel_desc,
		cust_last_name,
		cust_first_name,
		ROUND(amount_sold,2) AS amount_sold,
		ROUND(sales_percentage,4)|| '%' AS sales_percentage,
		ROW_NUMBER () OVER (PARTITION BY channel_desc ORDER BY amount_sold DESC) AS cust_ranking
	FROM cust_sales
)

SELECT channel_desc,
		cust_last_name,
		cust_first_name,
		amount_sold,
		sales_percentage
FROM ranking
WHERE cust_ranking <=5

