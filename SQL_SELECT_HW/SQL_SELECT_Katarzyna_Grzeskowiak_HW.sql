-- Task 1.1:
--The marketing team needs a list of animation movies between 2017 and 2019 to promote family-friendly content in an upcoming season in stores. 
--Show all animation movies released during this period with rate more than 1, sorted alphabetically

-- Assumptions:
-- 1. Animation movies are identified by public.category.name = 'Animation'
-- 2. Release period is public.film.release_year BETWEEN 2017 AND 2019
-- 3. Rental rate filter is public.film.rental_rate > 1
-- 4. Full schema names are required (no aliases)
-- 5. JOINs are INNER JOINs to ensure only films with a category are included
-- 6.Rating for family frendly content: 'G' -> 'All Ages'. 
-- Other rating meaning:
--		'PG-13'-> 'Inappropriate for Children Under 13' 
--		'R'->'Children Under 17 Require Accompanying Adult' 
--		'NC-17'->'Inappropriate for Children Under 17' 
-- 		'PG'-> 'Parental Guidance Suggested'.

-- Solution using JOIN:

SELECT f.title
FROM public.film f
INNER JOIN public.film_category fc
    ON f.film_id = fc.film_id
INNER JOIN public.category c
    ON fc.category_id = c.category_id
WHERE f.release_year BETWEEN 2017 AND 2019
  AND f.rental_rate > 1
  AND LOWER(c.name) = 'animation'
  AND f.rating = 'G'
ORDER BY f.title;

-- Advantages of JOIN:
-- - Efficient for well-indexed tables
-- - Clear and widely understood
-- - Easy to extend with more filters or tables
-- Disadvantages:
-- - Can be complex for very large queries with many tables
-- - May involve more resource usage if not indexed


-- Solution using CTE

WITH animation_films AS (
    SELECT f.film_id,
           f.title,
           f.release_year,
           f.rental_rate
    FROM public.film f
    INNER JOIN public.film_category fc
        ON f.film_id = fc.film_id
    INNER JOIN public.category c
        ON fc.category_id = c.category_id
    WHERE LOWER(c.name) = 'animation'
      AND f.rating = 'G'
)
SELECT af.title
FROM animation_films af
WHERE af.release_year BETWEEN 2017 AND 2019
  AND af.rental_rate > 1
ORDER BY af.title;

-- Advantages of CTE:
-- - Improves readability for complex queries
-- - Can be reused in multiple parts of a query
-- - Easier to debug step by step
-- Disadvantages:
-- - May be materialized (historically in PostgreSQL), slightly slower
-- - More verbose than simple JOIN



-- Solution using Subquery

SELECT f.title
FROM public.film f
WHERE f.release_year BETWEEN 2017 AND 2019
  AND f.rental_rate > 1
  AND f.film_id IN (
      SELECT fc.film_id
      FROM public.film_category fc
      INNER JOIN public.category c
          ON fc.category_id = c.category_id
      WHERE LOWER(c.name) = 'animation'
        AND f.rating = 'G'
  )
ORDER BY f.title;

-- Advantages of Subquery:
-- - Simple for small queries
-- - No multiple JOINs in main SELECT
-- Disadvantages:
-- - Can be less efficient on large tables
-- - Harder to extend or reuse compared to CTE

-----------------------------------------------------------
-- Production recommendation:
-- I would use the JOIN solution in production because:
-- 1. Efficient on indexed tables
-- 2. Clear relationships between tables
-- 3. Easy to maintain and extend
-- CTE is preferred for more complex queries or when intermediate results need to be reused.
-- Subquery is acceptable for small or simple queries but can be slower on large datasets.

--------------------------------------------------------------------------------------------------

-- Task 1.2:
--The finance department requires a report on store performance to assess profitability and plan resource allocation for stores after March 2017. 
--Calculate the revenue earned by each rental store after March 2017 (since April) (include columns: address and address2 – as one column, revenue)

-- Assumptions:
-- Revenue is defined as the sum of payment amounts.
-- Store revenue is calculated based on payments handled by staff assigned to a store.
-- Address of the store is taken from the address table via store table.
-- Only payments from April 1st 2017 onwards are included.
-- payment → rental → inventory → store


-- Solution using JOIN:
SELECT 
	a.address_id,
    CONCAT(a.address, ' ', a.address2) AS full_address,
    SUM(p.amount) AS revenue
FROM public.payment p
INNER JOIN public.rental r 
    ON p.rental_id = r.rental_id
INNER JOIN public.inventory i 
    ON r.inventory_id = i.inventory_id
INNER JOIN public.store s 
    ON i.store_id = s.store_id
INNER JOIN public.address a 
    ON s.address_id = a.address_id
WHERE p.payment_date >= DATE '2017-04-01'
GROUP BY a.address_id

-- Advantages:

-- - Simple and straightforward implementation
-- - Efficient for small to medium datasets
-- - Easy to write and test

-- Disadvantages:

-- - Harder to read and maintain when many tables are involved
-- -Easy to make mistakes with joins in complex queries


-- Solution using CTE:
-- Uses WITH clause to compute revenue per store first, then joins for address.
-- INNER JOIN ensures only stores with revenue are included.

