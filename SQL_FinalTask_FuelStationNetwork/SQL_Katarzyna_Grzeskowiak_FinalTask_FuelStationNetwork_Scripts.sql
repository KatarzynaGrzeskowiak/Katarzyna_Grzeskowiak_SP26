-- CREATE DATABASE

-- Database should be created manually before running the script
-- CREATE DATABASE fuel_station_network_db;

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
    

     CONSTRAINT fk_city_country FOREIGN KEY (country_id) REFERENCES country(country_id)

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
    name VARCHAR(150) NOT NULL UNIQUE,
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
    
    CONSTRAINT chk_inventory_last_update CHECK (last_update >= DATE '2026-01-01')
);


CREATE TABLE IF NOT EXISTS customer (
    customer_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    loyalty_number VARCHAR(20),
    registration_date DATE DEFAULT CURRENT_DATE,
    phone VARCHAR(20),
    email VARCHAR(150) NOT NULL UNIQUE,
    
    CONSTRAINT chk_customer_registration_date CHECK (registration_date >= DATE '2026-01-01'),

    -- generated full name (no redundancy)
    full_name VARCHAR(210)
        GENERATED ALWAYS AS (CONCAT(first_name, ' ', last_name)) STORED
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

ALTER TABLE price
ADD CONSTRAINT uq_price UNIQUE (inventory_id, price_date);
--A composite UNIQUE constraint on (price_date, inventory_id) ensures that each fuel inventory record has only one price per day, 
--while still allowing multiple prices across different fuel types and stations.

ALTER TABLE sale
ALTER COLUMN unit_price SET NOT NULL;

ALTER TABLE address
DROP CONSTRAINT chk_postal_code_format;
-- This CHECK constraint was removed because it enforces a postal code format specific only to Poland.
-- Since the database is designed to support multiple countries, such a restriction would incorrectly
-- reject valid postal code formats from other countries (e.g. Germany, Czechia, Austria).
-- Therefore, postal code validation is kept flexible to ensure international compatibility.

-- =========================================
-- INSERT
-- =========================================

-- COMMENT:
-- Using WHERE NOT EXISTS ensures script is rerunnable
-- Avoids duplicates and maintains consistency

-- Country:

INSERT INTO fuel.country (name)
SELECT 'Poland'
WHERE NOT EXISTS (SELECT 1 FROM fuel.country WHERE LOWER(name) = 'poland');

INSERT INTO fuel.country (name)
SELECT 'Germany'
WHERE NOT EXISTS (SELECT 1 FROM fuel.country WHERE LOWER(name) = 'germany');

INSERT INTO fuel.country (name)
SELECT 'Czechia'
WHERE NOT EXISTS (SELECT 1 FROM fuel.country WHERE LOWER(name) = 'czechia');

INSERT INTO fuel.country (name)
SELECT 'Slovakia'
WHERE NOT EXISTS (SELECT 1 FROM fuel.country WHERE LOWER(name) = 'slovakia');

INSERT INTO fuel.country (name)
SELECT 'Austria'
WHERE NOT EXISTS (SELECT 1 FROM fuel.country WHERE LOWER(name) = 'austria');

INSERT INTO fuel.country (name)
SELECT 'Hungary'
WHERE NOT EXISTS (SELECT 1 FROM fuel.country WHERE LOWER(name) = 'hungary');


--City:

INSERT INTO fuel.city (name, country_id)
SELECT 'Warsaw',
       (SELECT country_id FROM fuel.country WHERE LOWER(name) = 'poland')
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.city WHERE LOWER(name) = 'warsaw'
);

INSERT INTO fuel.city (name, country_id)
SELECT 'Krakow',
       (SELECT country_id FROM fuel.country WHERE LOWER(name) = 'poland')
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.city WHERE LOWER(name) = 'krakow'
);

INSERT INTO fuel.city (name, country_id)
SELECT 'Berlin',
       (SELECT country_id FROM fuel.country WHERE LOWER(name) = 'germany')
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.city WHERE LOWER(name) = 'berlin'
);

INSERT INTO fuel.city (name, country_id)
SELECT 'Prague',
       (SELECT country_id FROM fuel.country WHERE LOWER(name) = 'czechia')
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.city WHERE LOWER(name) = 'prague'
);

INSERT INTO fuel.city (name, country_id)
SELECT 'Vienna',
       (SELECT country_id FROM fuel.country WHERE LOWER(name) = 'austria')
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.city WHERE LOWER(name) = 'vienna'
);

INSERT INTO fuel.city (name, country_id)
SELECT 'Bratislava',
       (SELECT country_id FROM fuel.country WHERE LOWER(name) = 'slovakia')
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.city WHERE LOWER(name) = 'bratislava'
);

--address:


INSERT INTO fuel.address (address, city_id, postal_code)
SELECT 'Aleje Jerozolimskie 1',
       (SELECT city_id FROM fuel.city WHERE LOWER(name) = 'warsaw'),
       '00-001'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.address WHERE LOWER(address) = 'aleje jerozolimskie 1'
);

INSERT INTO fuel.address (address, city_id, postal_code)
SELECT 'ul. Mogilska 15',
       (SELECT city_id FROM fuel.city WHERE LOWER(name) = 'krakow'),
       '31-542'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.address WHERE LOWER(address) = 'ul. mogilska 15'
);

INSERT INTO fuel.address (address, city_id, postal_code)
SELECT 'Alexanderplatz 5',
       (SELECT city_id FROM fuel.city WHERE LOWER(name) = 'berlin'),
       '10178'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.address WHERE LOWER(address) = 'alexanderplatz 5'
);

INSERT INTO fuel.address (address, city_id, postal_code)
SELECT 'Vaclavske Namesti 10',
       (SELECT city_id FROM fuel.city WHERE LOWER(name) = 'prague'),
       '11000'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.address WHERE LOWER(address) = 'vaclavske namesti 10'
);

