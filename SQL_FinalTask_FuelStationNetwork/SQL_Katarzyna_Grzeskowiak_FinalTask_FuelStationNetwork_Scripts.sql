-- CREATE DATABASE

-- Database should be created manually before running the script
-- CREATE DATABASE fuel_station_db;

-- After connecting to database:

CREATE SCHEMA IF NOT EXISTS fuel;
SET search_path TO fuel;

-- SET search_path defines default schema.
-- Without this, tables would be created in 'public',
-- which reduces organization and scalability.

-- Creating tables:
-- Tables must be created in correct order (parent → child).
-- Otherwise: ERROR: relation does not exist (FK references missing table)

CREATE TABLE IF NOT EXISTS country (
    country_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    
    name VARCHAR(100) NOT NULL UNIQUE
    -- NOT NULL ensures every country has a name
    -- UNIQUE prevents duplicate countries (e.g. 'Poland' twice)

);


CREATE TABLE IF NOT EXISTS city (
    city_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    country_id INTEGER NOT NULL,
    name VARCHAR(100) NOT NULL,
    

     CONSTRAINT fk_address_city FOREIGN KEY (country_id) REFERENCES country(country_id)

    -- NOT NULL on country_id ensures every city belongs to a country
    -- Without it: city without country → inconsistent data
);



CREATE TABLE IF NOT EXISTS address (
    address_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    city_id INTEGER NOT NULL,
    address VARCHAR(150) NOT NULL,
    postal_code VARCHAR(6) NOT NULL,

    CONSTRAINT fk_address_city FOREIGN KEY (city_id) REFERENCES city(city_id),
    
    CONSTRAINT chk_postal_code_format CHECK (postal_code ~ '^[0-9]{2}-[0-9]{3}$')

    -- Address must exist → NOT NULL
    -- postal_code NOT NULL ensures valid location data
    -- VARCHAR instead of INTEGER because codes may include '-' or letters
    -- CHECK constraint enforcing Polish postal code format (XX-XXX)
	-- This ensures that only valid postal codes are stored in the database.
	-- The pattern prevents incorrect formats such as missing hyphen,
	-- letters, or wrong number of digits.
	-- Using regex improves data quality and ensures consistency across addresses.
);

CREATE TABLE IF NOT EXISTS fuel_station (
    station_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    address_id INT NOT NULL,

    CONSTRAINT fk_station_address FOREIGN KEY (address_id) REFERENCES address(address_id)
);

CREATE TABLE IF NOT EXISTS fuel_type (
    fuel_type_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(150) UNIQUE NOT NULL,
    description VARCHAR(200),
    unit_of_measure VARCHAR(20) NOT NULL DEFAULT 'liter',
    octane_rating INT
);