WITH revenue_per_store AS (
    SELECT 
        s.store_id,
        SUM(p.amount) AS revenue
    FROM public.payment p
    INNER JOIN public.rental r 
        ON p.rental_id = r.rental_id
    INNER JOIN public.inventory i 
        ON r.inventory_id = i.inventory_id
    INNER JOIN public.store s 
        ON i.store_id = s.store_id
    WHERE p.payment_date >= DATE '2017-04-01'
    GROUP BY s.store_id
)

SELECT 
	a.address_id,
    CONCAT(a.address, ' ', a.address2) AS full_address,
    r.revenue
FROM revenue_per_store r
INNER JOIN public.store s
    ON r.store_id = s.store_id
INNER JOIN public.address a
    ON s.address_id = a.address_id;

-- Advantages:
-- - Very readable and modular
-- - Clear separation of logic: first aggregation, then joins
-- - Easy to extend or modify in the future
-- - Facilitates debugging and testing

--Disadvantages:
-- - Slightly more verbose syntax
-- - In some databases, CTE may have slightly worse performance than a simple JOIN
-- - Slightly more “boilerplate” than subquery or JOIN


-- Solution using Subquery:
-- Aggregates revenue per store in a subquery, then joins to get address.
-- INNER JOIN used to include only stores with revenue

SELECT 
	a.address_id,
    CONCAT(a.address, ' ', a.address2) AS full_address,
    sub.revenue
FROM public.address a
INNER JOIN public.store s
    ON s.address_id = a.address_id
INNER JOIN (
    SELECT 
        s.store_id,
        SUM(p.amount) AS revenue
    FROM public.payment p
    INNER JOIN public.rental r 
        ON p.rental_id = r.rental_id
    INNER JOIN public.inventory i 
        ON r.inventory_id = i.inventory_id
    INNER JOIN public.store s 
        ON i.store_id = s.store_id
    WHERE p.payment_date >= DATE '2017-04-01'
    GROUP BY s.store_id
) sub
    ON sub.store_id = s.store_id;

--Advantages:
-- - Separates aggregation logic (sum of revenue) from the rest of the query
-- - Easier to debug aggregation and joins separately
-- - Result of subquery can be reused in other parts of the query

--Disadvantages:
-- - More complex syntax
-- - Potentially worse performance on large datasets
-- - Less readable than JOIN for simple queries


--Production Recommendation:
--The CTE solution is recommended for production because it provides the best readability, maintainability, and modularity.
--JOIN can be used for simple queries when maximum simplicity and performance are required on small/medium datasets.
--Subquery is useful if you want to clearly separate aggregation logic, but it is less readable than CTE.


-- Task 1.3:
--The marketing department in our stores aims to identify the most successful actors since 2015 to boost customer interest in their films.
--Show top-5 actors by number of movies (released after 2015) they took part in (columns: first_name, last_name,
--number_of_movies, sorted by number_of_movies in descending order)


-- Assumptions and explanation:
-- - We consider "movies released since 2015" as films with release_year >= 2015 (from the film table).
-- - To get the actors, we join the film_actor table to the actor table to retrieve first_name and last_name.
-- - Each row in film_actor represents one actor appearing in one film, so counting rows gives the number of movies per actor.
-- - actor_id is included in the GROUP BY clause to ensure correct aggregation, 
--   especially if multiple actors share the same first_name and last_name.
-- - Only actors who have participated in at least one movie released since 2015 are included in the result set.
-- - The final output shows columns: first_name, last_name, number_of_movies, sorted by number_of_movies in descending order.

-- Solution using JOIN:
SELECT 
	a.first_name, 
	a.last_name,
	COUNT(*) AS number_of_movies
FROM public.film f 
INNER JOIN public.film_actor fa 
	ON f.film_id = fa.film_id
INNER JOIN public.actor a 
	ON fa.actor_id = a.actor_id
WHERE f.release_year >= 2015
GROUP BY a.actor_id
ORDER BY number_of_movies DESC
LIMIT 5


--Advantages:
--Fast execution on most database systems.
--Simple, readable, and standard SQL.
--Aggregation is straightforward with GROUP BY.
--Easy to understand and maintain for small/medium queries.

--Disadvantages:
--Can become complex and harder to read with many joins.
--Less modular; difficult to reuse intermediate results in other queries.
--All filtering and aggregation must be done in one query.


-- Solution using CTE:

WITH actor_movies AS (
    -- Step 1: Get all actor-film pairs for movies released since 2015
    SELECT
    	a.actor_id,
        a.first_name,
        a.last_name
    FROM public.film f
    INNER JOIN public.film_actor fa
        ON f.film_id = fa.film_id
    INNER JOIN public.actor a
        ON fa.actor_id = a.actor_id
    WHERE f.release_year >= 2015
)
-- Step 2: Aggregate number of movies per actor
SELECT 
    first_name,
    last_name,
    COUNT(*) AS number_of_movies
FROM actor_movies
GROUP BY actor_id, first_name, last_name
ORDER BY number_of_movies DESC
LIMIT 5;


--Advantages:
--Improves readability by breaking query into logical steps.
--Allows reusing the intermediate CTE in multiple parts of a query.
--Easy to extend for more complex business logic.
--Makes debugging and testing simpler.

