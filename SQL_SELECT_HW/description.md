# Notes - for all tasks below
1. Commit CTE , Subquery and JOIN solutions per each task.
    * describe the advantages and disadvantages of each solution (logical complexity, resource usage, limitations, performance, query readability, etc)
    * explain which solution you would use in production and why
    * if you cannot solve each task in three ways, you need to explain why

2. While performing your practice, you can find the missing details in the task description needed to complete it successfully. Feel free to approach mentors for assistance in our chat.
3. Before each of your query, include the task's conditions as a comment.
4. Provide a list assumptions you made and an explanation of how you interpreted the task's business logic, following our discussion in chat. 
5. Don't forget to insert the schema name before table names
6. IIDs should not be hardcoded
7. Don't use column number in GROUP BY and ORDER BY
8. Specify JOIN types (INNER/RIGHT/LEFT/CROSS) and in the comments describe how type of joins affect the result set
9. Use code formatting standards
10. Window functions are not allowed, just use standard SQL constructs.
11. We request you test your work before commit it. Code should run w/o errors
12. While we accept (but do not recommend it at this stage of training) the use of AI tools to assist in solving problems, your solutions must meet the following criteria:

  * You must be able to explain your solution during the review of your task and during screening
  * Ensure all attributes used in your queries exist in the provided database schema
  * Verify that your solutions are logically sound and align with the task requirements
  * Test your code on the current database to confirm it executes without errors
  * Submit fully functional code, as non-working solutions, especially marked as AI-generated, will result in a grade of 0




 # Part 1: Write SQL queries to retrieve the following data. 
1. The marketing team needs a list of animation movies between 2017 and 2019 to promote family-friendly content in an upcoming season in stores. Show all animation movies released during this period with rate more than 1, sorted alphabetically
2. The finance department requires a report on store performance to assess profitability and plan resource allocation for stores after March 2017. Calculate the revenue earned by each rental store after March 2017 (since April) (include columns: address and address2 – as one column, revenue)
3. The marketing department in our stores aims to identify the most successful actors since 2015 to boost customer interest in their films. Show top-5 actors by number of movies (released after 2015) they took part in (columns: first_name, last_name, number_of_movies, sorted by number_of_movies in descending order)
4. The marketing team needs to track the production trends of Drama, Travel, and Documentary films to inform genre-specific marketing strategies. Show number of Drama, Travel, Documentary per year (include columns: release_year, number_of_drama_movies, number_of_travel_movies, number_of_documentary_movies), sorted by release year in descending order. Dealing with NULL values is encouraged)



# Part 2: Solve the following problems using SQL
1. The HR department aims to reward top-performing employees in 2017 with bonuses to recognize their contribution to stores revenue. Show which three employees generated the most revenue in 2017? 

## Assumptions: 
 * staff could work in several stores in a year, please indicate which store the staff worked in (the last one);
 * if staff processed the payment then he works in the same store; 
 * take into account only payment_date



2. The management team wants to identify the most popular movies and their target audience age groups to optimize marketing efforts. Show which 5 movies were rented more than others (number of rentals), and what's the expected age of the audience for these movies? To determine expected age please use ['Motion Picture Association film rating system'](https://en.wikipedia.org/wiki/Motion_Picture_Association_film_rating_system)


# Part 3. Which actors/actresses didn't act for a longer period of time than the others? 
The stores’ marketing team wants to analyze actors' inactivity periods to select those with notable career breaks for targeted promotional campaigns, highlighting their comebacks or consistent appearances to engage customers with nostalgic or reliable film stars
The task can be interpreted in various ways, and here are a few options (provide solutions for each one):
V1: gap between the latest release_year and current year per each actor;
V2: gaps between sequential films per each actor;




# Result
Submit the result as an sql. file and place it in your git repository: SQL_SELECT_Name_Surname_HW.sql
name of the PR should be: SQL_SELECT_HW
name of the Branch should be: SQL_SELECT_HW
In the 'Answer' section below in Learn, please provide your repository link

