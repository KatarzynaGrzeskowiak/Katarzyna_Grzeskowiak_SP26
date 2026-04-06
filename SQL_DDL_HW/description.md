You have to implement a physical database based on the logical model presented earlier. This involves creating the necessary database objects, such as tables and indexes, and defining their properties and relationships to reflect the logical model.

# Create a physical database

1. Create a separate physical database and schema and give it an appropriate domain-related name. Use the relational model you've created while studying 'DB Basics module. Task: designing a logical data model on the chosen topic'. Make sure you have made any changes to your model after your mentor's comments. 
2. Ensure your physical database is in 3NF. Do not add extra columns, tables, or relations not specified in the logical model (if you made any additions, you should adjust the logical model accordingly and include comments explaining the reasons for those changes)
3. Use appropriate data types for each column (if the data type is different from what you specified in the logical module, explain in the comments why you made the change). Please also indicate in the comments what risks would result from choosing the wrong data type?
4. Apply DEFAULT values, and GENERATED ALWAYS AS columns as required.
5. Create relationships between tables using primary and foreign keys. Explain in the comments what happens if FK is missing
6. Apply five check constraints across the tables to restrict certain values, including
  1. date to be inserted, which must be greater than January 1, 2000
  2. inserted measured value that cannot be negative
  3. inserted value that can only be a specific value (as an example of gender)
  4. unique
  5. not null
  6. + For each constraint explain in the comments what incorrect data it prevents, what would happen without it.

7. Create tables in the correct DDL order: parent tables before child tables to avoid foreign key errors. Explain in the comments why order matters, what error would occur if order is wrong
8. After creating tables and adding all constraints, populate the tables with sample data generated, ensuring each table has at least two rows (for a total of 20+ rows in all the tables). Use INSERT statements with ON CONFLICT DO NOTHING or WHERE NOT EXISTS to avoid duplicates. Avoid hardcoding values where possible. Explain in the comments how you ensure consistency of inserted data, how relationships are preserved
9. Add a not null 'record_ts' field to each table using ALTER TABLE statements, set the default value to current_date, and check to make sure the value has been set for the existing rows.
10. Format your code according to SQL standards



## Note:
  * Your physical model should be in 3nf, all constraints, data types correspond your logical model
  * Your code must be reusable and rerunnable and executes without errors
  * Your code should not produces duplicates
  * Avoid hardcoding
  * Use appropriate data types
  * Add comments with explanation: 
    - what risks would result from choosing the wrong data type;
    - what kind of incorrect data each constraint helps avoid, and what could occur if that constraint were not in place;
    - what happens if FK is missing;
    - why the order of executing DDL statements is important, and what kind of errors can happen if the sequence is incorrect;
    - how you ensure consistency of inserted data, how relationships are preserved

  * Please attached a graphical image with your fixed logical model



# Result
  * Submit the result as a separate single sql file: SQL_DDL_Name_Surname_HW.sql
  * Add updated graphical image: DB_Name_Surname_HW_YourTopic_diagram_upd.png (Note: your mentor has provided feedback, you've updated the model accordingly and received approval. Please attach the final version together with the SQL DDL script. If you have time, also add the constraints from the DDL task)
  * name of the PR should be: SQL_DDL_HW
  * name of the Branch should be: SQL_DDL_HW
  * In the answer field, please provide your repository link

