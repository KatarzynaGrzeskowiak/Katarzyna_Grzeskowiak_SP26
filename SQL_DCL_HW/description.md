The purpose of this task is to grant and revoke permission to manipulate data and also get acquainted with row-level security in practice.

# Task 1. Figure out what security precautions are already used in your 'dvd_rental' database.  Prepare description
Focus on:
  * Existing users/roles and their permissions
  * Table-level privileges
  * Any existing row-level security policies
  * Database-level settings like connection limits or authentication methods

Prepare a detailed description in a text or docx file. Include SQL queries you used and their outputs for evidence
Explain whether it is sufficient or risky. Identify at least one potential security vulnerability and suggest an improvement


# Task 2. Implement role-based authentication model for dvd_rental database
  1. Create a new user with the username "rentaluser" and the password "rentalpassword". Give the user the ability to connect to the database but no other permissions.
  2. Grant "rentaluser" permission allows reading data from the "customer" table. Сheck to make sure this permission works correctly: write a SQL query to select all customers.
  3. Create a new user group called "rental" and add "rentaluser" to the group. 
  4. Grant the "rental" group INSERT and UPDATE permissions for the "rental" table. Insert a new row and update one existing row in the "rental" table under that role. 
  5. Revoke the "rental" group's INSERT permission for the "rental" table. Try to insert new rows into the "rental" table make sure this action is denied.
  6. Create a personalized role for any customer already existing in the dvd_rental database. The name of the role name must be client_{first_name}_{last_name} (omit curly brackets). The customer's payment and rental history must not be empty.

For each permission change:
  * Demonstrate both successful and denied access
  * Provide SQL query showing the error message when access is restricted



# Task 3. Implement row-level security
Read about row-level security (https://www.postgresql.org/docs/12/ddl-rowsecurity.html)
Configure that role so that the customer can only access their own data in the "rental" and "payment" tables.
Write a query to make sure this user sees only their own data and one to show zero rows or error
As a result you have to demonstrate:
  * access to allowed records
 * denied access to other users’ records



# Task 4. Prepare answers to the following questions
  1. How can one restrict access to certain columns of a database table?
  2. What is the difference between user identification and user authentication?
  3. What are the recommended authentication protocols for PostgreSQL?
  4. What is proxy authentication in PostgreSQL and what is it for? Why does it make the previously discussed role-based access control easier to implement?

For each answer:
* Provide a practical example from the dvd_rental database
* Describe a real scenario where this concept is used

# Result
Submit the result as a separate single txt file: SQL_DCL_Name_Surname_HW_Task1.txt or docx
Submit the result as a separate sql file: SQL_DCL_Name_Surname_HW_Tasks_2_3.sql for the 2-3 tasks
Submit the result as a separate single txt file: SQL_DCL_Name_Surname_HW_Task4.txt or docx
name of the PR should be: SQL_DCL_HW
name of the Branch should be: SQL_DCL_HW
In the answer field, please provide your repository link

