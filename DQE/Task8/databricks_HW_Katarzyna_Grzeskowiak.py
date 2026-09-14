# Databricks notebook source
# MAGIC %md
# MAGIC ## Databricks Homework
# MAGIC Since in July 2025 Databricks Community Edition was deprecated and instead of creating separate cluster they are being provided in serverless mode it will be easier for you to work with data - since all the data and tables will be saving not only when cluster as active.
# MAGIC
# MAGIC So, no separate activities for cluser creating should be executed - it will be autoattached/started when you will execute any of the cells below.
# MAGIC
# MAGIC
# MAGIC Please, create table in the default schema using file Sales_December_2019.csv. On the left found Catalog => Add Data => Drop files to upload, or click to browse => Sales_December_2019.csv After file will be uploaded, just need to confirm that table should be uploaded.
# MAGIC
# MAGIC  Make sure that the first row is header selected => Create Table. Table will be created with name that you specified (sales_december_2019 by default) You will be able to change the table name later if needed.

# COMMAND ----------

# MAGIC %md
# MAGIC PySpark can process SQL queries as a text. In other words you don't need to switch cell language to SQL.
# MAGIC 1. Write data from table that you created into the dataframe using PySpark with SQL query. Show data in the dataframe

# COMMAND ----------

# Create DataFrame from SQL query
df = spark.sql("SELECT * FROM workspace.default.sales_december_2019")
df.show()

# COMMAND ----------

# MAGIC %md
# MAGIC Any notebook can be parameterized using dbutils.widgets. Try to add one parameter "Product_name" and select data from dataframe filtered by value from this parameter. 
# MAGIC
# MAGIC 2. Select data where product = "product_name" from dataframe using PySpark

# COMMAND ----------

# Your code here
dbutils.widgets.text("Product_name", "AAA Batteries (4-pack)")
product_name = dbutils.widgets.get("Product_name")

from pyspark.sql import functions as F

filtered_df = df.filter(F.trim(df.Product) == F.trim(F.lit(product_name)))
filtered_df.show(truncate=False)

# COMMAND ----------

# MAGIC %md
# MAGIC As well as in SQL, in PySpark you can use aggregate functions. Package pyspark.sql.functions contains all aggregated function from SQL. Try to perform simple aggregation with dataframe. Don't forget, that column types, which you want to calculate, shoud be numerical.  
# MAGIC 3. Calculate the sales for each product, including the number of products sold

# COMMAND ----------

from pyspark.sql import functions as F

# The source CSV contains repeated header rows in the middle of the file
# (a known characteristic of this dataset, likely caused by merging multiple
# exported files). These rows have "Quantity Ordered" as a literal string value
# instead of an actual quantity, so we filter them out before casting to numeric types.
df_clean = df.filter(F.col("Quantity Ordered") != "Quantity Ordered")

# Cast text columns to numeric types so we can perform aggregations
df_numeric = df_clean.withColumn("Quantity Ordered", F.col("Quantity Ordered").cast("int")) \
                      .withColumn("Price Each", F.col("Price Each").cast("double")) \
                      .withColumn("Sales", F.col("Quantity Ordered") * F.col("Price Each"))

# Aggregate total sales and total quantity sold for each product
sales_agg = df_numeric.groupBy("Product").agg(
    F.sum("Sales").alias("total_sales"),
    F.sum("Quantity Ordered").alias("total_quantity_sold")
)
sales_agg.show()

# COMMAND ----------

# Check how many "Quantity Ordered" value apperas in column "Quantity Ordered" after get error: "[CAST_INVALID_INPUT] The value 'Quantity Ordered' of the type "STRING" cannot be cast to "INT" because it is malformed. Correct the value as per the syntax, or change its target type. Use `try_cast` to tolerate malformed input and return NULL instead. SQLSTATE: 22018

df.filter(F.col("Quantity Ordered") == "Quantity Ordered").count()

# COMMAND ----------

# MAGIC %md
# MAGIC In the PySpark you can perform dataframe profiling using one of two special commands or simple aggregated functions. Try to find special commands to complete this task or just use aggregated functions. Hint: please, сhange the column data types based on the data in them
# MAGIC
# MAGIC 4. Show data profiles output for the new dataframe of table sales_december_2019_csv: row count, min and max value for each column

# COMMAND ----------

# Your code here
profile_df = df_numeric.summary("count", "min", "max")
profile_df.show()

# COMMAND ----------

# MAGIC %md
# MAGIC
# MAGIC 5. Add new column to the dataframe from previous task with any default value that you want

# COMMAND ----------

#your code here
profile_df_with_col = profile_df.withColumn("status", F.lit("reviewed"))
profile_df_with_col.show()

# COMMAND ----------

# MAGIC %md
# MAGIC Temporary views are processed by cluster and always dropped when the session ends (when the cluster turns off).
# MAGIC
# MAGIC 6. Create temporary view from task 4 dataframe using PySpark and perform any select using SQL

# COMMAND ----------

# Your code here for view creation
profile_df_with_col.createOrReplaceTempView("sales_profile_view")


# COMMAND ----------

# MAGIC %sql
# MAGIC -- Your SQL code here
# MAGIC SELECT * FROM sales_profile_view

# COMMAND ----------

# check view creation
spark.sql("SHOW TABLES").show()