INSERT INTO fuel.address (address, city_id, postal_code)
SELECT 'Ringstrasse 20',
       (SELECT city_id FROM fuel.city WHERE LOWER(name) = 'vienna'),
       '1010'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.address WHERE LOWER(address) = 'ringstrasse 20'
);

INSERT INTO fuel.address (address, city_id, postal_code)
SELECT 'Hlavna 12',
       (SELECT city_id FROM fuel.city WHERE LOWER(name) = 'bratislava'),
       '81101'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.address WHERE LOWER(address) = 'hlavna 12'
);



-- fuel type:

INSERT INTO fuel.fuel_type (name, description, unit_of_measure, octane_rating)
SELECT 'Petrol 95', 'Standard petrol', 'liter', 95
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_type WHERE LOWER(name) = 'petrol 95');

INSERT INTO fuel.fuel_type (name, description, unit_of_measure, octane_rating)
SELECT 'Diesel', 'Standard diesel', 'liter', NULL
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_type WHERE LOWER(name) = 'diesel');

INSERT INTO fuel.fuel_type (name, description, unit_of_measure, octane_rating)
SELECT 'Petrol 98', 'Premium petrol', 'liter', 98
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_type WHERE LOWER(name) = 'petrol 98');

INSERT INTO fuel.fuel_type (name, description, unit_of_measure, octane_rating)
SELECT 'LPG', 'Autogas', 'liter', NULL
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_type WHERE LOWER(name) = 'lpg');

INSERT INTO fuel.fuel_type (name, description, unit_of_measure, octane_rating)
SELECT 'Bio Diesel', 'Eco diesel', 'liter', NULL
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_type WHERE LOWER(name) = 'bio diesel');

INSERT INTO fuel.fuel_type (name, description, unit_of_measure, octane_rating)
SELECT 'Premium 100', 'High octane petrol', 'liter', 100
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_type WHERE LOWER(name) = 'premium 100');


-- supplier:



INSERT INTO fuel.supplier (supplier_name, phone, email)
SELECT 'Orlen Supply', '+48123456789', 'supply@orlen.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.supplier WHERE LOWER(supplier_name) = 'orlen supply');

INSERT INTO fuel.supplier (supplier_name, phone, email)
SELECT 'BP Logistics', '+48234567890', 'bp@logistics.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.supplier WHERE LOWER(supplier_name) = 'bp logistics');

INSERT INTO fuel.supplier (supplier_name, phone, email)
SELECT 'Shell Fuel', '+48345678901', 'shell@supply.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.supplier WHERE LOWER(supplier_name) = 'shell fuel');

INSERT INTO fuel.supplier (supplier_name, phone, email)
SELECT 'Lotos Fuel', '+48456789012', 'lotos@fuel.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.supplier WHERE LOWER(supplier_name) = 'lotos fuel');

INSERT INTO fuel.supplier (supplier_name, phone, email)
SELECT 'PKN Energy', '+48567890123', 'pkn@energy.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.supplier WHERE LOWER(supplier_name) = 'pkn energy');

INSERT INTO fuel.supplier (supplier_name, phone, email)
SELECT 'EuroOil', '+48678901234', 'euro@oil.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.supplier WHERE LOWER(supplier_name) = 'eurooil');


--payment method:

INSERT INTO fuel.payment_method (method_name, method_type)
SELECT 'Cash', 'Cash'
WHERE NOT EXISTS (SELECT 1 FROM fuel.payment_method WHERE LOWER(method_name) = 'cash');

INSERT INTO fuel.payment_method (method_name, method_type)
SELECT 'Visa', 'Card'
WHERE NOT EXISTS (SELECT 1 FROM fuel.payment_method WHERE LOWER(method_name) = 'visa');

INSERT INTO fuel.payment_method (method_name, method_type)
SELECT 'Mastercard', 'Card'
WHERE NOT EXISTS (SELECT 1 FROM fuel.payment_method WHERE LOWER(method_name) = 'mastercard');

INSERT INTO fuel.payment_method (method_name, method_type)
SELECT 'MobilePay', 'Mobile'
WHERE NOT EXISTS (SELECT 1 FROM fuel.payment_method WHERE LOWER(method_name) = 'mobilepay');

INSERT INTO fuel.payment_method (method_name, method_type)
SELECT 'Revolut', 'Mobile'
WHERE NOT EXISTS (SELECT 1 FROM fuel.payment_method WHERE LOWER(method_name) = 'revolut');

INSERT INTO fuel.payment_method (method_name, method_type)
SELECT 'Amex', 'Card'
WHERE NOT EXISTS (SELECT 1 FROM fuel.payment_method WHERE LOWER(method_name) = 'amex');


-- fuel_station:


INSERT INTO fuel.fuel_station (name, address_id)
SELECT 'Orlen Warsaw Center',
       (SELECT address_id FROM fuel.address WHERE LOWER(address) = 'aleje jerozolimskie 1')
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_station WHERE LOWER(name) = 'orlen warsaw center');

INSERT INTO fuel.fuel_station (name, address_id)
SELECT 'BP Kraków East',
       (SELECT address_id FROM fuel.address WHERE LOWER(address) = 'ul. mogilska 15')
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_station WHERE LOWER(name) = 'bp kraków east');

INSERT INTO fuel.fuel_station (name, address_id)
SELECT 'Shell Berlin Port',
       (SELECT address_id FROM fuel.address WHERE LOWER(address) = 'alexanderplatz 5')
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_station WHERE LOWER(name) = 'shell berlin port');

INSERT INTO fuel.fuel_station (name, address_id)
SELECT 'Orlen Prague North',
       (SELECT address_id FROM fuel.address WHERE LOWER(address) = 'vaclavske namesti 10')
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_station WHERE LOWER(name) = 'orlen prague north');

