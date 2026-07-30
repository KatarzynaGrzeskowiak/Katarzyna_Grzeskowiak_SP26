CREATE OR REPLACE PROCEDURE BL_CL.PR_INSERT_LOG(
    p_proc_name VARCHAR,
    p_rows_affected INT,
    p_message VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
 IF EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = 'bl_cl'
          AND table_name = 'log_table'
    ) THEN
        INSERT INTO BL_CL.LOG_TABLE (
            procedure_name,
            rows_affected,
            log_message
        )
        VALUES (
            p_proc_name,
            p_rows_affected,
            p_message
        );
    END IF;
END;
$$;