--Disadvantages:
--Slightly more resource-intensive on some databases.
--On very large datasets, some database engines may not optimize CTEs as efficiently as direct joins.
--Can be overkill for very simple queries.


-- Solution using Subquery:

SELECT 
    a.first_name,
    a.last_name,
    am.number_of_movies
FROM public.actor a
INNER JOIN (
    -- Subquery: count number of movies per actor
    SELECT 
        fa.actor_id,
        COUNT(*) AS number_of_movies
    FROM public.film_actor fa
    INNER JOIN public.film f
        ON fa.film_id = f.film_id
    WHERE f.release_year >= 2015
    GROUP BY fa.actor_id
) am
    ON a.actor_id = am.actor_id
ORDER BY am.number_of_movies DESC
LIMIT 5;

--Advantages:
-- - Intuitive for per-row calculations or actor-specific filters.
-- - Can sometimes simplify complex filtering logic without multiple joins.

--Disadvantages:
-- - Correlated subqueries can be very slow on large datasets.
-- - Less readable compared to JOIN or CTE for aggregation tasks.
-- - Harder to maintain and extend.

--Production Recommendation:
-- - Recommended: JOIN or CTE
-- - JOIN is usually faster and simpler, perfect for this kind of aggregation.
--CTE is preferred if the query grows in complexity or if the intermediate result is reused.
--Not recommended: correlated subqueries for large datasets due to potential performance issues.
-- To ensure consistent and deterministic results, especially when multiple actors have the same number of movies,
-- additional sorting criteria should be included in the ORDER BY clause.
-- Without this, different query approaches (JOIN, CTE, subquery) may return different actors in case of ties.
-- Therefore, it is recommended to extend ORDER BY with secondary columns, such as last_name and first_name,
-- to guarantee stable and repeatable results.
/*ORDER BY 
    number_of_movies DESC,
    a.last_name ASC,
    a.first_name ASC*/


-- Task 1.4:
--The marketing team needs to track the production trends of Drama, Travel, and Documentary films to inform genre-specific marketing strategies. 
--Show number of Drama, Travel, 
--Documentary per year (include columns: release_year, number_of_drama_movies, number_of_travel_movies, number_of_documentary_movies), 
--sorted by release year in descending order. Dealing with NULL values is encouraged)

--Assumptions:
-- - One film can belong to multiple categories.
-- - We are only interested in the categories: Drama, Travel, Documentary.
-- - If a film does not belong to a category, it should still appear in the result set with a count of 0.
-- - release_year comes from the film table.
-- - Each film is counted at most once per category.
-- - NULL values should be handled correctly (i.e., count = 0 if no movies exist in that category for a year).
-- - The schema prefix public. is used for all tables.


-- Solution using JOIN:

SELECT 
    f.release_year,

    COUNT(CASE WHEN LOWER(c.name) = 'drama' THEN 1 END) AS number_of_drama_movies,
    COUNT(CASE WHEN LOWER(c.name) = 'travel' THEN 1 END) AS number_of_travel_movies,
    COUNT(CASE WHEN LOWER(c.name) = 'documentary' THEN 1 END) AS number_of_documentary_movies

FROM public.film f

-- LEFT JOIN: We preserve all films, even those without assigned categories
LEFT JOIN public.film_category fc  
    ON f.film_id = fc.film_id

-- LEFT JOIN: if out of category → NULL
LEFT JOIN public.category c 
    ON fc.category_id = c.category_id 

GROUP BY f.release_year
ORDER BY f.release_year DESC

-- Advantages:
-- - Efficient with proper indexing (joins on foreign keys).
-- - Readable and easy to extend with additional columns.
-- - Works well for aggregating multiple categories into separate columns using conditional aggregation.

-- Disadvantages:
-- - Slightly more complex logic (CASE statements).
-- - Can produce duplicates if joins are not done carefully.
-- - LEFT JOIN must be handled correctly to preserve all films.


-- Solution using CTE:

WITH category_counts AS (
    SELECT f.release_year,
           LOWER(c.name) AS category_name,
           COUNT(*) AS count_per_category
    FROM public.film f
    LEFT JOIN public.film_category fc ON f.film_id = fc.film_id
    LEFT JOIN public.category c 
           ON fc.category_id = c.category_id AND LOWER(c.name) IN ('drama','travel','documentary')
    GROUP BY f.release_year, LOWER(c.name)
)
SELECT release_year,
       COALESCE(MAX(CASE WHEN category_name = 'drama' THEN count_per_category END), 0) AS number_of_drama_movies,
       COALESCE(MAX(CASE WHEN category_name = 'travel' THEN count_per_category END), 0) AS number_of_travel_movies,
       COALESCE(MAX(CASE WHEN category_name = 'documentary' THEN count_per_category END), 0) AS number_of_documentary_movies
FROM category_counts
GROUP BY release_year
ORDER BY release_year DESC;

-- Advantages
-- - Improves readability by breaking query into logical steps.
-- - Easier to debug intermediate results.
-- - Can be reused in multiple parts of the query if needed.