INSERT INTO fuel.fuel_station (name, address_id)
SELECT 'BP Vienna Central',
       (SELECT address_id FROM fuel.address WHERE LOWER(address) = 'ringstrasse 20')
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_station WHERE LOWER(name) = 'bp vienna central');

INSERT INTO fuel.fuel_station (name, address_id)
SELECT 'Shell Bratislava Hub',
       (SELECT address_id FROM fuel.address WHERE LOWER(address) = 'hlavna 12')
WHERE NOT EXISTS (SELECT 1 FROM fuel.fuel_station WHERE LOWER(name) = 'shell bratislava hub');

-- fuel inventory:


INSERT INTO fuel.fuel_inventory (fuel_type_id, quantity, station_id, last_update)
SELECT
    (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'petrol 95'),
    12000,
    (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'orlen warsaw center'),
    '2026-03-10'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.fuel_inventory fi
    WHERE fi.station_id = (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'orlen warsaw center')
      AND fi.fuel_type_id = (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'petrol 95')
);

INSERT INTO fuel.fuel_inventory (fuel_type_id, quantity, station_id, last_update)
SELECT
    (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'diesel'),
    15000,
    (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'bp kraków east'),
    '2026-03-12'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.fuel_inventory fi
    WHERE fi.station_id = (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'bp kraków east')
      AND fi.fuel_type_id = (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'diesel')
);

INSERT INTO fuel.fuel_inventory (fuel_type_id, quantity, station_id, last_update)
SELECT
    (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'petrol 98'),
    10000,
    (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'shell berlin port'),
    '2026-03-15'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.fuel_inventory fi
    WHERE fi.station_id = (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'shell berlin port')
      AND fi.fuel_type_id = (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'petrol 98')
);

INSERT INTO fuel.fuel_inventory (fuel_type_id, quantity, station_id, last_update)
SELECT
    (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'lpg'),
    8000,
    (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'orlen prague north'),
    '2026-04-01'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.fuel_inventory fi
    WHERE fi.station_id = (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'orlen prague north')
      AND fi.fuel_type_id = (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'lpg')
);

INSERT INTO fuel.fuel_inventory (fuel_type_id, quantity, station_id, last_update)
SELECT
    (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'bio diesel'),
    14000,
    (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'bp vienna central'),
    '2026-04-10'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.fuel_inventory fi
    WHERE fi.station_id = (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'bp vienna central')
      AND fi.fuel_type_id = (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'bio diesel')
);

INSERT INTO fuel.fuel_inventory (fuel_type_id, quantity, station_id, last_update)
SELECT
    (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'premium 100'),
    9000,
    (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'shell bratislava hub'),
    '2026-04-15'
WHERE NOT EXISTS (
    SELECT 1 FROM fuel.fuel_inventory fi
    WHERE fi.station_id = (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name) = 'shell bratislava hub')
      AND fi.fuel_type_id = (SELECT fuel_type_id FROM fuel.fuel_type WHERE LOWER(name) = 'premium 100')
);




-- employee:

-- The condition checks whether an employee with the same email already exists.
-- This is aligned with the UNIQUE constraint on the email column.
-- It ensures that the script is re-runnable and prevents duplicate records
-- from being inserted when the script is executed multiple times.

INSERT INTO fuel.employee (first_name, last_name, position, station_id, hire_date, phone, email)
SELECT 'Jan','Kowalski','Cashier',
       (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name)='orlen warsaw center'),
       '2026-03-01','+48123123123','jan@orlen.pl'
WHERE NOT EXISTS (SELECT 1 FROM fuel.employee WHERE LOWER(email)='jan@orlen.pl');

INSERT INTO fuel.employee (first_name, last_name, position, station_id, hire_date, phone, email)
SELECT 'Anna','Nowak','Manager',
       (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name)='bp kraków east'),
       '2026-03-15','+48123123124','anna@bp.pl'
WHERE NOT EXISTS (SELECT 1 FROM fuel.employee WHERE LOWER(email)='anna@bp.pl');

INSERT INTO fuel.employee (first_name, last_name, position, station_id, hire_date, phone, email)
SELECT 'Piotr','Zielinski','Cashier',
       (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name)='shell berlin port'),
       '2026-03-20','+48123123125','piotr@shell.pl'
WHERE NOT EXISTS (SELECT 1 FROM fuel.employee WHERE LOWER(email)='piotr@shell.pl');

INSERT INTO fuel.employee (first_name, last_name, position, station_id, hire_date, phone, email)
SELECT 'Marta','Wójcik','Cashier',
       (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name)='orlen prague north'),
       '2026-03-11','+48123123126','marta@orlen.pl'
WHERE NOT EXISTS (SELECT 1 FROM fuel.employee WHERE LOWER(email)='marta@orlen.pl');

INSERT INTO fuel.employee (first_name, last_name, position, station_id, hire_date, phone, email)
SELECT 'Tomasz','Lis','Manager',
       (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name)='bp vienna central'),
       '2026-03-01','+48123123127','tomasz@bp.pl'
WHERE NOT EXISTS (SELECT 1 FROM fuel.employee WHERE LOWER(email)='tomasz@bp.pl');

INSERT INTO fuel.employee (first_name, last_name, position, station_id, hire_date, phone, email)
SELECT 'Karolina','Kaczmarek','Cashier',
       (SELECT station_id FROM fuel.fuel_station WHERE LOWER(name)='shell bratislava hub'),
       '2026-03-20','+48123123128','karolina@shell.pl'
WHERE NOT EXISTS (SELECT 1 FROM fuel.employee WHERE LOWER(email)='karolina@shell.pl');


-- customer:


INSERT INTO fuel.customer (first_name,last_name,loyalty_number,registration_date,phone,email)
SELECT 'Adam','Nowak','L001','2026-03-05','+48111111111','adam@mail.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.customer WHERE LOWER(email)='adam@mail.com');

