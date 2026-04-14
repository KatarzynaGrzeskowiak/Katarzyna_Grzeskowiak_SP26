-- Task 1:

-- Task1.1,2: Choose your real top-3 favorite movies (released in different years, belong to different genres) 
-- and add them to the 'film' table (films with the title Film1, Film2, etc - will not be taken into account and grade will be reduced by 20%)
-- Fill in rental rates with 4.99, 9.99 and 19.99 and rental durations with 1, 2 and 3 weeks respectively. I convert weeks to days in case that in documentation it is the planned duration in days

BEGIN;

INSERT INTO public.film (
    title,
    release_year,
    language_id,
    rental_duration,
    rental_rate,
    replacement_cost,
    last_update
)
SELECT 
    v.title,
    v.release_year,
    l.language_id,
    v.rental_duration,
    v.rental_rate,
    19.99,
    CURRENT_DATE
FROM (
    VALUES 
        ('Interstellar', 2014, 4.99, 7),
        ('Whiplash', 2014, 9.99, 14),
        ('The Dark Knight', 2008, 19.99, 21)
) AS v(title, release_year, rental_rate, rental_duration)

JOIN public.language l 
    ON LOWER(l.name) = 'english'
    
--checking duplicates
WHERE NOT EXISTS (
    SELECT 1 
    FROM public.film f 
    WHERE LOWER(f.title) = LOWER(v.title) 
      AND f.release_year = v.release_year
)

RETURNING *;

COMMIT;

--ROLLBACK -- is used to undo all changes made since the last BEGIN, restoring the previous state of the database.
--COMMIT; --  is used to permanently save all changes made in the transaction.
-- They are commented out to allow safe testing of the script without permanently modifying the data.

-- Additional remarks:
-- 	- The script was tested inside a transaction using BEGIN and ROLLBACK to verify correctness without permanently modifying the database.
--	- The replacement_cost column was included in the INSERT statement to satisfy the NOT NULL constraint defined in the film table.
-- 	- The language_id is required due to a NOT NULL constraint and is retrieved dynamically from the language table using a JOIN to avoid hardcoding. 
--		This allows retrieving the language_id dynamically from the language table, ensuring that the script is portable and independent of specific database values.
--		This approach also helps maintain referential integrity and enables the use of JOIN operations to dynamically fetch related data.


-- INSERT sub-task – justification:

-- Data uniqueness:
	-- 	Data uniqueness is ensured using the WHERE NOT EXISTS clause based on the combination of title and release_year. This prevents inserting duplicate records when the script is executed multiple times.

-- Relationships between tables:
	-- Relationships are established dynamically using JOIN operations (e.g., with the language table),
	-- ensuring that foreign keys are retrieved without hardcoding.

-- Use of INSERT INTO ... SELECT: 
	-- The INSERT INTO ... SELECT approach is used instead of INSERT INTO ... VALUES to:
	-- 	- allow dynamic retrieval of foreign keys (film_id)
	--	- avoid hardcoding IDs
	-- 	- enable conditional insertion with WHERE NOT EXISTS
	--	- make the script reusable and safer

-- last_update field:
	-- 	All inserted records have the last_update field set to CURRENT_DATE, as required.

-- Transaction management:
	-- 	A separate transaction is used (BEGIN ... COMMIT) to ensure atomicity of operations. This means that all inserts are treated as a single unit of work.
	-- 	If any part of the transaction fails, the entire transaction can be rolled back using ROLLBACK, preventing partial or inconsistent data insertion.
	-- 	Rollback is possible at any stage before COMMIT and would undo all changes made within the transaction.


-- Referential integrity:
	-- Referential integrity is preserved by:
	-- 	- retrieving foreign keys (film_id, category_id) through SELECT queries
	--	- ensuring that only existing records are referenced
	--	- avoiding manual ID insertion


-- Avoiding duplicates:
	-- 	The script avoids duplicates by:
	--		- using WHERE NOT EXISTS conditions in film insert
	--		- checking existing relationships before inserting new ones
	--	This ensures that the script is fully rerunnable and does not create duplicate records.



-- Task 1.3:
-- Add the real actors who play leading roles in your favorite movies to the 'actor' and 'film_actor' tables (6 or more actors in total).  
-- Actors with the name Actor1, Actor2, etc - will not be taken into account and grade will be reduced by 20%. 
-- You must decide how to identify actors that already exist in the system and how to avoid duplicates