-- Disadvantages
-- - Slightly higher overhead compared to a single join query.
-- - May be less performant on very large datasets if not indexed properly.
-- - More verbose than simple JOIN + CASE solution.


-- Solution using Subquery:

SELECT 
    f.release_year,

    -- Count Drama movies per year
    (SELECT COUNT(*)
     FROM public.film f2
     JOIN public.film_category fc2 ON f2.film_id = fc2.film_id
     JOIN public.category c2 ON fc2.category_id = c2.category_id
     WHERE LOWER(c2.name) = 'drama' AND f2.release_year = f.release_year
    ) AS number_of_drama_movies,

    -- Count Travel movies per year
    (SELECT COUNT(*)
     FROM public.film f2
     JOIN public.film_category fc2 ON f2.film_id = fc2.film_id
     JOIN public.category c2 ON fc2.category_id = c2.category_id
     WHERE LOWER(c2.name) = 'travel' AND f2.release_year = f.release_year
    ) AS number_of_travel_movies,

    -- Count Documentary movies per year
    (SELECT COUNT(*)
     FROM public.film f2
     JOIN public.film_category fc2 ON f2.film_id = fc2.film_id
     JOIN public.category c2 ON fc2.category_id = c2.category_id
     WHERE LOWER(c2.name) = 'documentary' AND f2.release_year = f.release_year
    ) AS number_of_documentary_movies

FROM (SELECT DISTINCT release_year FROM public.film) f
ORDER BY f.release_year DESC;

--Advantages
-- - Very explicit — each subquery handles a single category.
-- - Easy to understand for someone unfamiliar with CASE/aggregation pivoting.

--Disadvantages
-- - Performance can be poor on large datasets (multiple subqueries executed per film).
-- - Less elegant and less maintainable if categories increase.
-- - Harder to extend dynamically for more categories.



--Production Recommendation:
--Use the JOIN with conditional aggregation (CASE WHEN) approach.

--Why:
--Most performant for large datasets because it uses only a single scan and joins.
--Easy to maintain and extend.
--Aggregation logic is straightforward, especially when pivoting multiple categories into columns.
--LEFT JOIN ensures all films are preserved, satisfying the business requirement.
--CTE is nice for readability/debugging, but adds overhead.
--Subquery approach is fine for small datasets but does not scale well.


--Task 2.1:

--The HR department aims to reward top-performing employees in 2017 with bonuses to recognize their contribution to stores revenue. 
--Show which three employees generated the most revenue in 2017? 

--Assumptions: 
-- - staff could work in several stores in a year, please indicate which store the staff worked in (the last one);
-- - if staff processed the payment then he works in the same store; 
-- - take into account only payment_date

-- Solution using JOIN:

 --I'm not able to solve this task correctly using only JOINs

--The task requires:
-- -Calculating the total revenue per employee for 2017.
-- - Identifying the store of their last payment in 2017.
-- - Showing the top 3 employees by revenue.

--If we try to do this using only JOINs, without CTEs or subqueries, we encounter a fundamental limitation:
-- To find the last payment per employee, we need to know which payment_id (or payment_date) is the maximum for that staff member.
-- Standard JOINs alone cannot calculate a “MAX per group” without using either:
-- A subquery to get the last payment per employee, or
-- A CTE, or
-- A window function (which is explicitly forbidden in this task).
-- What happens if we try JOIN-only:
-- We can sum revenue for each employee using JOINs.
-- But when joining to rental → inventory to get the store, we cannot guarantee that the store corresponds to the last payment.
-- If the employee had multiple payments in different stores, the query might pick any of the stores, leading to incorrect results.
-- Conclusion:
--
--It is not possible to correctly solve this task using only JOINs, because finding the last payment per employee requires either a CTE or a subquery.
--JOIN-only queries can calculate total revenue, but the “last store” will be unreliable.


-- Task: Top 3 employees generating revenue in 2017 using only JOINs
-- Note: Last store may not be exactly the last payment store

SELECT
    s.staff_id,
    s.first_name,
    s.last_name,
    i.store_id AS store_id,
    SUM(p.amount) AS total_revenue
FROM public.staff s
INNER JOIN public.payment p 
    ON s.staff_id = p.staff_id
LEFT JOIN public.rental rntl 
    ON p.rental_id = rntl.rental_id
LEFT JOIN public.inventory i 
    ON rntl.inventory_id = i.inventory_id
WHERE p.payment_date >= DATE '2017-01-01' 
  AND p.payment_date < DATE '2018-01-01'
GROUP BY s.staff_id, s.first_name, s.last_name, i.store_id
ORDER BY total_revenue DESC
LIMIT 3;


-- Solution using CTE:

-- Step 1: Filter payments only from 2017
WITH payments_2017 AS (
    SELECT *
    FROM public.payment
    WHERE payment_date >= DATE '2017-01-01'
      AND payment_date < DATE '2018-01-01'
),

-- Step 2: Calculate total revenue per staff for 2017
revenue_per_staff AS (
    SELECT staff_id, SUM(amount) AS total_revenue
    FROM payments_2017
    GROUP BY staff_id
),

-- Step 3: Find the last payment per staff (to determine the store)
last_payment AS (
    -- MAX(payment_id) ensures uniqueness if multiple payments are on the same date
    SELECT staff_id, MAX(payment_id) AS last_payment_id
    FROM payments_2017
    GROUP BY staff_id
)

