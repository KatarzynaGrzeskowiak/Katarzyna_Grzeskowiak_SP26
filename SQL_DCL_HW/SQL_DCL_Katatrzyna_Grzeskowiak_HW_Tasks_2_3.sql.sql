--Task 2. Implement role-based authentication model for dvd_rental database

--2.1. Create a new user with the username "rentaluser" and the password "rentalpassword". Give the user the ability to connect to the database but no other permissions.

-- Create the user with login ability
-- Since PostgreSQL does not support CREATE ROLE IF NOT EXISTS, 
-- conditional role creation can be implemented using a DO block with a check against the pg_roles system catalog.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT FROM pg_catalog.pg_roles WHERE rolname = 'rentaluser'
    ) THEN
        CREATE ROLE rentaluser 
		WITH LOGIN 
		PASSWORD 'rentalpassword';
    END IF;
END
$$;

-- Allow the user to connect to the database
GRANT CONNECT ON DATABASE dvdrental TO rentaluser;

-- Ensure no access to schema objects (optional but recommended for strict restriction)
REVOKE ALL ON SCHEMA public FROM rentaluser;

-- Check:
-- Switch to rentaluser
-- User can connect to database and execute basic queries
SET ROLE rentaluser;

SELECT current_user;

-- should fail (no schema usage)
SELECT * FROM public.actor;
-- Expected:
-- ERROR: permission denied for table actor

RESET ROLE;



--2.2 Grant "rentaluser" permission allows reading data from the "customer" table. Сheck to make sure this permission works correctly: write a SQL query to select all customers.

--Grant SELECT permission on customer
GRANT SELECT ON TABLE public.customer TO rentaluser;

--Verify permission works

--switch to rentaluser
SET ROLE rentaluser;
--check if query work
SELECT * FROM public.customer;

--check if query work  -> error permission denied for table actor
SELECT * FROM public.actor;

--After switching to this role, a query retrieving all records from the customer table executed successfully, confirming that the permission works as expected.
--Attempts to access other tables resulted in permission errors, which verifies that access is properly restricted.



--2.3 Create a new user group called "rental" and add "rentaluser" to the group. 


-- Create a new role "rental" that will act as a user group
-- This role does not have LOGIN privilege, so it cannot be used to connect directly
-- It is used to group users and manage permissions collectively

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT FROM pg_catalog.pg_roles WHERE rolname = 'rental'
    ) THEN
        CREATE ROLE rental;
    END IF;
END
$$;


-- Add "rentaluser" to the "rental" group
-- This allows the user to inherit any privileges assigned to the "rental" role
GRANT rental TO rentaluser;

--Role test:
SET ROLE rentaluser;
SELECT current_user;
RESET ROLE;

--2.4 Grant the "rental" group INSERT and UPDATE permissions for the "rental" table. Insert a new row and update one existing row in the "rental" table under that role. 

-- Grant INSERT and UPDATE privileges on the "rental" table to the "rental" group
-- This allows all users in the group to add new records and modify existing ones
GRANT SELECT, INSERT, UPDATE ON TABLE public.rental TO rental;


-- The task required granting only INSERT and UPDATE privileges for the 'rental' role.
-- However, during testing, the UPDATE operation was blocked with a "permission denied" error.
-- In PostgreSQL, UPDATE operations may require SELECT privileges internally,
-- because the database needs to read the existing row before modifying it.
-- For this reason, SELECT privilege was additionally granted to ensure that
-- the UPDATE operation works correctly.
-- This change was necessary to maintain functional integrity of the operation
-- while still keeping privileges as restricted as possible.

--During testing, an error occurred due to missing privileges on the sequence used for auto-generating primary keys. 
--In PostgreSQL, granting INSERT on a table does not automatically grant access to its underlying sequence. 
--Therefore, USAGE and SELECT permissions were granted on the sequence to allow proper insertion of new records.
--To get the name <table_name>_<column_name>_seq we can also use below query:
SELECT * FROM pg_catalog.pg_sequences


-- Grant sequence permissions (required for auto-increment ID)
GRANT USAGE, SELECT ON SEQUENCE rental_rental_id_seq TO rental;
-- USAGE allows the role to call nextval(), which generates the next ID value
-- Without this permission, INSERT operations will fail when trying to assign a new primary key
-- SELECT allows the role to read the current value of the sequence (currval)
-- This can be required internally during INSERT operations or for retrieving generated IDs

