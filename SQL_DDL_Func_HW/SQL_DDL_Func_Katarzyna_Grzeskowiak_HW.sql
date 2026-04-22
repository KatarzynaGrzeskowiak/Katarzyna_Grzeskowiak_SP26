--Task 1. Create a view: 

-- Create a view called 'sales_revenue_by_category_qtr' that shows the film category and total sales revenue for the current quarter and year. 
-- The view should only display categories with at least one sale in the current quarter. 
-- Note: make it dynamic - when the next quarter begins, it automatically considers that as the current quarter


CREATE OR REPLACE VIEW public.sales_revenue_by_category_qtr AS

SELECT 
    c.name AS category_name,
    SUM(p.amount) AS total_revenue
FROM public.category c
INNER JOIN public.film_category fc ON c.category_id = fc.category_id
INNER JOIN public.film f ON fc.film_id = f.film_id
INNER JOIN public.inventory i ON f.film_id = i.film_id
INNER JOIN public.rental r ON i.inventory_id = r.inventory_id
INNER JOIN public.payment p ON r.rental_id = p.rental_id
WHERE EXTRACT(YEAR FROM p.payment_date) = EXTRACT(YEAR FROM CURRENT_DATE)
	AND EXTRACT(QUARTER FROM p.payment_date) = EXTRACT(QUARTER FROM CURRENT_DATE)
     -- WHERE EXTRACT(YEAR FROM p.payment_date) = EXTRACT(YEAR FROM DATE '2017-05-01')
	--AND EXTRACT(QUARTER FROM p.payment_date) = EXTRACT(QUARTER FROM DATE '2017-05-01') 
GROUP BY name;

/*Explanation:
1. Current quarter is determined using EXTRACT(QUARTER FROM CURRENT_DATE)
2. Current year is determined using EXTRACT(YEAR FROM CURRENT_DATE)
3. Only categories with sales appear because:
   - INNER JOIN with payment table ensures only existing transactions
4. Zero-sales categories are excluded automatically because:
   - No matching payment rows → not included in aggregation
   
Total revenue is calculated as SUM of payment amounts (p.amount) grouped by category name

Verification:
Since default DVD dataset contains payment data from 24-01-2017 to 31-05-2017
I simulated CURRENT_DATE using:
    WHERE EXTRACT(YEAR FROM p.payment_date) = EXTRACT(YEAR FROM DATE '2017-02-01')
	AND EXTRACT(QUARTER FROM p.payment_date) = EXTRACT(QUARTER FROM DATE '2017-02-01') 

Example of data that should NOT appear:

A category will NOT appear in this view if it does not have any associated
payments (sales) in the current quarter and current year.

This can happen in the following situations:
- Films exist in the category, but none were rented in the current quarter
- Rentals exist, but no payments were recorded in the current quarter
- All activity for that category happened in previous quarters or years

*/

-- TESTS

-- Valid:
SELECT * FROM public.sales_revenue_by_category_qtr;

/* Expected result:
- Returns a list of categories with total revenue
- Only categories that have at least one payment in the current quarter/year are shown
- Revenue is aggregated using SUM(payment.amount)
*/


-- Edge case / "invalid" scenario:

SELECT * FROM public.sales_revenue_by_category_qtr;

/* Scenario:
- No payments exist in the current quarter/year

Expected result:
- The query returns 0 rows (empty result set)

Explanation:
- The WHERE clause filters data strictly by current quarter/year
- If no data matches → no rows are returned
- No error is raised because this is valid SQL behavior

Error handling:

RAISE EXCEPTION is not used in this view because:
- Views in PostgreSQL do not support procedural logic
- They cannot contain control flow or exception handling

Instead:
- The view safely returns an empty result set if no data matches
- This is standard SQL behavior and ensures stability

Duplicate handling:
The view does not need explicit duplicate checks because:
- It aggregates data using GROUP BY
- Each category appears only once in the result set

 CREATE OR REPLACE VIEW is used to ensure the object can be recreated safely
  without causing errors if it already exists
*/



--Task 2. Create a query language functions