INSERT INTO fuel.customer (first_name,last_name,loyalty_number,registration_date,phone,email)
SELECT 'Maria','Kowalczyk','L002','2026-03-10','+48222222222','maria@mail.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.customer WHERE LOWER(email)='maria@mail.com');

INSERT INTO fuel.customer (first_name,last_name,loyalty_number,registration_date,phone,email)
SELECT 'Tomasz','Lewandowski','L003','2026-03-20','+48333333333','tomasz@mail.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.customer WHERE LOWER(email)='tomasz@mail.com');

INSERT INTO fuel.customer (first_name,last_name,loyalty_number,registration_date,phone,email)
SELECT 'Ewa','Zielinska','L004','2026-04-01','+48444444444','ewa@mail.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.customer WHERE LOWER(email)='ewa@mail.com');

INSERT INTO fuel.customer (first_name,last_name,loyalty_number,registration_date,phone,email)
SELECT 'Lukasz','Wrona','L005','2026-04-10','+48555555555','lukasz@mail.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.customer WHERE LOWER(email)='lukasz@mail.com');

INSERT INTO fuel.customer (first_name,last_name,loyalty_number,registration_date,phone,email)
SELECT 'Olga','Baran','L006','2026-04-01','+48666666666','olga@mail.com'
WHERE NOT EXISTS (SELECT 1 FROM fuel.customer WHERE LOWER(email)='olga@mail.com');




-- delivery:

-- 1. Warsaw - Petrol 95
INSERT INTO fuel.delivery (inventory_id, supplier_id, delivery_date, status, quantity_delivered)
SELECT
    (SELECT fi.inventory_id
     FROM fuel.fuel_inventory fi
     INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
     INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
     WHERE LOWER(fs.name) = 'orlen warsaw center'
       AND LOWER(ft.name) = 'petrol 95'),

    (SELECT supplier_id
     FROM fuel.supplier
     WHERE LOWER(supplier_name) = 'orlen supply'),

    '2026-02-05',
    'DELIVERED',
    10000.25
WHERE NOT EXISTS (
    SELECT 1
    FROM fuel.delivery d
    WHERE d.delivery_date = '2026-02-05'
      AND d.inventory_id = (
          SELECT fi.inventory_id
          FROM fuel.fuel_inventory fi
          INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
          INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
          WHERE LOWER(fs.name) = 'orlen warsaw center'
            AND LOWER(ft.name) = 'petrol 95'
      )
);

-- 2. Krakow - Diesel
INSERT INTO fuel.delivery (inventory_id, supplier_id, delivery_date, status, quantity_delivered)
SELECT
    (SELECT fi.inventory_id
     FROM fuel.fuel_inventory fi
     INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
     INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
     WHERE LOWER(fs.name) = 'bp kraków east'
       AND LOWER(ft.name) = 'diesel'),

    (SELECT supplier_id
     FROM fuel.supplier
     WHERE LOWER(supplier_name) = 'bp logistics'),

    '2026-02-15',
    'IN_TRANSIT',
    12000.50
WHERE NOT EXISTS (
    SELECT 1
    FROM fuel.delivery d
    WHERE d.delivery_date = '2026-02-15'
      AND d.inventory_id = (
          SELECT fi.inventory_id
          FROM fuel.fuel_inventory fi
          INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
          INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
          WHERE LOWER(fs.name) = 'bp kraków east'
            AND LOWER(ft.name) = 'diesel'
      )
);

-- 3. Berlin - Petrol 98
INSERT INTO fuel.delivery (inventory_id, supplier_id, delivery_date, status, quantity_delivered)
SELECT
    (SELECT fi.inventory_id
     FROM fuel.fuel_inventory fi
     INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
     INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
     WHERE LOWER(fs.name) = 'shell berlin port'
       AND LOWER(ft.name) = 'petrol 98'),

    (SELECT supplier_id
     FROM fuel.supplier
     WHERE LOWER(supplier_name) = 'shell fuel'),

    '2026-02-25',
    'DELIVERED',
    8000.00
WHERE NOT EXISTS (
    SELECT 1
    FROM fuel.delivery d
    WHERE d.delivery_date = '2026-02-25'
      AND d.inventory_id = (
          SELECT fi.inventory_id
          FROM fuel.fuel_inventory fi
          INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
          INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
          WHERE LOWER(fs.name) = 'shell berlin port'
            AND LOWER(ft.name) = 'petrol 98'
      )
);

-- 4. Prague - LPG
INSERT INTO fuel.delivery (inventory_id, supplier_id, delivery_date, status, quantity_delivered)
SELECT
    (SELECT fi.inventory_id
     FROM fuel.fuel_inventory fi
     INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
     INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
     WHERE LOWER(fs.name) = 'orlen prague north'
       AND LOWER(ft.name) = 'lpg'),

    (SELECT supplier_id
     FROM fuel.supplier
     WHERE LOWER(supplier_name) = 'orlen supply'),

    '2026-02-05',
    'PLANNED',
    15000.75
WHERE NOT EXISTS (
    SELECT 1
    FROM fuel.delivery d
    WHERE d.delivery_date = '2026-02-05'
      AND d.inventory_id = (
          SELECT fi.inventory_id
          FROM fuel.fuel_inventory fi
          INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
          INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
          WHERE LOWER(fs.name) = 'orlen prague north'
            AND LOWER(ft.name) = 'lpg'
      )
);

-- 5. Vienna - Bio Diesel
INSERT INTO fuel.delivery (inventory_id, supplier_id, delivery_date, status, quantity_delivered)
SELECT
    (SELECT fi.inventory_id
     FROM fuel.fuel_inventory fi
     INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
     INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
     WHERE LOWER(fs.name) = 'bp vienna central'
       AND LOWER(ft.name) = 'bio diesel'),

    (SELECT supplier_id
     FROM fuel.supplier
     WHERE LOWER(supplier_name) = 'bp logistics'),

    '2026-02-15',
    'DELIVERED',
    14000.00