-- Step 4: Combine revenue and last payment to get the correct store
SELECT
    s.staff_id,
    s.first_name,
    s.last_name,
    i.store_id AS last_store_id,  -- Store of the last payment
    r.total_revenue               -- Total revenue in 2017
FROM revenue_per_staff r
JOIN public.staff s ON r.staff_id = s.staff_id
JOIN last_payment lp ON r.staff_id = lp.staff_id
JOIN public.payment p_last ON lp.last_payment_id = p_last.payment_id
LEFT JOIN public.rental rntl ON p_last.rental_id = rntl.rental_id
LEFT JOIN public.inventory i ON rntl.inventory_id = i.inventory_id
ORDER BY r.total_revenue DESC
LIMIT 3;  -- Only the top 3 employees

-- Advantages:
-- - Correctly calculates total revenue and identifies the last store.
-- - Very readable and modular — each CTE represents a clear logical step.
-- - Easy to debug and maintain; you can check intermediate results.
-- - Efficient for queries that may need the same intermediate data multiple times.
-- Disadvantages:
-- - Slightly longer to write than a single query.
-- - Some databases may materialize CTEs, which could increase memory usage for large datasets.
-- - Slightly more complex for very simple aggregations compared to a single JOIN.




-- Solution using Subquery:

SELECT
    s.staff_id,
    s.first_name,
    s.last_name,
    i.store_id AS last_store_id,
    rev.total_revenue
FROM public.staff s
-- Aggregation all payments in 2017 for staff
INNER JOIN (
    SELECT 
        p.staff_id,
        SUM(p.amount) AS total_revenue,
        -- taking last payment for staff
        MAX(p.payment_id) AS last_payment_id
    FROM public.payment p
    WHERE p.payment_date >= DATE '2017-01-01' 
      AND p.payment_date < DATE '2018-01-01'
    GROUP BY p.staff_id
) AS rev ON s.staff_id = rev.staff_id
-- connect last payment to find a store
LEFT JOIN public.payment p_last 
    ON p_last.payment_id = rev.last_payment_id
LEFT JOIN public.rental rntl 
    ON p_last.rental_id = rntl.rental_id
LEFT JOIN public.inventory i 
    ON rntl.inventory_id = i.inventory_id
ORDER BY rev.total_revenue DESC
LIMIT 3;

-- Advantages:
-- - Correctly finds the last store per employee.
-- - Calculates total revenue accurately.
-- - Easy to read and understand.
-- - Efficient for a single-year dataset.

-- Disadvantages:
-- - Slightly more complex than simple JOINs.
-- - Less modular than a CTE if reused multiple times.
-- - Some databases may materialize the subquery, using more memory for large datasets.


--Production Recommendation:
--For this task, I would use the CTE-based solution in production.
--Reasoning:
-- - It guarantees correctness, showing total revenue and the correct last store per employee.
-- - The query is modular and easy to read, making maintenance and future updates simpler.
-- - CTEs make it easier to debug intermediate steps, which is important in a business-critical reporting task like top performers.
-- - Although subqueries can also work, the CTE is clearer and more maintainable when logic grows or additional metrics are added.
-- - JOIN-only approaches are not recommended here because they cannot reliably capture the last store if employees have multiple payments across different stores.


--Task 2.2:
--The management team wants to identify the most popular movies and their target audience age groups to optimize marketing efforts. 
--Show which 5 movies were rented more than others (number of rentals), and what's the expected age of the audience for these movies? 
--To determine expected age please use 'Motion Picture Association film rating system'

/*Rating	Audience Age Group
G -	All ages
PG - Children with parental guidance
PG-13 -Teenagers 13+
R - 17+ with adult
NC-17 - Adults only*/

--Solution using JOIN:

SELECT
    f.film_id,
    f.title,
    COUNT(r.rental_id) AS total_rentals,
    CASE f.rating
        WHEN 'G' THEN 'General audience'
        WHEN 'PG' THEN 'Parental Guidance Suggested'
        WHEN 'PG-13' THEN 'May be inappropriate for children under 13'
        WHEN 'R' THEN 'Under 17 requires accompanying parent or adult guardian'
        WHEN 'NC-17' THEN 'Adults Only'
        ELSE NULL
    END AS expected_audience_age
FROM public.film f
INNER JOIN public.inventory i ON f.film_id = i.film_id
INNER JOIN public.rental r ON i.inventory_id = r.inventory_id
GROUP BY f.film_id, f.title, f.rating
ORDER BY total_rentals DESC
LIMIT 5;


-- Advantages:
-- - Very readable and straightforward for standard table joins.
-- - All operations are in a single query — no extra layers.
-- - Easy to compute aggregates using GROUP BY.

--Disadvantages:
-- - Longer and harder to extend if you add more conditions.
-- - Harder to maintain for complex analyses or multiple stages.
-- - May be less optimal on very large datasets because every table is fully scanned during the JOIN.


-- Solution using CTE:

WITH rental_count AS (
    SELECT 
        f.film_id,
        f.title,
        f.rating,
        COUNT(r.rental_id) AS total_rentals
    FROM public.rental r
    INNER JOIN public.inventory i ON r.inventory_id = i.inventory_id
    INNER JOIN public.film f ON i.film_id = f.film_id
    GROUP BY f.film_id, f.title, f.rating
)
SELECT
    rc.film_id,
    rc.title,
    rc.total_rentals,
    CASE rc.rating
        WHEN 'G' THEN 'General audience'
        WHEN 'PG' THEN 'Parental Guidance Suggested'
        WHEN 'PG-13' THEN 'May be inappropriate for children under 13'
        WHEN 'R' THEN 'Under 17 requires accompanying parent or adult guardian'
        WHEN 'NC-17' THEN 'Adults Only'
        ELSE NULL
    END AS expected_audience_age
FROM rental_count rc
ORDER BY rc.total_rentals DESC
LIMIT 5;

-- Advantages:
-- - Very readable, especially for breaking logic into parts.
-- - The CTE (rental_count) can be reused in further queries or calculations.
-- - Great for large or complex queries; easier to maintain.

-- Disadvantages:
-- - Can be overkill for simple queries.
-- - Some databases may not optimize CTEs as efficiently as subqueries, potentially slower on huge datasets.

-- Solution using Subquery:

--CASE maps rating to expected audience age.
--Outer query joins film to get title and rating.
--Subquery film_rentals calculates total rentals per film.


SELECT
    f.film_id,
    f.title,
    film_rentals.total_rentals,
    CASE f.rating
        WHEN 'G' THEN 'General audience'
        WHEN 'PG' THEN 'Parental Guidance Suggested'
        WHEN 'PG-13' THEN 'May be inappropriate for children under 13'
        WHEN 'R' THEN 'Under 17 requires accompanying parent or adult guardian'
        WHEN 'NC-17' THEN 'Adults Only'
        ELSE NULL
    END AS expected_audience_age
FROM public.film f
INNER JOIN (
    SELECT 
        i.film_id,
        COUNT(r.rental_id) AS total_rentals
    FROM public.rental r
    INNER JOIN public.inventory i ON r.inventory_id = i.inventory_id
    GROUP BY i.film_id
) AS film_rentals ON f.film_id = film_rentals.film_id
ORDER BY film_rentals.total_rentals DESC
LIMIT 5;


-- Advantages:
-- - Works well for simple aggregations.
-- - Keeps the main query short and clean.
-- - In some databases, subquery can be more efficient as it may only run once.

-- Disadvantages:
-- - Harder to extend with multiple analyses in the same query.
-- - Less intuitive for complex JOIN scenarios compared to CTEs.

--Production Recommendation
-- - Readability & maintainability: For reporting or multi-step queries, CTE is preferred.
-- - Performance & simplicity: For small/medium datasets with straightforward aggregation, JOIN or subquery works well.
-- - Consistent sorting: Currently, all queries sort by total_rentals DESC. In production, it’s better to define a secondary sort key (e.g., film_id) 
-- to ensure deterministic results when multiple films have the same rental count:
-- ORDER BY total_rentals DESC, f.film_id ASC
-- This guarantees the same ordering each time and avoids inconsistent results.


-- Task 3:

--Which actors/actresses didn't act for a longer period of time than the others? 
--The stores’ marketing team wants to analyze actors' inactivity periods to select those with notable career breaks for targeted promotional campaigns, 
--highlighting their comebacks or consistent appearances to engage customers with nostalgic or reliable film stars

--The task can be interpreted in various ways, and here are a few options (provide solutions for each one):
--V1: gap between the latest release_year and current year per each actor;
--V2: gaps between sequential films per each actor;

-- Assumptions:
-- 1. Tables exist in the "public" schema:
--    - public.actor(actor_id, first_name, last_name)
--    - public.film_actor(actor_id, film_id)
--    - public.film(film_id, title, description, release_year)
-- 2. Each actor can appear in zero or more films.
-- 3. release_year is stored as an integer representing the year of the film release.
-- 4. For V1: inactivity is defined as the gap between the latest film release and the current year.
-- 5. For V2: the longest career break is defined as the largest gap between consecutive films.
-- 6. Sequential gaps in V2 are calculated by identifying the next film after each film (no window functions allowed).
-- 7. IIDs (actor_id, film_id) are dynamically retrieved from the tables — no hardcoded IDs.
-- 8. JOIN types are explicitly specified: 
--    - INNER JOIN ensures only actors with films are included in calculations.
-- 9. Queries use column names in GROUP BY/ORDER BY for clarity and maintainability.
-- 10. The business goal: marketing team wants to target actors with notable inactivity or career breaks.
-- 11. If an actor has only one film, their V2 gap is ignored since there is no sequential film to measure a gap.

-- V1 Solution using JOIN:

SELECT 
    a.actor_id,
    a.first_name,
    a.last_name,
    EXTRACT(YEAR FROM CURRENT_DATE) - MAX(f.release_year) AS inactivity_years
FROM public.actor a
INNER JOIN public.film_actor fa 
    ON a.actor_id = fa.actor_id
INNER JOIN public.film f 
    ON fa.film_id = f.film_id
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY inactivity_years DESC
LIMIT 1