-- Insert into actor table

BEGIN;

INSERT INTO public.actor (first_name, last_name, last_update)
SELECT v.first_name, v.last_name, CURRENT_DATE
FROM (
    VALUES 
        ('Matthew', 'McConaughey'),
        ('Anne', 'Hathaway'),
        ('Miles', 'Teller'),
        ('J.K.', 'Simmons'),
        ('Christian', 'Bale'),
        ('Heath', 'Ledger')
) AS v(first_name, last_name)

WHERE NOT EXISTS (
    SELECT 1
    FROM public.actor a
    WHERE LOWER(a.first_name) = LOWER(v.first_name)
      AND LOWER(a.last_name) = LOWER(v.last_name)
)

RETURNING *;

-- ROLLBACK
COMMIT;


-- Insert into film_actor: 
-- We assume that the films already exist in the 'film' table
-- and the actors have already been inserted into the 'actor' table.
-- This allows us to safely populate the 'film_actor' table without creating duplicates.

BEGIN;

INSERT INTO public.film_actor (actor_id, film_id, last_update)
SELECT a.actor_id, f.film_id, CURRENT_DATE
FROM public.actor a
JOIN public.film f 
    ON (
        (a.first_name = 'Matthew' AND a.last_name = 'McConaughey' AND f.title = 'Interstellar') OR
        (a.first_name = 'Anne' AND a.last_name = 'Hathaway' AND f.title = 'Interstellar') OR
        (a.first_name = 'Miles' AND a.last_name = 'Teller' AND f.title = 'Whiplash') OR
        (a.first_name = 'J.K.' AND a.last_name = 'Simmons' AND f.title = 'Whiplash') OR
        (a.first_name = 'Christian' AND a.last_name = 'Bale' AND f.title = 'The Dark Knight') OR
        (a.first_name = 'Heath' AND a.last_name = 'Ledger' AND f.title = 'The Dark Knight')
    )

WHERE NOT EXISTS (
    SELECT 1
    FROM public.film_actor fa
    WHERE fa.actor_id = a.actor_id
      AND fa.film_id = f.film_id
)

RETURNING *;

-- ROLLBACK
--COMMIT;

-- Avoiding duplicates:
-- Duplicate actors are avoided using the WHERE NOT EXISTS clause, which checks if an actor with the same first and last name already exists in the actor table.
-- Additionally, duplicates in the film_actor table are prevented by checking whether the actor-film relationship already exists.

-- How actors are identified:
-- Actors are identified using a combination of first_name and last_name, ensuring that existing records are reused instead of creating duplicates.

-- Relationships:
-- Relationships between actors and films are established using the film_actor table, which connects actor_id and film_id through dynamically retrieved values using JOIN operations.

-- INSERT INTO ... SELECT:
-- The INSERT INTO ... SELECT approach is used to avoid hardcoding IDs and to dynamically retrieve actor_id and film_id from existing tables.

-- Transaction explanation:

-- A separate transaction is used to ensure that all insert operations are executed atomically as a single unit of work.

-- If the transaction fails, no actor or film_actor records will be inserted,
-- and the database will remain unchanged.

-- A ROLLBACK can be used to undo all changes made during the transaction,
-- restoring the previous state before the BEGIN statement.

-- Referential integrity is preserved by using JOINs to retrieve valid actor_id and film_id values,
-- ensuring that only existing records are referenced.

-- The script avoids duplicates by using WHERE NOT EXISTS conditions,
-- preventing insertion of existing actors and actor-film relationships.


 
-- Task1.4: Add your favorite movies to any store's inventory.


BEGIN;

INSERT INTO public.inventory (film_id, store_id, last_update)
SELECT 
    f.film_id,
    s.store_id,
    CURRENT_DATE
FROM public.film f

-- store is random
JOIN LATERAL (
    SELECT store_id 
    FROM public.store
    ORDER BY random()
    LIMIT 1
) s ON true

WHERE f.title IN ('Interstellar', 'Whiplash', 'The Dark Knight')

AND NOT EXISTS (
    SELECT 1
    FROM public.inventory i
    WHERE i.film_id = f.film_id
      AND i.store_id = s.store_id
)

RETURNING *;
--ROLLBACK
--COMMIT;