WHERE NOT EXISTS (
    SELECT 1
    FROM fuel.delivery d
    WHERE d.delivery_date = '2026-02-15'
      AND d.inventory_id = (
          SELECT fi.inventory_id
          FROM fuel.fuel_inventory fi
          INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
          INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
          WHERE LOWER(fs.name) = 'bp vienna central'
            AND LOWER(ft.name) = 'bio diesel'
      )
);

-- 6. Bratislava - Premium 100
INSERT INTO fuel.delivery (inventory_id, supplier_id, delivery_date, status, quantity_delivered)
SELECT
    (SELECT fi.inventory_id
     FROM fuel.fuel_inventory fi
     INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
     INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
     WHERE LOWER(fs.name) = 'shell bratislava hub'
       AND LOWER(ft.name) = 'premium 100'),

    (SELECT supplier_id
     FROM fuel.supplier
     WHERE LOWER(supplier_name) = 'shell fuel'),

    '2026-02-01',
    'DELAYED',
    6800.45
WHERE NOT EXISTS (
    SELECT 1
    FROM fuel.delivery d
    WHERE d.delivery_date = '2026-02-01'
      AND d.inventory_id = (
          SELECT fi.inventory_id
          FROM fuel.fuel_inventory fi
          INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
          INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
          WHERE LOWER(fs.name) = 'shell bratislava hub'
            AND LOWER(ft.name) = 'premium 100'
      )
);


-- price:


INSERT INTO fuel.price (price_date, regular_price, discounted_price, inventory_id)
SELECT
    '2026-02-01',
    6.45,
    6.25,
    fi.inventory_id
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
WHERE LOWER(fs.name) = 'orlen warsaw center'
  AND LOWER(ft.name) = 'petrol 95'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.price p
      WHERE p.inventory_id = fi.inventory_id
        AND p.price_date = '2026-02-01'
  );

INSERT INTO fuel.price (price_date, regular_price, discounted_price, inventory_id)
SELECT
    '2026-02-10',
    6.80,
    6.55,
    fi.inventory_id
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
WHERE LOWER(fs.name) = 'bp kraków east'
  AND LOWER(ft.name) = 'diesel'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.price p
      WHERE p.inventory_id = fi.inventory_id
        AND p.price_date = '2026-02-10'
  );

INSERT INTO fuel.price (price_date, regular_price, discounted_price, inventory_id)
SELECT
    '2026-02-20',
    7.20,
    7.00,
    fi.inventory_id
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
WHERE LOWER(fs.name) = 'shell berlin port'
  AND LOWER(ft.name) = 'petrol 98'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.price p
      WHERE p.inventory_id = fi.inventory_id
        AND p.price_date = '2026-02-20'
  );

INSERT INTO fuel.price (price_date, regular_price, discounted_price, inventory_id)
SELECT
    '2026-03-01',
    6.60,
    6.40,
    fi.inventory_id
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
WHERE LOWER(fs.name) = 'orlen prague north'
  AND LOWER(ft.name) = 'lpg'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.price p
      WHERE p.inventory_id = fi.inventory_id
        AND p.price_date = '2026-03-01'
  );

INSERT INTO fuel.price (price_date, regular_price, discounted_price, inventory_id)
SELECT
    '2026-03-10',
    6.70,
    6.50,
    fi.inventory_id
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
WHERE LOWER(fs.name) = 'bp vienna central'
  AND LOWER(ft.name) = 'bio diesel'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.price p
      WHERE p.inventory_id = fi.inventory_id
        AND p.price_date = '2026-03-10'
  );

INSERT INTO fuel.price (price_date, regular_price, discounted_price, inventory_id)
SELECT
    '2026-04-01',
    7.10,
    6.90,
    fi.inventory_id
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
WHERE LOWER(fs.name) = 'shell bratislava hub'
  AND LOWER(ft.name) = 'premium 100'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.price p
      WHERE p.inventory_id = fi.inventory_id
        AND p.price_date = '2026-04-01'
  );





--sale:

-- 1
INSERT INTO fuel.sale (
    inventory_id, customer_id, employee_id, payment_method_id,
    sale_datetime, amount_sold, unit_price, discount_amount
)
SELECT
    fi.inventory_id,
    c.customer_id,
    e.employee_id,
    pm.payment_method_id,
    '2026-02-10 10:15:00',
    50.00,
    6.40,
    5.00
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN fuel.customer c ON LOWER(c.email) = 'adam@mail.com'
INNER JOIN fuel.employee e ON LOWER(e.email) = 'jan@orlen.pl'
INNER JOIN fuel.payment_method pm ON LOWER(pm.method_name) = 'cash'
WHERE LOWER(fs.name) = 'orlen warsaw center'
  AND LOWER(ft.name) = 'petrol 95'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.sale s
      WHERE s.inventory_id = fi.inventory_id
        AND s.sale_datetime = '2026-02-10 10:15:00'
        AND s.customer_id = c.customer_id
  );

-- 2
INSERT INTO fuel.sale (
    inventory_id, customer_id, employee_id, payment_method_id,
    sale_datetime, amount_sold, unit_price, discount_amount
)
SELECT
    fi.inventory_id,
    c.customer_id,
    e.employee_id,
    pm.payment_method_id,
    '2026-02-11 12:40:00',
    30.00,
    6.30,
    0.00
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN fuel.customer c ON LOWER(c.email) = 'maria@mail.com'
INNER JOIN fuel.employee e ON LOWER(e.email) = 'anna@bp.pl'
INNER JOIN fuel.payment_method pm ON LOWER(pm.method_name) = 'visa'
WHERE LOWER(fs.name) = 'bp kraków east'
  AND LOWER(ft.name) = 'diesel'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.sale s
      WHERE s.inventory_id = fi.inventory_id
        AND s.sale_datetime = '2026-02-11 12:40:00'
        AND s.customer_id = c.customer_id
  );

