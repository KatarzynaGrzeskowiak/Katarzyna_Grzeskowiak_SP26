CREATE TABLE IF NOT EXISTS BL_CL.LOG_TABLE (
    log_id SERIAL PRIMARY KEY,
    procedure_name VARCHAR(100),
    rows_affected INT,
    log_message VARCHAR(255),
    log_datetime TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