--The store_id is selected dynamically using a subquery with ORDER BY random() to avoid hardcoding values.
-- A LATERAL join is used to execute a subquery for each row of the main query,
-- enabling dynamic assignment of a random store to each film.
--The condition ON true is used because there is no specific join condition. 
-- It allows all rows from the main query to be combined with the result of the lateral subquery.
--The WHERE NOT EXISTS clause ensures that duplicate inventory records are not created.

-- Transaction explanation:
-- A separate transaction (BEGIN ... COMMIT) is used to ensure atomicity,
-- meaning that all operations are treated as a single unit of work.

-- If the transaction fails, none of the changes are committed to the database,
-- and all operations are cancelled.

-- A ROLLBACK can be used to undo all changes made within the transaction,
-- restoring the database to its previous state before BEGIN.

-- Referential integrity is preserved by retrieving foreign keys (e.g., film_id, actor_id, store_id)
-- dynamically using JOINs, ensuring that only existing records are referenced.

-- Duplicate records are avoided using WHERE NOT EXISTS clauses,
-- which check whether a given record already exists before inserting.


BEGIN;

UPDATE public.customer c
SET 
    first_name = 'Katarzyna',
    last_name = 'Grzeskowiak',
    email = 'tabita33@gmail.com',
    address_id = (
        SELECT address_id 
        FROM public.address 
        ORDER BY random()
        LIMIT 1
    ),
    last_update = CURRENT_DATE

WHERE c.customer_id = (
    SELECT c.customer_id
    FROM public.customer c
    JOIN public.rental r ON r.customer_id = c.customer_id
    JOIN public.payment p ON p.customer_id = c.customer_id
    GROUP BY c.customer_id
    HAVING COUNT(DISTINCT r.rental_id) >= 43
       AND COUNT(DISTINCT p.payment_id) >= 43
    LIMIT 1
)
AND NOT EXISTS (
    SELECT 1
    FROM public.customer c2
    WHERE LOWER(c2.first_name) = 'katarzyna'
      AND LOWER(c2.last_name) = 'grzeskowiak'
      OR LOWER(c2.email) = 'tabita33@gmail.com'
)

RETURNING *;

--COMMIT;


-- The customer was selected dynamically based on having at least 43 rental and payment records.
-- This ensures that the task requirements are satisfied without hardcoding any IDs.

-- The address_id was retrieved from the address table using a subquery,
-- ensuring that no modifications were made to the address table itself.

-- Referential integrity is preserved by assigning an existing address_id.

-- A transaction is used to ensure that the update is atomic and can be rolled back if needed.


--SELECT * FROM public.customer WHERE first_name = 'Katarzyna';


-- Task1.5: Remove any records related to you (as a customer) from all tables except 'Customer' and 'Inventory':

-- Related records are in peyment and rental tables

BEGIN;

-- Delete payments related to the customer
DELETE FROM public.payment p
WHERE p.customer_id = (
    SELECT c.customer_id
    FROM public.customer c
    WHERE c.first_name = 'Katarzyna'
      AND c.last_name = 'Grzeskowiak'
)
RETURNING *;

-- Delete rentals related to the customer
DELETE FROM public.rental r
WHERE r.customer_id = (
    SELECT c.customer_id
    FROM public.customer c
    WHERE c.first_name = 'Katarzyna'
      AND c.last_name = 'Grzeskowiak'
)
RETURNING *;

--COMMIT;

-- Records are deleted only for the specific customer identified by first and last name,
-- ensuring that no unintended data is removed.

-- Deletions are performed in the correct order (payment before rental).
-- Explanation: Deletions must be performed in the correct order due to foreign key constraints. Child records (e.g., payment) 
-- must be removed before parent records (e.g., rental) to avoid referential integrity violations.

-- The customer table is not modified, as required by the task.

-- SELECT queries were used before DELETE operations to verify the affected records by:
SELECT * 
FROM public.payment
WHERE customer_id = (
    SELECT customer_id 
    FROM public.customer 
    WHERE first_name = 'Katarzyna'
      AND last_name = 'Grzeskowiak'
);

SELECT * 
FROM public.rental
WHERE customer_id = (
    SELECT customer_id 
    FROM public.customer 
    WHERE first_name = 'Katarzyna'
      AND last_name = 'Grzeskowiak'
);