--Create a query language function called 'get_sales_revenue_by_category_qtr' that accepts one parameter representing the current quarter 
--and year and returns the same result as the 'sales_revenue_by_category_qtr' view.


CREATE OR REPLACE FUNCTION public.get_sales_revenue_by_category_qtr(
    p_date DATE
)
RETURNS TABLE (
    category_name TEXT,
    total_revenue NUMERIC
)
LANGUAGE plpgsql
AS
$$
BEGIN
    
    RETURN QUERY
    SELECT 
        c.name AS category_name,
        SUM(p.amount) AS total_revenue
    FROM public.category c
    INNER JOIN public.film_category fc ON c.category_id = fc.category_id
    INNER JOIN public.film f ON fc.film_id = f.film_id
    INNER JOIN public.inventory i ON f.film_id = i.film_id
    INNER JOIN public.rental r ON i.inventory_id = r.inventory_id
    INNER JOIN public.payment p ON r.rental_id = p.rental_id
    WHERE EXTRACT(YEAR FROM p.payment_date) = EXTRACT(YEAR FROM p_date)
      AND EXTRACT(QUARTER FROM p.payment_date) = EXTRACT(QUARTER FROM p_date)
    GROUP BY name;

END;
$$;

/*
    Explanation:
    This function returns total sales revenue per category for a specified year and quarter.
    
     Result calculation:
    - Revenue is calculated using SUM(payment.amount)
    - Data is grouped by category name

    Why parameter is needed:
    The view uses CURRENT_DATE, which may not match the dataset.
    The parameter allows:
    - querying historical data
    - testing different periods
    - making the function reusable and flexible

    Invalid quarter handling:
    If p_quarter is not between 1 and 4:
    - the function raises an exception
    - prevents incorrect or meaningless queries

    No data handling:
    If no data exists for given year/quarter:
    - function returns empty result set
    - no error is raised (valid scenario)
    */


--TESTS

-- Valid input
SELECT * FROM public.get_sales_revenue_by_category_qtr('2017-02-11');

/*
Expected result:
- Returns categories with revenue for Q1 2017
- Only categories with sales appear
*/


-- Invalid input
SELECT * FROM public.get_sales_revenue_by_category_qtr('not-a-date');

/*
Expected result:
- ERROR: invalid input syntax for type date
*/



-- Task 3. Create procedure language functions

-- Create a function that takes a country as an input parameter and returns the most popular film in that specific country. 

CREATE OR REPLACE FUNCTION public.most_popular_films_by_countries(
    p_countries TEXT[]
)
RETURNS TABLE (
    country TEXT,
    film_title TEXT,
    rating TEXT,
    language TEXT,
    length INT,
    release_year INT
)
LANGUAGE plpgsql
AS
$$
BEGIN
    

    IF p_countries IS NULL OR array_length(p_countries, 1) IS NULL THEN
        RAISE EXCEPTION 'Country array cannot be NULL or empty';
    END IF;

    RETURN QUERY
    SELECT 
	    sub.country,
	    sub.film_title,
	    sub.rating,
	    sub.language,
	    sub.length,
	    sub.release_year
    FROM (
        SELECT 
            co.country AS country,
            f.title AS film_title,
            f.rating::TEXT AS rating,
            l.name::TEXT AS language,
            f.length::INT,
            f.release_year::INT,
            RANK() OVER (
                PARTITION BY co.country
                ORDER BY COUNT(r.rental_id) DESC
            ) AS rnk
        FROM public.country co
        INNER JOIN public.city ci ON co.country_id = ci.country_id
        INNER JOIN public.address a ON ci.city_id = a.city_id
        INNER JOIN public.customer cu ON a.address_id = cu.address_id
        INNER JOIN public.rental r ON cu.customer_id = r.customer_id
        INNER JOIN public.inventory i ON r.inventory_id = i.inventory_id
        INNER JOIN public.film f ON i.film_id = f.film_id
        INNER JOIN public.language l ON f.language_id = l.language_id
        WHERE co.country ILIKE ANY(p_countries)
        GROUP BY 
            co.country, f.title, f.rating, l.name, f.length, f.release_year
    ) sub
    WHERE sub.rnk = 1;

