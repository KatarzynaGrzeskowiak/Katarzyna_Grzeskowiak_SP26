USE kgrzeskowiak_schema;

-- ============================================
-- 1. TABLE
-- ============================================

CREATE TABLE IF NOT EXISTS customers (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    registration_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
);


-- ============================================
-- 2. SAMPLE DATA
-- ============================================

INSERT INTO customers
    (first_name, last_name, email, registration_date, status)
VALUES
    ('Anna', 'Kowalska', 'anna.kowalska@example.com', '2026-01-15', 'ACTIVE'),
    ('Jan', 'Nowak', 'jan.nowak@example.com', '2026-02-10', 'ACTIVE'),
    ('Piotr', 'Wisniewski', 'piotr.wisniewski@example.com', '2026-03-05', 'INACTIVE'),
    ('Maria', 'Wojcik', 'maria.wojcik@example.com', '2026-04-20', 'ACTIVE')
ON DUPLICATE KEY UPDATE
    first_name = VALUES(first_name),
    last_name = VALUES(last_name),
    registration_date = VALUES(registration_date),
    status = VALUES(status);


-- ============================================
-- 3. VIEW
-- ============================================

CREATE OR REPLACE VIEW active_customers AS
SELECT
    customer_id,
    first_name,
    last_name,
    email,
    registration_date
FROM customers
WHERE status = 'ACTIVE';


-- ============================================
-- 4. PROCEDURE
-- ============================================

DROP PROCEDURE IF EXISTS get_customers_by_status;


CREATE PROCEDURE get_customers_by_status(IN p_status VARCHAR(20))
BEGIN
    SELECT
        customer_id,
        first_name,
        last_name,
        email,
        registration_date,
        status
    FROM customers
    WHERE status = p_status
    ORDER BY customer_id;
END 