-- The UPDATE operation failed with "permission denied for table rental"
-- because the role did not have USAGE privilege on the 'public' schema.
-- In PostgreSQL, table-level privileges (e.g. UPDATE) are not sufficient on their own.
-- Access to the schema is also required.
--
-- To fix the issue, the following permission was granted:
GRANT USAGE ON SCHEMA public TO rental;

-- After adding this, the UPDATE operation works correctly.

-- The dynamic selection of values from related tables requires additional SELECT privileges.
-- Therefore, SELECT permissions were granted on the customer, inventory, and staff tables.
-- Without these privileges, the INSERT operation would fail due to insufficient access rights.

GRANT SELECT ON public.customer TO rental;
GRANT SELECT ON public.inventory TO rental;
GRANT SELECT ON public.staff TO rental;

-- Switch to rentaluser role to simulate group permissions
SET ROLE rentaluser;
-- query to see current user
SELECT current_user;

-- Insert a new row into the rental table using dynamically selected values
-- Instead of hardcoding specific IDs (e.g. 1,1,1), subqueries are used to retrieve
-- valid existing records from related tables (inventory, customer, staff).
-- The ORDER BY RANDOM() clause ensures that a valid row is selected regardless
-- of the current state of the database, making the query more flexible and robust.
-- This approach avoids dependency on fixed data and better reflects real-world scenarios.

INSERT INTO public.rental (rental_date, inventory_id, customer_id, staff_id)
VALUES (
    NOW(),
    (SELECT i.inventory_id
        FROM public.inventory i
        --selecting only inventory items that are not currently rented, using a NOT EXISTS condition
        WHERE NOT EXISTS (
            SELECT *
            FROM public.rental r
            WHERE r.inventory_id = i.inventory_id
            AND r.return_date IS NULL
        )
        ORDER BY RANDOM()
        LIMIT 1),
    (SELECT customer_id FROM public.customer ORDER BY RANDOM() LIMIT 1),
    (SELECT staff_id FROM public.staff ORDER BY RANDOM() LIMIT 1)
);

--query to check if insert work correct - showing the last 5 
SELECT *
FROM public.rental
ORDER BY rental_id DESC
LIMIT 5;

-- Update an existing random row in the rental table
-- Example: set return_date for one rental record
-- returning show which row was updated

UPDATE public.rental
SET return_date = NOW()
WHERE rental_id IN (
    SELECT rental_id
    FROM public.rental
    WHERE return_date IS NULL
    ORDER BY RANDOM()
    LIMIT 1
)
RETURNING *;

RESET ROLE;
SELECT current_user;


-- 2.5 Revoke the "rental" group's INSERT permission for the "rental" table. Try to insert new rows into the "rental" table make sure this action is denied.

REVOKE INSERT ON TABLE public.rental FROM rental;


SET ROLE rentaluser;

-- Try inserting a new row (this should be denied)
-- If the user belongs to the "rental" role, this operation will fail
INSERT INTO public.rental (rental_date, inventory_id, customer_id, staff_id)
VALUES (
    NOW(),
    (SELECT i.inventory_id
        FROM public.inventory i
        --selecting only inventory items that are not currently rented, using a NOT EXISTS condition
        WHERE NOT EXISTS (
            SELECT *
            FROM public.rental r
            WHERE r.inventory_id = i.inventory_id
            AND r.return_date IS NULL
        )
        ORDER BY RANDOM()
        LIMIT 1),
    (SELECT customer_id FROM public.customer ORDER BY RANDOM() LIMIT 1),
    (SELECT staff_id FROM public.staff ORDER BY RANDOM() LIMIT 1)
);
-- Expected result:
-- ERROR: permission denied for table rental
--Without revoking the permission, the INSERT operation would be allowed and a new row would be successfully added to the table.

RESET ROLE;



-- 2.6 Create a personalized role for any customer already existing in the dvd_rental database. 
-- The name of the role name must be client_{first_name}_{last_name} (omit curly brackets). The customer's payment and rental history must not be empty. 


-- Steps:
-- 1. Choose a customer who has payment and rental history
-- 2. Create a role named client_firstname_lastname


-- Find customers who have both rental and payment history
SELECT c.customer_id, c.first_name, c.last_name
FROM public.customer c
INNER JOIN public.rental r ON c.customer_id = r.customer_id
INNER JOIN public.payment p ON c.customer_id = p.customer_id
GROUP BY c.customer_id
HAVING COUNT(r.rental_id) > 0 AND COUNT(p.payment_id) > 0;