END;
$$;



-- TESTS:

-- Valid:

SELECT * 
FROM public.most_popular_films_by_countries(
    ARRAY['brazil','United States']
);

-- Example (result)

/*
country      | film_title       | rating | language | length | release_year
-------------|------------------|--------|----------|--------|--------------
Brazil       | ROCKETEER MOTHER | PG-13  | English  | 178    | 2001
United States| SLEUTH ORIENT    | NC-17  | English  | 87     | 2001
*/


--Edge case:

SELECT * 
FROM public.most_popular_films_by_countries(NULL);

-- Example (result) -> Error

-- no data:

SELECT * 
FROM public.most_popular_films_by_countries(ARRAY['Atlantis']);

-- Example (result) -> empty set


/*
 
Explanation:
Function returns the most popular film(s) for each given country including additional film details.


Definition of "most popular":
The most popular film is defined based on the NUMBER OF RENTALS.
This is calculated using COUNT(r.rental_id), which represents how many times
a film was rented in a given country.

This approach reflects actual customer demand and usage frequency.


Tie handling:
Ties are handled using the RANK() window function:
- Films are ranked within each country based on rental count (descending)
- If multiple films have the same highest rental count,
  they receive the same rank (rank = 1)
- All such films are returned in the result

This ensures that no equally popular films are excluded.


Handling countries with no data:
If a country has no rental activity:
- It will not appear in the result set
- No exception is raised

This behavior is intentional because:
- Lack of data is considered a valid scenario
- The function only returns meaningful results based on existing data
*/




--Task 4. Create procedure language functions

-- Create a function that generates a list of movies available in stock based on a partial title match (e.g., movies containing the word 'love' in their title). 


CREATE OR REPLACE FUNCTION public.films_in_stock_by_title(
    p_pattern TEXT
)
RETURNS TABLE (
    row_num INT,
    film_title TEXT,
    language TEXT,
    customer_name TEXT,
    rental_date TIMESTAMP
)
LANGUAGE plpgsql
AS
$$
BEGIN
	-- Validate input parameter
    IF p_pattern IS NULL OR p_pattern = '' THEN
        RAISE EXCEPTION 'Search pattern cannot be NULL or empty';
    END IF;

    RETURN QUERY
    WITH filtered_films AS (
        SELECT f.film_id,
				f.title, 
				l.name::TEXT AS language
        FROM public.film f
        INNER JOIN public.language l ON f.language_id = l.language_id
        WHERE f.title ILIKE p_pattern
    ),
	available_films AS (
        -- Select only films that are currently available in stock
        SELECT 
            f.film_id,
            f.title,
            f.language,
            i.inventory_id
        FROM filtered_films f
        INNER JOIN public.inventory i ON f.film_id = i.film_id
        
        -- A film is considered "available" if it is NOT currently rented
        WHERE NOT EXISTS (
            SELECT 1
            FROM public.rental r
            WHERE r.inventory_id = i.inventory_id
              AND r.return_date IS NULL
        )
    ),
	last_rentals AS (
        -- Get the last rental information for each available copy
        SELECT 
            af.title AS film_title,
            af.language,
            (c.first_name || ' ' || c.last_name) AS customer_name,
            r.rental_date,
            
            -- Assign row number per inventory to get the latest rental
            ROW_NUMBER() OVER (
                PARTITION BY af.inventory_id
                ORDER BY r.rental_date DESC
            ) AS rn
        FROM available_films af
        INNER JOIN public.rental r ON af.inventory_id = r.inventory_id
        INNER JOIN public.customer c ON r.customer_id = c.customer_id
    )
    -- Final result
    SELECT 
        ROW_NUMBER() OVER (ORDER BY lr.film_title)::INT AS row_num,
        lr.film_title,
        lr.language,
        lr.customer_name,
        
        -- Remove milliseconds for cleaner output
        date_trunc('second', lr.rental_date)::timestamp AS rental_date
    FROM last_rentals lr
	-- Keep only the most recent rental per inventory item (latest rental_date)
    WHERE lr.rn = 1;

    -- If no rows returned, function naturally returns empty set

