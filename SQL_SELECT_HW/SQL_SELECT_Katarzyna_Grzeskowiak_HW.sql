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