-- 3
INSERT INTO fuel.sale (
    inventory_id, customer_id, employee_id, payment_method_id,
    sale_datetime, amount_sold, unit_price, discount_amount
)
SELECT
    fi.inventory_id,
    c.customer_id,
    e.employee_id,
    pm.payment_method_id,
    '2026-02-20 09:20:00',
    20.00,
    7.00,
    1.25
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN fuel.customer c ON LOWER(c.email) = 'tomasz@mail.com'
INNER JOIN fuel.employee e ON LOWER(e.email) = 'piotr@shell.pl'
INNER JOIN fuel.payment_method pm ON LOWER(pm.method_name) = 'mastercard'
WHERE LOWER(fs.name) = 'shell berlin port'
  AND LOWER(ft.name) = 'petrol 98'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.sale s
      WHERE s.inventory_id = fi.inventory_id
        AND s.sale_datetime = '2026-02-20 09:20:00'
        AND s.customer_id = c.customer_id
  );

-- 4
INSERT INTO fuel.sale (
    inventory_id, customer_id, employee_id, payment_method_id,
    sale_datetime, amount_sold, unit_price, discount_amount
)
SELECT
    fi.inventory_id,
    c.customer_id,
    e.employee_id,
    pm.payment_method_id,
    '2026-03-01 14:10:00',
    60.00,
    6.80,
    8.00
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN fuel.customer c ON LOWER(c.email) = 'ewa@mail.com'
INNER JOIN fuel.employee e ON LOWER(e.email) = 'marta@orlen.pl'
INNER JOIN fuel.payment_method pm ON LOWER(pm.method_name) = 'mobilepay'
WHERE LOWER(fs.name) = 'orlen prague north'
  AND LOWER(ft.name) = 'lpg'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.sale s
      WHERE s.inventory_id = fi.inventory_id
        AND s.sale_datetime = '2026-03-01 14:10:00'
        AND s.customer_id = c.customer_id
  );

-- 5
INSERT INTO fuel.sale (
    inventory_id, customer_id, employee_id, payment_method_id,
    sale_datetime, amount_sold, unit_price, discount_amount
)
SELECT
    fi.inventory_id,
    c.customer_id,
    e.employee_id,
    pm.payment_method_id,
    '2026-03-10 16:30:00',
    40.00,
    6.50,
    15.00
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN fuel.customer c ON LOWER(c.email) = 'lukasz@mail.com'
INNER JOIN fuel.employee e ON LOWER(e.email) = 'tomasz@bp.pl'
INNER JOIN fuel.payment_method pm ON LOWER(pm.method_name) = 'revolut'
WHERE LOWER(fs.name) = 'bp vienna central'
  AND LOWER(ft.name) = 'bio diesel'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.sale s
      WHERE s.inventory_id = fi.inventory_id
        AND s.sale_datetime = '2026-03-10 16:30:00'
        AND s.customer_id = c.customer_id
  );

-- 6
INSERT INTO fuel.sale (
    inventory_id, customer_id, employee_id, payment_method_id,
    sale_datetime, amount_sold, unit_price, discount_amount
)
SELECT
    fi.inventory_id,
    c.customer_id,
    e.employee_id,
    pm.payment_method_id,
    '2026-04-01 11:00:00',
    70.00,
    7.10,
    0.00
FROM fuel.fuel_inventory fi
INNER JOIN fuel.fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel.fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN fuel.customer c ON LOWER(c.email) = 'olga@mail.com'
INNER JOIN fuel.employee e ON LOWER(e.email) = 'karolina@shell.pl'
INNER JOIN fuel.payment_method pm ON LOWER(pm.method_name) = 'cash'
WHERE LOWER(fs.name) = 'shell bratislava hub'
  AND LOWER(ft.name) = 'premium 100'
  AND NOT EXISTS (
      SELECT 1
      FROM fuel.sale s
      WHERE s.inventory_id = fi.inventory_id
        AND s.sale_datetime = '2026-04-01 11:00:00'
        AND s.customer_id = c.customer_id
  );


--TASK 5.1  Function that updates data in one of your tables

/*This function should take the following input arguments:
The primary key value of the row you want to update
The name of the column you want to update
The new value you want to set for the specified column

This function should be designed to modify the specified row in the table, 
updating the specified column with the new value.
*/

-- I choose customer table
-- Function allows flexible updates of customer attributes
-- without hardcoding column names, supporting dynamic data modifications