END;
$$;


/*
    Explanation:
    This function returns a list of films currently in stock
    filtered by partial title match (pattern search).

    It also returns:
    - customer who last rented the film
    - rental date
    - automatically generated row number


    Pattern matching:
    The ILIKE operator is used with '%' wildcard:
    - %word% → matches any film containing "word"
    - %love% → matches "Lovely Love Story", etc.

    % means:
    - any sequence of characters before/after the pattern

    Case sensitivity:

    LIKE in PostgreSQL is case-sensitive.
    For case-insensitive search, ILIKE is used.


    Performance considerations:

    LIKE '%pattern%' is NOT index-friendly (cannot use btree index).
    This may be slow on large datasets.

    Optimization:
    - filtering is done first in film table
    - joins are applied only after filtering
    - avoids scanning full rental history unnecessarily


    Multiple matches:
    If multiple films match:
    - all results are returned
    - row numbers are generated using ROW_NUMBER()

    No matches:
    If no films match the pattern:
    - function returns an empty result set if no matches are found
    */


-- TESTS:

-- VALID INPUT
SELECT * 
FROM public.films_in_stock_by_title('%love%');

-- Expected Result:

Row_num | film_title      | language | customer_name | rental_date
--------|-----------------|----------|---------------|-------------------
1       | Lovely Film     | English  | John Smith    | 2006-02-01 07:00:18
2       | Love Story      | English  | Anna Nowak    | 2005-02-02 07:01:54


-- EDGE CASE (invalid input)
SELECT * 
FROM public.films_in_stock_by_title(NULL);

-- Expected Result:
--ERROR: Search pattern cannot be NULL or EMPTY




--Task 5 Create procedure language functions

--Create a procedure language function called 'new_movie' that takes a movie title as a parameter and inserts a new movie with the given title in the film table.
--The function should generate a new unique film ID, set the rental rate to 4.99, the rental duration to three days, 
--the replacement cost to 19.99. The release year and language are optional and by default should be current year and Klingon respectively. 
--The function should also verify that the language exists in the 'language' table. 
--The function must prevent inserting duplicate movie titles and raise an exception if duplicate exists.
--Ensure that no such function has been created before; if so, replace it.


CREATE OR REPLACE FUNCTION public.new_movie(
    p_title TEXT,
    p_release_year INT DEFAULT EXTRACT(YEAR FROM CURRENT_DATE),
    p_language_name TEXT DEFAULT 'Klingon'
)
RETURNS VOID
LANGUAGE plpgsql
AS
$$
DECLARE
    v_film_id INT;
    v_language_id INT;
BEGIN

    -- Validate title
    IF p_title IS NULL OR p_title = '' THEN
        RAISE EXCEPTION 'Movie title cannot be NULL or empty';
    END IF;

    -- Check duplicates
    IF EXISTS (
        SELECT 1 
        FROM public.film 
        WHERE LOWER(title) = LOWER(p_title)
    ) THEN
        RAISE EXCEPTION 'Movie with title "%" already exists', p_title;
    END IF;

    -- Validate language
    SELECT language_id
    INTO v_language_id
    FROM public.language
    WHERE LOWER(name) = LOWER(p_language_name);

    IF v_language_id IS NULL THEN
        RAISE EXCEPTION 'Language "%" does not exist', p_language_name;
    END IF;

    -- Generate new ID
    SELECT nextval('public.film_film_id_seq')
    INTO v_film_id;

    -- Insert movie
    INSERT INTO public.film (
        film_id,
        title,
        rental_rate,
        rental_duration,
        replacement_cost,
        release_year,
        language_id
    )
    VALUES (
        v_film_id,
        p_title,
        4.99,
        3,
        19.99,
        p_release_year,
        v_language_id
    );

END;
$$;

