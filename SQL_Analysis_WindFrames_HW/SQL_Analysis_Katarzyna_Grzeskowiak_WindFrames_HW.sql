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
	AND c2.country_region IN ('Americas', 'Asia','Europe')
	GROUP BY c2.country_region,t.calendar_year, c3.channel_desc
	),
	
	proc_channel_table AS (
		SELECT
	        country_region,
	        calendar_year,
	        channel_desc,
	        amount_sold,
	        ROUND(100 * amount_sold / SUM(amount_sold) OVER ( PARTITION BY country_region, calendar_year), 2) AS proc_channel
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

    TO_CHAR(proc_channel - prev_period, 'FM990.00') || ' %' AS "% DIFF"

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
    LEFT JOIN sh.sales s
        ON s.time_id = t.time_id
    WHERE t.calendar_year = 1999
      AND t.calendar_week_number BETWEEN 49 AND 51
    GROUP BY
        t.calendar_week_number,
        t.calendar_year,
        t.time_id,
        t.day_name
)

SELECT
    calendar_week_number,
    TO_CHAR(time_id, 'YYYY-MM-DD') AS time_id,
    day_name,
    TO_CHAR(amount_sold, 'FM9999999990.00') AS sales,

    -- CUMULATIVE SUM
    TO_CHAR(
        SUM(amount_sold) OVER (
            PARTITION BY calendar_week_number
            ORDER BY time_id
            ROWS UNBOUNDED PRECEDING
        ),
        'FM9999999990.00'
    ) AS cum_sum,

    -- CENTERED 3-DAY MOVING AVERAGE
    TO_CHAR(
        AVG(amount_sold) OVER (
            ORDER BY time_id
            ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING
        ),
        'FM9999999990.00'
    ) AS centered_3_day_avg

FROM daily_sales
ORDER BY time_id;