CREATE OR REPLACE FUNCTION update_column(
	p_id_value INT, --primary key value
	p_column_name TEXT, -- column name
	p_new_value TEXT -- new value. TEXT is used as a universal input type 
	--and then cast dynamically to the target column type retrieved from the system catalog.
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
	v_type TEXT;
BEGIN


-- Retrieve column data type dynamically from system catalog
	SELECT data_type
    INTO v_type
    FROM information_schema.columns
    WHERE table_schema = 'fuel'
		AND table_name  = 'customer'
		AND column_name = p_column_name;

-- Validate column existence
	IF v_type IS NULL THEN
    RAISE EXCEPTION 'Column % does not exist in table customer', p_column_name;
	END IF;

-- Dynamic SQL is used to allow updating any column.
-- format(%I) ensures safe handling of column names (prevents SQL injection).
-- USING clause safely binds input values.
	EXECUTE format(
		'UPDATE fuel.customer SET %I = $1::%s WHERE customer_id = $2',
		p_column_name, v_type
	)
	USING p_new_value,p_id_value;
END
$$

-- USAGE EXAMPLES:

--update text column
SELECT update_column(2,'last_name','Skłodowska');

--update date column
SELECT update_column(2,'registration_date','2026-04-20');


--nonexisting column 
SELECT update_column(2,'registration','2026-04-20');

--Expected output: Error:Column registration does not exist in table customer


-- Retrieve column data type dynamically from system catalog
-- This allows correct casting of input value to match column type



-- Task 5.2
/*5.2 Create a function that adds a new transaction to your transaction table. 
You can define the input arguments and output format. 
Make sure all transaction attributes can be set with the function (via their natural keys). 
The function does not need to return a value but should confirm the successful insertion of the new transaction.
*/

CREATE OR REPLACE FUNCTION add_sale(
    p_station_name     VARCHAR,
    p_fuel_type_name   VARCHAR,
    p_customer_loyalty VARCHAR,
    p_employee_email   VARCHAR,
    p_payment_method   VARCHAR,
    p_sale_datetime    TIMESTAMP,
    p_amount_sold      NUMERIC(12,2),
    p_unit_price       NUMERIC(12,2),
    p_discount_amount  NUMERIC(12,2) DEFAULT 0
)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    v_inventory_id     INTEGER;
    v_customer_id      INTEGER;
    v_employee_id      INTEGER;
    v_payment_id       INTEGER;
    v_new_sale_id      INTEGER;
BEGIN

-- Retrieve inventory_id using natural keys (station and fuel type)
    SELECT fi.inventory_id
    INTO v_inventory_id
    FROM fuel.fuel_inventory fi
    INNER JOIN fuel_station  fs ON fs.station_id   = fi.station_id
    INNER JOIN fuel_type     ft ON ft.fuel_type_id = fi.fuel_type_id
    WHERE LOWER(fs.name) = LOWER(p_station_name) --Station name is unique 
      AND LOWER(ft.name) = LOWER(p_fuel_type_name); -- fuel_type_name is unique

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Inventory not found for station "%" and fuel type "%"',
            p_station_name, p_fuel_type_name;
    END IF;

-- Retrieve customer_id using loyalty card number (natural key)
    SELECT customer_id
    INTO v_customer_id
    FROM customer
    WHERE LOWER(loyalty_number) = LOWER(p_customer_loyalty);

IF NOT FOUND THEN
        RAISE EXCEPTION 'Customer with loyalty card number "%" not found',
            p_customer_loyalty;
    END IF;

    -- 3. Retrieve employee_id using email
    SELECT employee_id
    INTO v_employee_id
    FROM fuel.employee
    WHERE LOWER(email) = LOWER(p_employee_email);

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Employee with emial: "%"  not found',
            p_employee_email;
    END IF;

    -- 4. Retrieve payment_method_id using method name
    SELECT payment_method_id
    INTO v_payment_id
    FROM fuel.payment_method
    WHERE LOWER(method_name) = LOWER(p_payment_method);

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Payment method "%" not found',
            p_payment_method;
    END IF;

-- 5. Insert new transaction and output new sale_id
    INSERT INTO fuel.sale (
        inventory_id, customer_id, employee_id,
        payment_method_id, sale_datetime,
        amount_sold, unit_price, discount_amount
    )
    VALUES (
        v_inventory_id, v_customer_id, v_employee_id,
        v_payment_id, p_sale_datetime,
        p_amount_sold, p_unit_price, p_discount_amount
    )
    RETURNING sale_id INTO v_new_sale_id;

    -- 6. Return confirmation
    RETURN format(
        'Transaction successfully added. sale_id = %s | Station: %s | Fuel type: %s | Quantity: %s L | Amount: %s PLN',
        v_new_sale_id, p_station_name, p_fuel_type_name,
        p_amount_sold, (p_amount_sold * p_unit_price) - p_discount_amount
    );

END;
$$;

-- Example usage:

SELECT add_sale(
    'Orlen Warsaw Center',  -- station
    'Petrol 95',            -- fuel type
    'L001',                 -- customer loyalty card number
    'jan@orlen.pl',         -- employee email
    'Visa',                 -- payment method
    '2026-04-24 10:30:00',  -- date and time
    45.00,                  -- quantity (liters)
    6.45,                   -- unit price
    5.00                    -- discount (optional, default 0)
);


-- Task 6.6. View
/*Create a view that presents analytics for the most recently added quarter in your database. 
Ensure that the result excludes irrelevant fields such as surrogate keys and duplicate entries.*/


CREATE OR REPLACE VIEW vw_quarterly_sales_analytics AS

WITH latest_quarter AS (
    -- Identify the most recent completed quarter in the dataset
    SELECT
        DATE_TRUNC('quarter', MAX(sale_datetime)) AS quarter_start
    FROM fuel.sale
)

SELECT
    -- Transaction timestamp and derived period label
    s.sale_datetime,
    'Q' || EXTRACT(QUARTER FROM lq.quarter_start)
        || ' ' || EXTRACT(YEAR FROM lq.quarter_start) AS quarter,

    -- Sales metrics
    s.amount_sold,
    s.unit_price,
    s.discount_amount,
    ROUND(
        (s.amount_sold * s.unit_price) - COALESCE(s.discount_amount, 0),
        2
    ) AS total_amount,

    -- Payment method attributes
    pm.method_name AS payment_method,
    pm.method_type AS payment_type,

    -- Fuel station and fuel type attributes
    fs.name AS station_name,
    ft.name AS fuel_type,
    ft.unit_of_measure,
    ft.octane_rating,

    -- Customer information (excluding sensitive fields)
    c.first_name || ' ' || c.last_name AS customer_full_name,
    c.loyalty_number,

    -- Employee information (excluding sensitive fields)
    e.first_name || ' ' || e.last_name AS employee_full_name,
    e.position

FROM fuel.sale s

INNER JOIN payment_method pm ON pm.payment_method_id = s.payment_method_id
INNER JOIN fuel_inventory fi ON fi.inventory_id = s.inventory_id
INNER JOIN fuel_station fs ON fs.station_id = fi.station_id
INNER JOIN fuel_type ft ON ft.fuel_type_id = fi.fuel_type_id
INNER JOIN customer c ON c.customer_id = s.customer_id
INNER JOIN employee e ON e.employee_id = s.employee_id

CROSS JOIN latest_quarter lq

-- Filter data to the most recent full quarter
WHERE s.sale_datetime >= lq.quarter_start
  AND s.sale_datetime <  lq.quarter_start + INTERVAL '3 months';


/*The view vw_quarterly_sales_analytics provides an analytical dataset focused on the most recent complete quarter available in the database. 
It automatically determines the latest quarter based on transaction dates and filters sales data accordingly.

The view presents business-ready information by removing surrogate keys and combining relevant details about sales transactions, payment methods, fuel stations, fuel types, customers, and employees.

It is designed for reporting and BI tools, enabling direct analysis of sales performance without additional data transformation.*/

--Usage examples:

--Most popular fuel types
SELECT
    fuel_type,
    SUM(amount_sold) AS total_volume
FROM vw_quarterly_sales_analytics
GROUP BY fuel_type
ORDER BY total_volume DESC;


--Sales by payment method
SELECT
    payment_method,
    SUM(total_amount) AS total_sales
FROM vw_quarterly_sales_analytics
GROUP BY payment_method;


--TASK 7. Create a read-only role for the manager. 
--This role should have permission to perform SELECT queries on the database tables, 
--and also be able to log in. Please ensure that you adhere to best practices for database security when defining this role



-- 1. Create a role that can log in
-- This role will be used by the manager
CREATE ROLE manager_role
LOGIN
PASSWORD 'StrongPassword123!'  -- TODO: replace with a secure password
NOSUPERUSER                    -- prevents full administrative access
NOCREATEDB                     -- cannot create new databases
NOCREATEROLE                   -- cannot create or manage roles
NOINHERIT;                     -- does not inherit other roles automatically



-- SECURITY NOTE:
-- It is not recommended to hardcode passwords directly in the script,
-- as this creates a security risk and makes the code less portable.
-- Instead, passwords should be managed externally (e.g., environment variables
-- or configuration settings).
-- A safer approach is to use:
-- PASSWORD current_setting('app.manager_password')
-- This allows the password to be dynamically retrieved from the database
-- configuration at runtime, improving security and flexibility.
--
-- Example:
-- CREATE ROLE manager_role
-- LOGIN
-- PASSWORD current_setting('app.manager_password');

-- The password is hardcoded in this script for demonstration and testing purposes only.
-- In controlled academic or local development environments, this approach simplifies
-- setup and ensures the script is fully reproducible without additional configuration.
-- In production systems, this practice should be avoided in favor of secure
-- external password management (e.g., environment variables or secrets managers).

-- 2. Allow the role to connect to the database
GRANT CONNECT ON DATABASE fuel_station_network_db TO manager_role;


-- 3. Allow usage of the schema (required to access objects inside it)
GRANT USAGE ON SCHEMA fuel TO manager_role;


-- 4. Grant SELECT permission on all existing tables
-- This ensures the manager can read all business data
GRANT SELECT ON ALL TABLES IN SCHEMA fuel TO manager_role;


-- 5. Ensure that any new tables created in the future
-- will automatically grant SELECT access to this role
ALTER DEFAULT PRIVILEGES IN SCHEMA fuel
GRANT SELECT ON TABLES TO manager_role;


-- 6. Remove default access for all users (PUBLIC role)
-- This prevents unintended access to database objects
REVOKE ALL ON SCHEMA fuel FROM PUBLIC;


-- The manager_role now:
-- ✔ can log in to the database
-- ✔ can read (SELECT) all tables
-- ✔ cannot modify data (no INSERT, UPDATE, DELETE)
-- ✔ cannot change database structure
-- ✔ follows the principle of least privilege

-- EXAMPLE USAGE OF manager_role (READ-ONLY ROLE)


-- 1. CREATE USER AND ASSIGN ROLE

-- Create a database user for the manager
CREATE USER manager_user WITH PASSWORD 'ManagerPass123!';

-- Grant the read-only role to the user
GRANT manager_role TO manager_user;

-- SIMULATE LOGIN AS MANAGER

-- Switch to manager role (for testing purposes)
SET ROLE manager_role;

-- Manager can read data from fuel_station table
SELECT * FROM fuel.fuel_station;

-- Manager can check fuel inventory
SELECT inventory_id, quantity, station_id FROM fuel.fuel_inventory;

-- Manager can analyze sales data
SELECT sale_id, sale_datetime, amount_sold, unit_price
FROM fuel.sale;

--  INVALID OPERATIONS (SHOULD FAIL)


-- Attempt to insert data (should fail)
INSERT INTO fuel.fuel_station (name, address_id)
VALUES ('Test Station', 1);
--output ERROR: permission denied for table fuel_station

-- Attempt to update data (should fail)
UPDATE fuel.fuel_inventory
SET quantity = 0
WHERE inventory_id = 1;
--output ERROR: permission denied for table fuel_inventory

-- Attempt to delete data (should fail)
DELETE FROM fuel.sale
WHERE sale_id = 1;
--output ERROR: permission denied for table sale

-- 5. INVALID STRUCTURE MODIFICATION (SHOULD FAIL)

-- Attempt to create a table (should fail)
CREATE TABLE fuel.test_table (
    id INT
);
--output ERROR: permission denied for schema fuel

-- Attempt to drop a table (should fail)
DROP TABLE fuel.fuel_station;
--output: ERROR: must be owner of table fuel_station


-- Return to previous role
RESET ROLE;
