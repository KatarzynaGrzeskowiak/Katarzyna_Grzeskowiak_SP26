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
SELECT COALESCE(public.address.address , '') || ' ' || COALESCE(public.address.address2 , ''),
	sum(public.payment.amount)
FROM public.payment
INNER JOIN public.staff 
	ON public.payment.staff_id = public.staff.staff_id 
INNER JOIN public.store
    ON public.staff.store_id = public.store.store_id
INNER JOIN public.address 
	ON public.store.address_id = public.address.address_id
WHERE public.payment.payment_date >= '2017-04-01'
GROUP BY public.address.address, public.address.address2

-- Advantages of JOIN:
-- - Efficient on indexed tables
-- - Clearly shows relationships between payment, staff, store, and address
-- - Easy to extend (e.g., add store manager info)

-- Disadvantages:
-- - More complex with multiple joins
-- Note: Using aliases (p, s, st, a) would make the query shorter and easier to read, 
-- but full schema names are required for submission.


-- Solution using CTE:




