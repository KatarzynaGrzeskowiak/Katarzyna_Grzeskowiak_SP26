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

SELECT public.film.title
FROM public.film
INNER JOIN public.film_category
    ON public.film.film_id = public.film_category.film_id
INNER JOIN public.category
    ON public.film_category.category_id = public.category.category_id
WHERE public.film.release_year BETWEEN 2017 AND 2019
  AND public.film.rental_rate > 1
  AND public.category.name = 'Animation'
  AND public.film.rating = 'G'
ORDER BY public.film.title;

-- Advantages of JOIN:
-- - Efficient for well-indexed tables
-- - Clear and widely understood
-- - Easy to extend with more filters or tables
-- Disadvantages:
-- - Can be complex for very large queries with many tables
-- - May involve more resource usage if not indexed


-- Solution using CTE

WITH animation_films AS (
    SELECT public.film.film_id,
           public.film.title,
           public.film.release_year,
           public.film.rental_rate
    FROM public.film
    INNER JOIN public.film_category
        ON public.film.film_id = public.film_category.film_id
    INNER JOIN public.category
        ON public.film_category.category_id = public.category.category_id
    WHERE public.category.name = 'Animation'
    	AND public.film.rating = 'G'
)
SELECT animation_films.title
FROM animation_films
WHERE animation_films.release_year BETWEEN 2017 AND 2019
  AND animation_films.rental_rate > 1
ORDER BY animation_films.title;

-- Advantages of CTE:
-- - Improves readability for complex queries
-- - Can be reused in multiple parts of a query
-- - Easier to debug step by step
-- Disadvantages:
-- - May be materialized (historically in PostgreSQL), slightly slower
-- - More verbose than simple JOIN



-- Solution using Subquery

SELECT public.film.title
FROM public.film
WHERE public.film.release_year BETWEEN 2017 AND 2019
  AND public.film.rental_rate > 1
  AND public.film.film_id IN (
      SELECT public.film_category.film_id
      FROM public.film_category
      INNER JOIN public.category
          ON public.film_category.category_id = public.category.category_id
      WHERE public.category.name = 'Animation'
      	AND public.film.rating = 'G'
  )
ORDER BY public.film.title;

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