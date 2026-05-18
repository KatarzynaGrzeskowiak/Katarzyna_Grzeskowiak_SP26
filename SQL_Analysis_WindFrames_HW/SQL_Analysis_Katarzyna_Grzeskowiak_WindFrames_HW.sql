-- Task 1

--Create a query for analyzing the annual sales data for the years 1999 to 2001, focusing on different sales channels and regions: 'Americas,' 'Asia,' and 'Europe.' 

--The resulting report should contain the following columns:
--AMOUNT_SOLD: This column should show the total sales amount for each sales channel
--% BY CHANNELS: In this column, we should display the percentage of total sales for each channel (e.g. 100% - total sales for Americas in 1999, 63.64% - percentage of sales for the channel “Direct Sales”)
--% PREVIOUS PERIOD: This column should display the same percentage values as in the '% BY CHANNELS' column but for the previous year
--% DIFF: This column should show the difference between the '% BY CHANNELS' and '% PREVIOUS PERIOD' columns, indicating the change in sales percentage from the previous year.
--The final result should be sorted in ascending order based on three criteria: first by 'country_region,' then by 'calendar_year,' and finally by 'channel_desc'

WITH amount_sold_ycc AS (
	SELECT 
		c2.country_region,
		t.calendar_year, 
		c3.channel_desc, 
		SUM(s.amount_sold) AS amount_sold
	FROM sh.sales s
	INNER JOIN sh.customers c ON s.cust_id = c.cust_id 
	INNER JOIN sh.countries c2 ON c.country_id = c2.country_id 
	INNER JOIN sh.channels c3 ON s.channel_id = c3.channel_id 
	INNER JOIN sh.times t ON s.time_id = t.time_id 
	--WHERE t.calendar_year BETWEEN 1998 AND 2001
	AND LOWER(c2.country_region) IN ('americas', 'asia','europe')
	GROUP BY c2.country_region,t.calendar_year, c3.channel_desc
	),
	
	proc_channel_table AS (
		SELECT
	        country_region,
	        calendar_year,
	        channel_desc,
	        amount_sold,
	        100 * amount_sold / SUM(amount_sold) OVER ( PARTITION BY country_region, calendar_year) AS proc_channel
    	FROM amount_sold_ycc
	),
	
	-- final table was created in case we want to show lag value from prev year
	final_table AS (
	    SELECT
	        country_region,
	        calendar_year,
	        channel_desc,
	        amount_sold,
	        proc_channel,
	
	        LAG(proc_channel) OVER (
	            PARTITION BY country_region, channel_desc
	            ORDER BY calendar_year
	        ) AS prev_period
	
	    FROM proc_channel_table
	)
	
-- NOTE:
-- Using only string concatenation (||) for formatting.
-- This avoids fixed-width formatting (LPAD), which can behave inconsistently
-- depending on SQL client settings (e.g. alignment, trimming spaces, grid rendering).
-- Therefore, this approach is more flexible and portable across tools.

SELECT
    country_region,
    calendar_year,
    channel_desc,
-- FM (Fill Mode) in TO_CHAR removes leading and trailing spaces that are normally added by number formatting.
    TO_CHAR(ROUND(amount_sold,0), 'FM999,999,999') || ' $' AS amount_sold,

    TO_CHAR(proc_channel, 'FM990.00') || ' %' AS "% BY CHANNELS",

    TO_CHAR(prev_period, 'FM990.00') || ' %' AS "% PREVIOUS PERIOD",

    TO_CHAR(ROUND(proc_channel - prev_period,2), 'FM990.00') || ' %' AS "% DIFF"

FROM final_table
WHERE calendar_year BETWEEN 1999 AND 2001
ORDER BY
    country_region,
    calendar_year,
    channel_desc;



-- In case we want the same formating like in sample raport we can use lpad:
 /*   LPAD(
        TO_CHAR(ROUND(amount_sold,0), 'FM999,999,999 $'),
        36,
        ' '
    ) AS amount_sold,

*/


-- Task 2. 
--You need to create a query that meets the following requirements:
--Generate a sales report for the 49th, 50th, and 51st weeks of 1999.
--Include a column named CUM_SUM to display the amounts accumulated during each week.
--Include a column named CENTERED_3_DAY_AVG to show the average sales for the previous, current, and following days using a centered moving average.
--For Monday, calculate the average sales based on the weekend sales (Saturday and Sunday) as well as Monday and Tuesday.
--For Friday, calculate the average sales on Thursday, Friday, and the weekend.
--
--
--Ensure that your calculations are accurate for the beginning of week 49 and the end of week 51.
--Below is a sample report. Please do not use it as is for your solution.




WITH daily_sales AS (
    SELECT
        t.calendar_week_number,
        t.calendar_year,
        t.time_id,
        t.day_name,
        COALESCE(SUM(s.amount_sold), 0) AS amount_sold
    FROM sh.times t
    LEFT JOIN sh.sales s ON s.time_id = t.time_id
    WHERE t.calendar_year = 1999
      AND t.calendar_week_number BETWEEN 48 AND 52  -- extended for boundary context
    GROUP BY
        t.calendar_week_number,
        t.calendar_year,
        t.time_id,
        t.day_name
),
windowed AS (  -- ← second CTE: compute windows
    SELECT
        calendar_week_number,
        time_id,
        day_name,
        amount_sold,

        -- CUMULATIVE SUM
        SUM(amount_sold) OVER (
            PARTITION BY calendar_week_number
            ORDER BY time_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cum_sum,

        -- 3-DAY MOVING AVERAGE with special Mon/Fri logic
        CASE day_name
            WHEN 'Monday'
                THEN AVG(amount_sold) OVER (
                    ORDER BY time_id
                    ROWS BETWEEN 2 PRECEDING AND 1 FOLLOWING  -- Sat(-2), Sun(-1), Mon, Tue(+1)
                )
            WHEN 'Friday'
                THEN AVG(amount_sold) OVER (
                    ORDER BY time_id
                    ROWS BETWEEN 1 PRECEDING AND 2 FOLLOWING  -- Thu(-1), Fri, Sat(+1), Sun(+2)
                )
            ELSE
                AVG(amount_sold) OVER (
                    ORDER BY time_id
                    ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING  -- yesterday, today, tomorrow
                )
        END AS centered_3_day_avg

    FROM daily_sales
    -- NO filter here — all weeks 48–52 visible to the window functions
)

SELECT
    calendar_week_number,
    TO_CHAR(time_id, 'YYYY-MM-DD') AS time_id,
    day_name,
    TO_CHAR(amount_sold, 'FM9999999990.00') AS sales,
    TO_CHAR(cum_sum, 'FM9999999990.00') AS cum_sum,
    TO_CHAR(centered_3_day_avg, 'FM9999999990.00') AS centered_3_day_avg

FROM windowed
WHERE calendar_week_number BETWEEN 49 AND 51 -- output only the requested weeks
ORDER BY time_id;

-- Task 3. 
--Provide 3 instances of utilizing window functions that include a frame clause, using RANGE, ROWS, and GROUPS modes. 
--Additionally, explain the reason for choosing a specific frame type for each example. 
--This can be presented as a single query or as three distinct queries.


-- Example 1: ROWS mode
-- 3-row rolling sum of daily store revenue

-- WHY ROWS?
-- We want exactly 3 physical rows (current + 2 preceding).
-- The frame moves by row position, not by value — so even if two
-- days had the same date they would still be counted as separate
-- slots. This is the right choice when you need a fixed-width
-- sliding window regardless of the values in the ORDER BY column.

 
WITH daily_revenue AS (
    SELECT * FROM (VALUES
        ('2024-01-01'::date, 'Store A', 1200),
        ('2024-01-02'::date, 'Store A', 950),
        ('2024-01-03'::date, 'Store A', 1100),
        ('2024-01-04'::date, 'Store A', 1400),
        ('2024-01-05'::date, 'Store A', 800),
        ('2024-01-06'::date, 'Store A', 1350),
        ('2024-01-07'::date, 'Store A', 1600)
    ) AS t(sale_date, store, revenue)
)
SELECT
    sale_date,
    store,
    revenue,
    SUM(revenue) OVER (
        PARTITION BY store
        ORDER BY sale_date
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ) AS rolling_sum_3days
FROM daily_revenue
ORDER BY sale_date;
 
-- Expected: first row = 1200, second = 2150, third onwards = sum of 3 rows
 
 

-- Example 2: RANGE mode
-- Rolling sum of sales within ±3 days of each transaction

-- WHY RANGE?
-- The frame is defined by a value interval on the ORDER BY column
-- (the date), not by a row count. All rows whose date falls within
-- 3 days before or after the current row are automatically included.
-- Notice that Jan 5 and Jan 6 share a close date cluster — RANGE
-- pulls them into each other's frames naturally. This is the right
-- choice for time-series data where the temporal distance matters
-- more than the number of records.

 
WITH transactions AS (
    SELECT * FROM (VALUES
        ('2024-01-01'::date, 500),
        ('2024-01-02'::date, 300),
        ('2024-01-05'::date, 700),
        ('2024-01-06'::date, 200),
        ('2024-01-10'::date, 900),
        ('2024-01-11'::date, 400),
        ('2024-01-15'::date, 600)
    ) AS t(sale_date, amount)
)
SELECT
    sale_date,
    amount,
    SUM(amount) OVER (
        ORDER BY sale_date
        RANGE BETWEEN INTERVAL '3 days' PRECEDING
                  AND INTERVAL '3 days' FOLLOWING
    ) AS sum_within_3days
FROM transactions
ORDER BY sale_date;
 
-- Expected: Jan 1 sees Jan 1+2 (within 3 days), Jan 5 sees Jan 2+5+6, etc.
 
 

-- Example 3: GROUPS mode
-- Cumulative sum of orders grouped by priority level

-- WHY GROUPS?
-- Multiple orders share the same priority score (peer groups).
-- GROUPS treats all rows with the same ORDER BY value as one unit —
-- they either all enter the frame together or not at all.
-- Unlike RANGE we don't need to define a numeric distance,
-- and unlike ROWS we don't split up tied rows arbitrarily.
-- Perfect when the ordering column has intentional, meaningful ties.

 
WITH orders AS (
    SELECT * FROM (VALUES
        (1, 'urgent',   1, 250),
        (2, 'urgent',   1, 180),
        (3, 'high',     2, 320),
        (4, 'high',     2, 410),
        (5, 'high',     2, 90),
        (6, 'medium',   3, 150),
        (7, 'medium',   3, 200),
        (8, 'low',      4, 75)
    ) AS t(order_id, priority_label, priority_score, order_value)
)
SELECT
    order_id,
    priority_label,
    priority_score,
    order_value,
    SUM(order_value) OVER (
        ORDER BY priority_score
        GROUPS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_sum_by_priority
FROM orders
ORDER BY priority_score, order_id;
 
-- Expected: all 'urgent' rows show sum of urgent orders (430),
-- all 'high' rows show 430 + sum of high orders (1250), etc.