CREATE TABLE IF NOT EXISTS supplier (
    supplier_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    supplier_name VARCHAR(150) NOT NULL,
    phone VARCHAR(15) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS payment_method (
    payment_method_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    method_name VARCHAR(100) NOT NULL UNIQUE,
    method_type VARCHAR(50) NOT NULL,

    CONSTRAINT chk_payment_type CHECK (method_type IN ('Cash','Card','Mobile'))
);


CREATE TABLE IF NOT EXISTS fuel_inventory (
    inventory_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    station_id INT NOT NULL,
    fuel_type_id INT NOT NULL,
    quantity NUMERIC(12,2) DEFAULT 0,
    last_update DATE DEFAULT CURRENT_DATE,

    CONSTRAINT fk_inventory_station FOREIGN KEY (station_id) REFERENCES fuel_station(station_id),

    CONSTRAINT fk_inventory_fuel FOREIGN KEY (fuel_type_id) REFERENCES fuel_type(fuel_type_id),

    CONSTRAINT uq_station_fuel UNIQUE (station_id, fuel_type_id),

    CONSTRAINT chk_inventory_quantity CHECK (quantity >= 0),
    
    CONSTRAINT chk_inventory_last_update CHECK (last_update >= '2026-01-01')
);


CREATE TABLE IF NOT EXISTS customer (
    customer_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    loyalty_number VARCHAR(20),
    registration_date DATE DEFAULT CURRENT_DATE,
    phone VARCHAR(20),
    email VARCHAR(150) NOT NULL UNIQUE,
    
    CONSTRAINT chk_customer_registration_date CHECK (registration_date >= '2026-01-01'),

    -- generated full name (no redundancy)
    full_name VARCHAR(210)
        GENERATED ALWAYS AS (first_name || ' ' || last_name) STORED
);

CREATE TABLE IF NOT EXISTS employee (
    employee_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    position VARCHAR(100) NOT NULL,
    station_id INT NOT NULL,
    hire_date DATE DEFAULT CURRENT_DATE,
    phone VARCHAR(15),
    email VARCHAR(150) UNIQUE NOT NULL,

    CONSTRAINT fk_employee_station FOREIGN KEY (station_id) REFERENCES fuel_station(station_id),

    CONSTRAINT chk_employee_hire_date CHECK (hire_date >= '2026-01-01'),

    full_name VARCHAR(210)
        GENERATED ALWAYS AS (first_name || ' ' || last_name) STORED
);


CREATE TABLE IF NOT EXISTS price (
    price_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    inventory_id INT NOT NULL,
    price_date DATE DEFAULT CURRENT_DATE,
    regular_price NUMERIC(10,2) NOT NULL,
    discounted_price NUMERIC(10,2),

    CONSTRAINT fk_price_inventory FOREIGN KEY (inventory_id) REFERENCES fuel_inventory(inventory_id),

    CONSTRAINT chk_price_values CHECK (regular_price >= 0 AND discounted_price >= 0),
    
    CONSTRAINT chk_price_date CHECK (price_date >= DATE'2026-01-01'),
    
    --A composite UNIQUE constraint on (price_date, inventory_id) ensures that each fuel inventory record has only one price per day, 
    --while still allowing multiple prices across different fuel types and stations.
    CONSTRAINT uq_price_inventory_date UNIQUE (inventory_id, price_date)
    
); 

CREATE TABLE IF NOT EXISTS delivery (
    delivery_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    inventory_id INT NOT NULL,
    supplier_id INT NOT NULL,
    delivery_date DATE DEFAULT CURRENT_DATE,
    status VARCHAR(20) NOT NULL,
    quantity_delivered NUMERIC(12,2) NOT NULL,

    CONSTRAINT fk_delivery_inventory FOREIGN KEY (inventory_id) REFERENCES fuel_inventory(inventory_id),

    CONSTRAINT fk_delivery_supplier FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id),

    CONSTRAINT chk_delivery_quantity CHECK (quantity_delivered >= 0),
        
    CONSTRAINT chk_delivery_date CHECK (delivery_date >= DATE '2026-01-01')
);


CREATE TABLE IF NOT EXISTS sale (
    sale_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    inventory_id INT NOT NULL,
    customer_id INT,
    employee_id INT NOT NULL,
    payment_method_id INT NOT NULL,
    sale_datetime TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    amount_sold NUMERIC(12,2) NOT NULL,
    unit_price NUMERIC(12,2),
    discount_amount NUMERIC(12,2) DEFAULT 0,

    CONSTRAINT fk_sale_inventory FOREIGN KEY (inventory_id) REFERENCES fuel_inventory(inventory_id),

    CONSTRAINT fk_sale_customer FOREIGN KEY (customer_id) REFERENCES customer(customer_id),

    CONSTRAINT fk_sale_employee FOREIGN KEY (employee_id) REFERENCES employee(employee_id),

    CONSTRAINT fk_sale_payment FOREIGN KEY (payment_method_id) REFERENCES payment_method(payment_method_id),

    CONSTRAINT chk_sale_amount CHECK (amount_sold > 0),

    CONSTRAINT chk_sale_price CHECK (unit_price >= 0),

    CONSTRAINT chk_sale_logic CHECK (discount_amount <= amount_sold * unit_price)
);


-- =========================================
-- DATE VALIDATION CONSTRAINTS
-- =========================================

ALTER TABLE sale
ADD CONSTRAINT chk_sale_date CHECK (sale_datetime >= DATE '2026-01-01');

ALTER TABLE sale
ADD CONSTRAINT chk_sale_discount CHECK (discount_amount >= 0);

ALTER TABLE delivery 
ADD CONSTRAINT chk_delivery_status CHECK (status IN ('PLANNED','IN_TRANSIT','DELIVERED','CANCELLED','DELAYED'));

DROP TABLE IF EXISTS sale CASCADE;

ALTER TABLE price
ADD CONSTRAINT uq_price UNIQUE (inventory_id, price_date);

ALTER TABLE sale
ALTER COLUMN unit_price SET NOT NULL;

ALTER TABLE address
DROP CONSTRAINT chk_postal_code_format;
-- This CHECK constraint was removed because it enforces a postal code format specific only to Poland.
-- Since the database is designed to support multiple countries, such a restriction would incorrectly
-- reject valid postal code formats from other countries (e.g. Germany, Czechia, Austria).
-- Therefore, postal code validation is kept flexible to ensure international compatibility.

-- =========================================