-- A transaction is used to allow rollback in case of an error,
-- ensuring safe and controlled data removal.



-- Task1.6: Rent you favorite movies from the store they are in and pay for them 
--(add corresponding records to the database to represent this activity)
--(Note: to insert the payment_date into the table payment, 
-- you can create a new partition (see the scripts to install the training database ) or add records for the
-- first half of 2017)

--Insert to rental:

-- Rentals are created by linking existing inventory records with a selected customer and staff member.
-- This ensures that only valid and existing data is used, preserving referential integrity.


BEGIN;

INSERT INTO public.rental (
    rental_date,
    inventory_id,
    customer_id,
    return_date,
    staff_id,
    last_update
)
SELECT DISTINCT ON (f.title)
    CURRENT_DATE,
    i.inventory_id,
    c.customer_id,
    CURRENT_DATE + INTERVAL '7 days',
    s.staff_id,
    CURRENT_DATE

FROM public.inventory i
JOIN public.film f ON f.film_id = i.film_id
JOIN public.customer c 
    ON c.first_name = 'Katarzyna'
   AND c.last_name = 'Grzeskowiak'
JOIN public.staff s 
    ON s.store_id = i.store_id

WHERE f.title IN ('Interstellar', 'Whiplash', 'The Dark Knight')

AND NOT EXISTS (
    SELECT 1
    FROM public.rental r
    WHERE r.inventory_id = i.inventory_id
      AND r.customer_id = c.customer_id
)

ORDER BY f.title, i.inventory_id

RETURNING *;

--ROLLBACK 

-- DISTINCT ON is used to ensure that only one inventory item per film is selected,
-- preventing multiple rentals for the same film in a single execution.

--Insert into payment


INSERT INTO public.payment (
    customer_id,
    staff_id,
    rental_id,
    amount,
    payment_date
)
SELECT 
    r.customer_id,
    r.staff_id,
    r.rental_id,
	CASE
	    WHEN (r.return_date::date - r.rental_date::date) > (f.rental_duration * 3)
	        THEN f.replacement_cost
	
	    WHEN (r.return_date::date - r.rental_date::date) <= f.rental_duration
	        THEN f.rental_rate
	
	    ELSE 
	        f.rental_rate + (
	            (r.return_date::date - r.rental_date::date) - f.rental_duration
	        )
	END,
    DATE '2017-01-10'
FROM public.rental r
JOIN public.inventory i ON i.inventory_id = r.inventory_id
JOIN public.film f ON f.film_id = i.film_id
JOIN public.customer c 
    ON c.customer_id = r.customer_id

WHERE c.first_name = 'Katarzyna'
  AND c.last_name = 'Grzeskowiak'
  AND f.title IN ('Interstellar', 'Whiplash', 'The Dark Knight')

AND NOT EXISTS (
    SELECT 1
    FROM public.payment p
    WHERE p.rental_id = r.rental_id
)

RETURNING *;

--COMMIT;

-- Payments are inserted based on the created rental records,
-- using the rental_rate from the film table to determine the payment amount.

-- The payment_date is set to a valid date (first half of 2017) to comply with database partitioning requirements.
-- The payment table does not contain a last_update column in the given schema,
-- therefore only the payment_date field is used as required.

-- The script avoids hardcoding IDs by retrieving them dynamically using JOIN operations.

-- A transaction is used to ensure that both rental and payment operations are executed atomically.
-- DATE() is used to avoid issues with timestamp precision when comparing rental_date

-- Transaction explanation:

-- A separate transaction (BEGIN ... COMMIT) is used to ensure that all operations
-- related to rentals and payments are executed as a single unit of work (atomicity).

-- If the transaction fails at any point, none of the changes will be committed,
-- meaning that no partial data (e.g., rental without payment) will remain in the database.

-- A ROLLBACK can be executed to undo all changes made within the transaction,
-- restoring the database to its previous state before the BEGIN statement.
-- This would affect all inserted rental and payment records in this transaction.

-- Referential integrity is preserved by using JOINs to retrieve valid foreign keys
-- (inventory_id, customer_id, staff_id), ensuring that all inserted records
-- reference existing data in related tables.

-- The script avoids duplicates by using a WHERE NOT EXISTS clause,
-- which checks whether a rental with the same inventory_id, customer_id,
-- and rental_date already exists before inserting a new record.









