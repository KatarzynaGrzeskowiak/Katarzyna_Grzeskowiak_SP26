--Task 2.1. Create table ‘table_to_delete’ and fill it with the following query:

CREATE TABLE table_to_delete AS
SELECT 'veeeeeeery_long_string' || x AS col
FROM generate_series(1,(10^7)::int) x; -- generate_series() creates 10^7 rows of sequential numbers from 1 to 10000000 (10^7)


--The table_to_delete table was created using the generate_series function, which generated 10,000,000 rows containing long text values.

--Task 2.2. Lookup how much space this table consumes with the following query:


               SELECT *, pg_size_pretty(total_bytes) AS total,
                                    pg_size_pretty(index_bytes) AS INDEX,
                                    pg_size_pretty(toast_bytes) AS toast,
                                    pg_size_pretty(table_bytes) AS TABLE
               FROM ( SELECT *, total_bytes-index_bytes-COALESCE(toast_bytes,0) AS table_bytes
                               FROM (SELECT c.oid,nspname AS table_schema,
                                                               relname AS TABLE_NAME,
                                                              c.reltuples AS row_estimate,
                                                              pg_total_relation_size(c.oid) AS total_bytes,
                                                              pg_indexes_size(c.oid) AS index_bytes,
                                                              pg_total_relation_size(reltoastrelid) AS toast_bytes
                                              FROM pg_class c
                                              LEFT JOIN pg_namespace n ON n.oid = c.relnamespace
                                              WHERE relkind = 'r'
                                              ) a
                                    ) a
               WHERE table_name LIKE '%table_to_delete%';
               
--Before performing any operations, the table consumed the following space:
--
--total_bytes: 602 611 712 bytes
--table_bytes: 602 603 520 bytes
--index: 0
--toast_bytes: 8 192 bytes  
            
--total: 575MB
--table: 575MB
--index: 0
--toast: 8 192 bytes
-- row_estimate: 10 000 898 
 
-- The difference between raw byte values and displayed MB values is due to rounding performed by the pg_size_pretty function and the use of binary units (MiB instead of decimal MB).
-- It converts byte values into human-readable format.           
-- total = (table + index + toast)
               
-- The row_estimate value is an approximation provided by PostgreSQL based on statistical data. The slight difference between the estimated 
-- and actual number of rows is due to the use of outdated or approximate statistics, as well as rounding in the estimation process. This behavior is normal and expected. 

--TOAST (The Oversized-Attribute Storage Technique) is a mechanism used by PostgreSQL to store large data values outside the main table. 
--When a column value exceeds a certain size, it is stored in a separate TOAST table, and only a reference to that data is kept in the main table.
--In this case, the toast_bytes value represents the disk space used to store these large values outside the main table.
               
 --Task 2.3. Issue the following DELETE operation on ‘table_to_delete’:
               
DELETE FROM table_to_delete
WHERE REPLACE(col, 'veeeeeeery_long_string','')::int % 3 = 0; -- removes 1/3 of all rows               
               
               
 /* Task:
  * a) Note how much time it takes to perform this DELETE statement;
      b) Lookup how much space this table consumes after previous DELETE;
      c) Perform the following command (if you're using DBeaver, press Ctrl+Shift+O to observe server output (VACUUM results)): VACUUM FULL VERBOSE table_to_delete;
      d) Check space consumption of the table once again and make conclusions;
      e) Recreate ‘table_to_delete’ table;*/
 

-- a) Time - The DELETE operation took approximately 26 seconds to complete.

-- b) Space after DELETE - After executing the DELETE statement, the table size remained almost unchanged: Total: 575 MB
--		This is because deleted rows are not physically removed from disk immediately.

-- c) VACUUM FULL - The VACUUM FULL command was executed, which rewrites the table and reclaims unused space.
		/*OUTPUT: "odkurzanie "public.table_to_delete"
				"public.table_to_delete": found 0 removable, 6666667 nonremovable row versions in 73536 pages"*/
	--The VACUUM operation reported 0 removable rows and a large number of non-removable row versions, indicating that most data in the table was still active.

	-- The regular VACUUM cleans up dead tuples, but does not reduce the physical size of the table, 
	-- 	while VACUUM FULL rewrites the table and reduces its size.
	-- As a result, the table continues to occupy the same amount of disk space until a VACUUM FULL is performed.