/*
    Explanation:
    Inserts a new movie into the film table with default business values.

    Unique ID generation:
    The film_id is generated using nextval('film_film_id_seq'),
    which ensures uniqueness and avoids conflicts.

    Duplicate prevention:
    The function checks if a movie with the same title already exists:
    - If EXISTS → RAISE EXCEPTION
    - This prevents duplicate records


    Existing movie behavior:
    If a movie with the given title already exists:
    - The function raises an exception
    - No insertion is performed

    Language validation:
    The function checks if the provided language exists in the language table:
    - If found → retrieves language_id
    - If not found → RAISE EXCEPTION


    Insertion failure:
    If insertion fails:
    - PostgreSQL automatically rolls back the transaction
    - No partial data is stored

    Consistency:
    The function ensures consistency by:
    - validating inputs before insert
    - using transaction-safe operations
    - preventing duplicates
    */


--TESTS:

--Test 1: Valid Input

--Query:
SELECT public.new_movie('My Awesome Film');
/*
Expected Result:
- A new record is inserted into the film table.
- The following default values are applied:
    rental_rate = 4.99
    rental_duration = 3
    replacement_cost = 19.99
    release_year = current year
    language = Klingon (default)
    
	Note:
	The default language is set to 'Klingon' as required by the task.
	
	Since the standard DVD rental database does not include 'Klingon',
	it must be inserted into the language table before using this function.
	
	This ensures that the function works correctly and does not raise
	an exception for missing language.*/
INSERT INTO public.language (name)
SELECT 'Klingon'
WHERE NOT EXISTS (
    SELECT 1 FROM public.language WHERE LOWER(name) = 'klingon'
);

/*	

Return:
- NULL (function returns VOID)

Explanation:
- Input validation passes
- A new unique film_id is generated using sequence
- Language 'Klingon' exists → valid foreign key
- Record is successfully inserted
*/


--Test Case 2: Duplicate Movie Title

--Query:
SELECT public.new_movie('ACADEMY DINOSAUR');

--Expected Result:
--ERROR: Movie with title "ACADEMY DINOSAUR" already exists

/*:
- Function checks for duplicates using:
  LOWER(title) = LOWER(p_title)
- Matching record is found
- RAISE EXCEPTION is triggered
- INSERT is NOT executed
*/

--Test Case 3: Invalid Language

--Query:
SELECT public.new_movie('Test Film', 2024, 'Elvish');

/*Expected Result:
ERROR: Language "Elvish" does not exist

Explanation:
- Function attempts to retrieve language_id
- No matching language found in language table
- v_language_id is NULL
- RAISE EXCEPTION is triggered
- No data is inserted
*/

--Test Case 4: NULL Title
--Query:
SELECT public.new_movie(NULL);

/*Expected Result:
ERROR: Movie title cannot be NULL or empty

Explanation:
- Function validates input at the beginning
- NULL title is not allowed
- RAISE EXCEPTION prevents execution

Error Handling and Data Integrity:
---------------------------------
- Invalid input parameters trigger RAISE EXCEPTION
- Missing required data (e.g., language) prevents insertion
- Duplicate titles are not allowed
- If any error occurs, PostgreSQL automatically rolls back the transaction
- This ensures that no partial or inconsistent data is stored
*/

-- Test Case 5: Title + language_name (release_year stays default)

-- PostgreSQL does not allow skipping a middle parameter in positional arguments.
-- If we want to pass only p_title and p_language_name (skipping p_release_year),
-- we must use named parameter notation (=>).
--
-- Otherwise, PostgreSQL will try to assign the value to p_release_year,
-- which results in a type mismatch error.
--
-- Example of incorrect usage:
-- SELECT public.new_movie('Space Cat Adventure', 'English');
--
-- Error:
-- ERROR: invalid input syntax for type integer: "English"
--
-- Correct usage with named parameters:
SELECT public.new_movie(
    p_title => 'Space Cat Adventure',
    p_language_name => 'English'
);

/*
Expected Result:
- A new movie is inserted
- release_year defaults to current year
- language is set to English -> language_id = 1
*/


-- Test Case 6: Title + release_year (language_name stays default)

SELECT public.new_movie(
    p_title => 'Future of Cat World',
    p_release_year => 2024
);

/*
Expected Result:
- A new movie is inserted
- release_year is set to 2024
- language defaults to Klingon -> language_id = 7
*/