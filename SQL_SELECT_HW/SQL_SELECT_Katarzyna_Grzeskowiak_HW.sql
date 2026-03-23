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
  AND c.name = 'Animation'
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
    WHERE c.name = 'Animation'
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
      WHERE c.name = 'Animation'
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


-- Solution using JOIN:
SELECT 
    COALESCE(a.address, '') || ' ' || COALESCE(a.address2, '') AS full_address,
    SUM(p.amount) AS revenue
FROM public.payment p
INNER JOIN public.staff st
    ON p.staff_id = st.staff_id
INNER JOIN public.store s
    ON st.store_id = s.store_id
INNER JOIN public.address a
    ON s.address_id = a.address_id
WHERE p.payment_date >= '2017-04-01'
GROUP BY a.address, a.address2;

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
        st.store_id,
        SUM(p.amount) AS revenue
    FROM public.payment p
    INNER JOIN public.staff st
        ON p.staff_id = st.staff_id
    WHERE p.payment_date >= '2017-04-01'
    GROUP BY st.store_id
)

SELECT 
    COALESCE(a.address, '') || ' ' || COALESCE(a.address2, '') AS full_address,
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
    COALESCE(a.address, '') || ' ' || COALESCE(a.address2, '') AS full_address,
    sub.revenue
FROM public.address a
INNER JOIN public.store s
    ON s.address_id = a.address_id
INNER JOIN (
    SELECT 
        st.store_id,
        SUM(p.amount) AS revenue
    FROM public.payment p
    INNER JOIN public.staff st
        ON p.staff_id = st.staff_id
    WHERE p.payment_date >= '2017-04-01'
    GROUP BY st.store_id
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
GROUP BY a.actor_id, a.first_name, a.last_name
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

    COUNT(CASE WHEN c.name = 'Drama' THEN 1 END) AS number_of_drama_movies,
    COUNT(CASE WHEN c.name = 'Travel' THEN 1 END) AS number_of_travel_movies,
    COUNT(CASE WHEN c.name = 'Documentary' THEN 1 END) AS number_of_documentary_movies

FROM public.film f

-- LEFT JOIN: We preserve all films, even those without assigned categories
LEFT JOIN public.film_category fc  
    ON f.film_id = fc.film_id

-- LEFT JOIN: if out of category → NULL
LEFT JOIN public.category c 
    ON fc.category_id = c.category_id 
    AND c.name IN ('Drama', 'Travel', 'Documentary')  --putting the filter in WHERE would exclude films without categories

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
           c.name AS category_name,
           COUNT(*) AS count_per_category
    FROM public.film f
    LEFT JOIN public.film_category fc ON f.film_id = fc.film_id
    LEFT JOIN public.category c 
           ON fc.category_id = c.category_id AND c.name IN ('Drama','Travel','Documentary')
    GROUP BY f.release_year, c.name
)
SELECT release_year,
       COALESCE(MAX(CASE WHEN category_name = 'Drama' THEN count_per_category END), 0) AS number_of_drama_movies,
       COALESCE(MAX(CASE WHEN category_name = 'Travel' THEN count_per_category END), 0) AS number_of_travel_movies,
       COALESCE(MAX(CASE WHEN category_name = 'Documentary' THEN count_per_category END), 0) AS number_of_documentary_movies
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
     WHERE c2.name = 'Drama' AND f2.release_year = f.release_year
    ) AS number_of_drama_movies,

    -- Count Travel movies per year
    (SELECT COUNT(*)
     FROM public.film f2
     JOIN public.film_category fc2 ON f2.film_id = fc2.film_id
     JOIN public.category c2 ON fc2.category_id = c2.category_id
     WHERE c2.name = 'Travel' AND f2.release_year = f.release_year
    ) AS number_of_travel_movies,

    -- Count Documentary movies per year
    (SELECT COUNT(*)
     FROM public.film f2
     JOIN public.film_category fc2 ON f2.film_id = fc2.film_id
     JOIN public.category c2 ON fc2.category_id = c2.category_id
     WHERE c2.name = 'Documentary' AND f2.release_year = f.release_year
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