-- d) Space after VACUUM FULL - After executing VACUUM FULL, the table size was significantly reduced: Total: 383 MB.
-- Conclusion: 
-- 	After executing DELETE, the table size did not decrease because PostgreSQL does not immediately remove deleted rows from disk. 
--		Instead, it marks them as dead tuples, which still occupy physical space.
--	After executing VACUUM FULL, the table size was significantly reduced because the command physically rewrites the table and removes dead tuples, reclaiming unused disk space.

-- e) Recreating the table - The table was recreated to restore the initial dataset for further testing.
	-- I use DROP TABLE table_to_delete; to firstly remove table completely and then recreate it once again.            
 
     DROP TABLE table_to_delete;          
               
/*Task 2.4. Issue the following TRUNCATE operation: TRUNCATE table_to_delete;
      a) Note how much time it takes to perform this TRUNCATE statement.
      b) Compare with previous results and make conclusion.
      c) Check space consumption of the table once again and make conclusions;*/
               
               
               
--4. TRUNCATE operation:
--a) Time - The TRUNCATE operation completed almost instantly, significantly faster than DELETE. Time: 0,055s

--b) Comparison: TRUNCATE is much faster than DELETE because it does not remove rows one by one but instead deallocates the entire table at once.

--c) Space after TRUNCATE - After TRUNCATE, the table space was reduced to a minimal size: Total: 8192 bytes           
               

/*Task 2.5. Hand over your investigation's results to your mentor. The results must include:
      a) Space consumption of ‘table_to_delete’ table before and after each operation;
      b) Compare DELETE and TRUNCATE in terms of:
			execution time
			disk space usage
			transaction behavior
			rollback possibility

      c) Explain:
			why DELETE does not free space immediately
			why VACUUM FULL changes table size
			why TRUNCATE behaves differently
			how these operations affect performance and storage*/

/* 2.5. Results and conclusions:
a) Space consumption before and after each operation

	Before any operations, the table occupied approximately:
	
	Total: 575 MB
	Table: 575 MB
	Index: 0 MB
	Toast: 8 KB

	After the DELETE operation, the table size remained almost unchanged at approximately 575 MB, because deleted rows were only marked as dead tuples and not physically removed.

	After executing VACUUM FULL, the table size was significantly reduced to approximately 383 MB, as the table was physically rewritten and dead tuples were removed.

	After the TRUNCATE operation, the table size was reduced to a minimal value (8 KB), since all data was immediately removed.

b) Comparison of DELETE and TRUNCATE

	Execution time:

		DELETE is significantly slower because it processes rows individually.
		TRUNCATE is much faster because it removes all rows at once without scanning them.

	Disk space usage:

		DELETE does not free disk space immediately, while TRUNCATE releases space instantly.

	Transaction behavior:

		DELETE operates at the row level and is fully transactional.
		TRUNCATE is a more structural operation and behaves similarly to DDL commands (e.g., it requires an exclusive lock and is much faster than DELETE), although it can still be rolled back within a transaction.

	Rollback possibility:

		Both DELETE and TRUNCATE can be rolled back if executed within a transaction, but TRUNCATE is less flexible and has more restrictions.

c) Explanations

	Why DELETE does not free space immediately:

		DELETE does not physically remove rows from the disk. Instead, it marks them as dead tuples, which still occupy space until a vacuum process is performed.

	Why VACUUM FULL changes table size:

		VACUUM FULL rewrites the table, removes dead tuples, and compacts the data, which results in freeing unused disk space and reducing the table size. It also requires an exclusive lock on the table during execution.

	Why TRUNCATE behaves differently:

		TRUNCATE removes all rows by deallocating the table storage at the system level, without scanning individual rows, making it much faster than DELETE.

	How these operations affect performance and storage:

		DELETE provides more control but is slower and leaves unused space.
		VACUUM FULL improves storage efficiency but is resource-intensive.
		TRUNCATE is the most efficient operation for removing all data, as it quickly frees disk space and minimizes overhead.
     	Overall, DELETE is suitable for selective row removal, while TRUNCATE is the best choice for quickly removing all data from a table, especially when the goal is to reset the table. 
     	Therefore, the choice of operation depends on whether selective deletion or full table reset is required.