-- Using only JOINs, we can identify the top result with LIMIT 1, but this returns only one row and excludes other actors with the same maximum inactivity period

-- Advantages:
-- 1. Simple and readable: standard JOINs, easy to understand for devs.
-- 2. Efficient: aggregates directly in the main query.
-- 3. Minimal resource usage: no intermediate storage or subqueries.

-- Disadvantages:
-- 1. All logic in one query: may become harder to maintain if additional calculations are needed.
-- 2. No reusability: cannot easily reuse MAX(f.release_year) for other calculations.
-- Production recommendation: Suitable for production if the task is simple and only requires inactivity calculation. Efficient and straightforward.
-- Using LIMIT 1 returns only a single actor and ignores cases where multiple actors share the same maximum inactivity period (ties).


-- V1 Solution using CTE:

WITH latest_film AS (
    SELECT 
        a.actor_id,
        a.first_name,
        a.last_name,
        MAX(f.release_year) AS last_year
    FROM public.actor a
    INNER JOIN public.film_actor fa 
        ON a.actor_id = fa.actor_id
    INNER JOIN public.film f 
        ON fa.film_id = f.film_id
    GROUP BY a.actor_id, a.first_name, a.last_name
),
	longest_period AS(
	SELECT MAX(EXTRACT(YEAR FROM CURRENT_DATE) - last_year) AS max_inactivity
	FROM latest_film
)

SELECT 
    actor_id,
    first_name,
    last_name,
    EXTRACT(YEAR FROM CURRENT_DATE) - last_year AS inactivity_years
FROM latest_film
CROSS JOIN longest_period lp
WHERE EXTRACT(YEAR FROM CURRENT_DATE) - last_year = lp.max_inactivity
ORDER BY inactivity_years DESC;


--CROSS JOIN is used to attach a single aggregated value to all rows for comparison.

-- Advantages:
-- 1. Modular and readable: CTE separates aggregation from final calculation.
-- 2. Easier to maintain and extend: e.g., additional metrics can be added in CTE.
-- 3. Good for debugging: intermediate result (latest_film) can be inspected.
-- Disadvantages:
-- 1. Slightly more resource usage: CTE may create a temporary intermediate result.
-- 2. Performance can be slightly lower than a single JOIN query in very large datasets.
-- Production recommendation: Recommended if future extensions are expected or intermediate results are useful for reporting.



-- V1 Solution using Subquery:


-- Goal: Find actors with the longest inactivity period (V1) using subquery

SELECT 
    a.actor_id,
    a.first_name,
    a.last_name,

    -- Calculate inactivity as difference between current year and latest film year per actor
    EXTRACT(YEAR FROM CURRENT_DATE) - (
        SELECT MAX(f.release_year)
        FROM public.film_actor fa
        INNER JOIN public.film f 
            ON fa.film_id = f.film_id
        WHERE fa.actor_id = a.actor_id
    ) AS inactivity_years

FROM public.actor a

-- Filter only actors whose inactivity equals the global maximum inactivity
WHERE EXTRACT(YEAR FROM CURRENT_DATE) - (
        -- Latest film year for current actor
        SELECT MAX(f.release_year)
        FROM public.film_actor fa
        INNER JOIN public.film f 
            ON fa.film_id = f.film_id
        WHERE fa.actor_id = a.actor_id
    ) = (
        -- Global maximum inactivity across all actors
        SELECT MAX(EXTRACT(YEAR FROM CURRENT_DATE) - max_year)
        FROM (
            -- Subquery: get latest film year per actor
            SELECT 
                fa.actor_id, 
                MAX(f.release_year) AS max_year
            FROM public.film_actor fa
            INNER JOIN public.film f 
                ON fa.film_id = f.film_id
            GROUP BY fa.actor_id
        ) t
)

-- Order results (optional, all rows will have the same value anyway)
ORDER BY inactivity_years DESC;




-- Advantages:
-- 1. Encapsulates calculation per actor: each row calculates inactivity independently.
-- 2. Clear logical mapping: subquery directly retrieves the max release_year for each actor.
-- Disadvantages:
-- 1. Performance: correlated subqueries run per actor, can be slow on large datasets.
-- 2. Less readable than JOIN or CTE for complex queries.
-- 3. Harder to extend: adding additional metrics requires repeating subqueries.
-- Production recommendation: Not ideal for large production databases. Use for small datasets or quick ad-hoc queries.


-- -----------------------------
-- Production Recommendation Summary
-- -----------------------------
-- 1. For small datasets or one-off analysis: JOIN solution is simplest and efficient.
-- 2. For maintainable, extendable code with possible further metrics: CTE is preferred.
-- 3. Avoid correlated subquery in production on large datasets due to performance issues.

