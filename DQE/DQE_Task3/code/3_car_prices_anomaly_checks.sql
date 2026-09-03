-- Example SQL checks to run in DBeaver after loading car_prices.csv as an external table
-- (table name assumed: car_prices)

-- 1. Missing values per column
SELECT
  SUM(CASE WHEN make IS NULL THEN 1 ELSE 0 END)          AS missing_make,
  SUM(CASE WHEN model IS NULL THEN 1 ELSE 0 END)         AS missing_model,
  SUM(CASE WHEN transmission IS NULL THEN 1 ELSE 0 END)  AS missing_transmission,
  SUM(CASE WHEN condition IS NULL THEN 1 ELSE 0 END)     AS missing_condition,
  COUNT(*) AS total_rows
FROM car_prices;

-- 2. Out-of-range "condition" values (expected roughly 0-50 scale)
SELECT * FROM car_prices WHERE condition > 100;

-- 3. Odometer sentinel / suspicious values
SELECT COUNT(*) FROM car_prices WHERE odometer = 999999;
SELECT COUNT(*) FROM car_prices WHERE odometer = 0;

-- 4. Selling price anomalies (near-zero prices)
SELECT * FROM car_prices WHERE sellingprice <= 1;

-- 5. Inconsistent casing in "make"
SELECT DISTINCT make FROM car_prices ORDER BY LOWER(make);

-- 6. VIN length check (valid VIN = 17 characters)
SELECT LENGTH(vin) AS vin_length, COUNT(*) 
FROM car_prices 
GROUP BY LENGTH(vin) 
ORDER BY vin_length;

-- 7. Duplicate VINs
SELECT vin, COUNT(*) c FROM car_prices GROUP BY vin HAVING COUNT(*) > 1 ORDER BY c DESC;

-- 8. Rows where "state" contains something other than a 2-letter code (column shift issue)
SELECT * FROM car_prices WHERE LENGTH(state) > 3;

sql
-- 9. Distinct values in color / interior — check for placeholder "—" mixed with real NULLs
SELECT DISTINCT color FROM car_prices ORDER BY color;

SELECT DISTINCT interior FROM car_prices ORDER BY interior;

-- Optional: count how many use the placeholder "—" vs. how many are true NULLs
SELECT
  SUM(CASE WHEN color = '—' THEN 1 ELSE 0 END) AS color_placeholder_dash,
  SUM(CASE WHEN color IS NULL THEN 1 ELSE 0 END) AS color_null,
  SUM(CASE WHEN interior = '—' THEN 1 ELSE 0 END) AS interior_placeholder_dash,
  SUM(CASE WHEN interior IS NULL THEN 1 ELSE 0 END) AS interior_null
FROM car_prices;

-- 10. % of missing (NULL) values per column
SELECT
  COUNT(*) AS total_rows,
  ROUND(100.0 * SUM(CASE WHEN condition IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)     AS pct_missing_condition,
  ROUND(100.0 * SUM(CASE WHEN transmission IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)  AS pct_missing_transmission,
  ROUND(100.0 * SUM(CASE WHEN make IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)          AS pct_missing_make,
  ROUND(100.0 * SUM(CASE WHEN model IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)         AS pct_missing_model,
  ROUND(100.0 * SUM(CASE WHEN trim IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)          AS pct_missing_trim,
  ROUND(100.0 * SUM(CASE WHEN body IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)          AS pct_missing_body,
  ROUND(100.0 * SUM(CASE WHEN color IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)         AS pct_missing_color,
  ROUND(100.0 * SUM(CASE WHEN interior IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)      AS pct_missing_interior,
  ROUND(100.0 * SUM(CASE WHEN odometer IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)      AS pct_missing_odometer,
  ROUND(100.0 * SUM(CASE WHEN mmr IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)           AS pct_missing_mmr,
  ROUND(100.0 * SUM(CASE WHEN sellingprice IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)  AS pct_missing_sellingprice
FROM car_prices;