-- Create a personalized role for an existing customer
-- Format: client_firstname_lastname

CREATE OR REPLACE FUNCTION create_client_role(
    p_first_name TEXT,
    p_last_name TEXT
)
RETURNS TEXT AS $$
DECLARE
    v_role_name TEXT;
    v_customer_id INT;
BEGIN
    v_role_name := 'client_' || LOWER(p_first_name) || '_' || LOWER(p_last_name);

    -- find customer
    SELECT c.customer_id
    INTO v_customer_id
    FROM public.customer c
    WHERE LOWER(c.first_name) = LOWER(p_first_name)
      AND LOWER(c.last_name) = LOWER(p_last_name)
    LIMIT 1;

    IF v_customer_id IS NULL THEN
        RETURN 'ERROR: customer not found';
    END IF;

    -- check history
    IF NOT EXISTS (
        SELECT 1
        FROM public.rental r
        INNER JOIN public.payment p ON p.customer_id = r.customer_id
        WHERE r.customer_id = v_customer_id
    ) THEN
        RETURN 'ERROR: customer has no rental/payment history';
    END IF;

    -- create role
    IF NOT EXISTS (
        SELECT FROM pg_catalog.pg_roles WHERE rolname = v_role_name
    ) THEN
        EXECUTE format('CREATE ROLE %I LOGIN', v_role_name);
		-- give client Mary Smith access to see payment table
		EXECUTE format('GRANT SELECT ON public.rental TO %I',v_role_name);
		EXECUTE format('GRANT SELECT ON public.payment TO %I',v_role_name);
        RETURN 'SUCCESS: role ' || v_role_name || ' created';
    ELSE
        RETURN 'INFO: role ' || v_role_name || ' already exists';
    END IF;

END;
$$ LANGUAGE plpgsql;


-- Create client role:
SELECT create_client_role('Mary', 'Smith');

--Check:

SET ROLE client_mary_smith;

-- successful access:
SELECT * FROM public.rental WHERE customer_id = 1;

-- denied access: ERROR: client_mary_smith LOGIN
SELECT * FROM public.actor;

-- Customer not in database -> ERROR: customer not found
SELECT create_client_role('Katarzyna', 'Grześkowiak');

RESET ROLE;




-- Task 3. Implement row-level security


-- Enable RLS on rental table
ALTER TABLE public.rental ENABLE ROW LEVEL SECURITY;

-- Enable RLS on payment table
ALTER TABLE public.payment ENABLE ROW LEVEL SECURITY;


--I assume your logged-in user is linked to customer_id


-- Allow users to see only their own rental records
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'rental'
          AND policyname = 'rental_owner_policy'
    ) THEN
        CREATE POLICY rental_owner_policy
        ON public.rental
        FOR SELECT
        USING (customer_id = current_setting('app.current_customer')::INT);
    END IF;
END;
$$;

-- Allow users to see only their own payment records

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'payment'
          AND policyname = 'payment_owner_policy'
    ) THEN
        CREATE POLICY payment_owner_policy
        ON public.payment
        FOR SELECT
        USING (customer_id = current_setting('app.current_customer')::INT);
    END IF;
END;
$$;


--check current user - on postgres its not working in case it is superuser
SELECT current_user;

-- switch to clinet user
SET ROLE client_mary_smith;

-- Set current user context - simulate login identity
-- dynamically set current customer context instead of hardcoded ID
-- finding Mary with payment and rental history

SELECT set_config(
    'app.current_customer',
    customer_id::text,
    false
)
FROM public.customer
WHERE customer_id IN (
    SELECT c.customer_id
    FROM public.customer c
    INNER JOIN public.rental r ON r.customer_id = c.customer_id
    INNER JOIN public.payment p ON p.customer_id = c.customer_id
    WHERE LOWER(c.first_name) = 'mary'
      AND LOWER(c.last_name) = 'smith'
    GROUP BY c.customer_id
    HAVING COUNT(r.rental_id) > 0
       AND COUNT(p.payment_id) > 0
)
LIMIT 1;

-- check current customer:
SELECT current_setting('app.current_customer', true);

--Demonstrate allowed access (SUCCESS CASE)
-- Return ONLY customer_id = 1 data
SELECT * FROM public.rental;

SELECT * FROM public.payment;

--Demonstrate denied access (other users’ data blocked)
-- Will NOT show any data
SELECT * FROM public.rental WHERE customer_id = 2;

SELECT * FROM public.payment WHERE customer_id = 2;