-- V2 Join:
--Explanation / Assumptions:
-- 1. It is NOT possible to correctly calculate the longest gap between consecutive films 
--    using only JOINs in standard SQL without either a CTE or a subquery.
-- 2. The reason is that to compute the gap between consecutive films, we need to know 
--    the next film after each current film.
-- 3. If we only join all films of the same actor where f2.release_year > f1.release_year, 
--    this includes all future films, not just the immediate next one.
-- 4. Using MAX(f2.release_year - f1.release_year) in that scenario will incorrectly 
--    calculate the difference between the first and last film, rather than the true 
--    consecutive gap.
-- 5. Therefore, to accurately compute the longest gap between consecutive films for each actor, 
--    we must use either:
--       - a subquery (to find the minimum release_year greater than the current film), or
--       - a CTE (to determine the next film per actor).
-- 6. Any attempt to do this purely with JOINs will produce incorrect results for actors 
--    with more than two films.

-- Solution with CTE:

-- Task: Find the longest gap between consecutive films for all actors
-- V2 using CTE and join approach (no window functions)

-- CTE 1: unique film years per actor
WITH actor_films AS (
    SELECT DISTINCT 
        a.actor_id,
        a.first_name,
        a.last_name,
        f.release_year
    FROM public.actor a
    JOIN public.film_actor fa ON a.actor_id = fa.actor_id
    JOIN public.film f ON fa.film_id = f.film_id
),

next_films AS (
    SELECT 
        af1.actor_id,
        af1.first_name,
        af1.last_name,
        af1.release_year AS current_year,
        MIN(af2.release_year) AS next_year
    FROM actor_films af1
    JOIN actor_films af2 
        ON af1.actor_id = af2.actor_id
       AND af2.release_year > af1.release_year
    GROUP BY af1.actor_id, af1.first_name, af1.last_name, af1.release_year
),

-- NEW: max gap per actor
actor_gaps AS (
    SELECT 
        actor_id,
        first_name,
        last_name,
        MAX(next_year - current_year) AS max_gap
    FROM next_films
    GROUP BY actor_id, first_name, last_name
),

-- NEW: global max gap
longest_gap AS (
    SELECT MAX(max_gap) AS max_gap_value
    FROM actor_gaps
)

-- final: only actors with the longest gap
SELECT 
    ag.actor_id,
    ag.first_name,
    ag.last_name,
    ag.max_gap
FROM actor_gaps ag
CROSS JOIN longest_gap lg
WHERE ag.max_gap = lg.max_gap_value
ORDER BY ag.max_gap DESC;

-- Advantages:
-- 1. Readable and modular: separates preparation of film years (actor_films) 
--    from calculation of next film (next_films).
-- 2. Correctly computes the longest gap between consecutive films.
-- 3. Easy to debug and maintain: each CTE can be inspected independently.
-- 4. Fully dynamic; no hardcoded actor IDs.

-- Disadvantages:
-- 1. Slightly higher memory usage in some DB engines due to materialization.
-- 2. Slightly more complex than a single-query solution.
-- 3. Performance may be slower on very large datasets because of the JOIN inside the CTE.


-- Solution with subquery

SELECT *
FROM (
    SELECT 
        a.actor_id,
        a.first_name,
        a.last_name,
        MAX(f2.release_year - f1.release_year) AS max_gap
    FROM public.actor a
    JOIN public.film_actor fa1 ON a.actor_id = fa1.actor_id
    JOIN public.film f1 ON fa1.film_id = f1.film_id
    JOIN public.film_actor fa2 ON a.actor_id = fa2.actor_id
    JOIN public.film f2 ON fa2.film_id = f2.film_id
    WHERE f2.release_year = (
        -- find next film after current one
        SELECT MIN(f3.release_year)
        FROM public.film_actor fa3
        JOIN public.film f3 ON fa3.film_id = f3.film_id
        WHERE fa3.actor_id = a.actor_id
          AND f3.release_year > f1.release_year
    )
    GROUP BY a.actor_id, a.first_name, a.last_name
) t
WHERE max_gap = (
    -- global maximum gap
    SELECT MAX(max_gap)
    FROM (
        SELECT 
            a.actor_id,
            MAX(f2.release_year - f1.release_year) AS max_gap
        FROM public.actor a
        JOIN public.film_actor fa1 ON a.actor_id = fa1.actor_id
        JOIN public.film f1 ON fa1.film_id = f1.film_id
        JOIN public.film_actor fa2 ON a.actor_id = fa2.actor_id
        JOIN public.film f2 ON fa2.film_id = f2.film_id
        WHERE f2.release_year = (
            SELECT MIN(f3.release_year)
            FROM public.film_actor fa3
            JOIN public.film f3 ON fa3.film_id = f3.film_id
            WHERE fa3.actor_id = a.actor_id
              AND f3.release_year > f1.release_year
        )
        GROUP BY a.actor_id
    ) sub
)
ORDER BY max_gap DESC;

-- Advantages:
-- 1. Single query; no CTE needed.
-- 2. Correctly computes the longest gap between consecutive films.
-- 3. Fully dynamic; works for all actors.

-- Disadvantages:
-- 1. Correlated subquery may run once per film (f1) → slower for large tables.
-- 2. Harder to read and maintain than the CTE version.
-- 3. Less modular; extending logic requires modifying the subquery.



-- Production Recommendation:
-- - Use the CTE version in production for readability, maintainability, and correctness.
-- - Subquery version is acceptable for small to medium datasets but may have performance issues.
-- - Pure JOIN-only solutions without subqueries/CTE are NOT recommended as they cannot 
--   correctly compute consecutive film gaps.
