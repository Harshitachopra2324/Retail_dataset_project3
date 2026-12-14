/* =====================================================================
   PROJECT   : Retail Sales - Exploratory Data Analysis (SQL)
   COMPANY   : NextHikes IT Solutions - Project 3
   DATASET   : retail_cleaned_dataset.csv (100,000 rows x 24 columns)
   DATABASE  : MySQL 8.0+ (also runs on MariaDB 10.5+)
   TOOL      : MySQL Workbench / VS Code
   INPUT     : table retail_sales, created and loaded by
               retail_eda_data_load.sql (RUN THAT FILE FIRST)
               (data = 01_data/cleaned/retail_cleaned_dataset.csv,
                created by 02_python/eda_project_main.ipynb, Section 11)
   OUTPUT    : views in Section 11, exported to 04_powerbi/data and
               05_tableau/data for the dashboards

   CONTENTS
     SECTION 1-2: Database setup and data loading (file retail_eda_data_load.sql)
     SECTION 3  : Data validation and quality checks
     SECTION 4  : Univariate analysis
     SECTION 5  : Bivariate analysis
     SECTION 6  : Multivariate analysis
     SECTION 7  : Outlier detection (IQR method)
     SECTION 8  : Correlation analysis
     SECTION 9  : Skewness and kurtosis
     SECTION 10 : Business insights (advanced SQL)
     SECTION 11 : Views for Power BI and Tableau
     SECTION 12 : Project brief checks (Z-score, multivariate examples)
   ===================================================================== */


/* =====================================================================
   SECTIONS 1-2 : DATABASE SETUP AND DATA LOADING
   These steps are in  retail_eda_data_load.sql.  Run that file first
   (File > Run SQL Script...), then run this analysis script.
   ===================================================================== */

USE retail_eda;

-- Confirm that the data is loaded (expected: 100000)
SELECT COUNT(*) AS total_rows FROM retail_sales;


/* =====================================================================
   SECTION 3 : DATA VALIDATION AND QUALITY CHECKS
   ===================================================================== */

-- 3.1 Preview of the data
SELECT * FROM retail_sales LIMIT 10;

-- 3.2 Table structure
DESCRIBE retail_sales;

-- 3.3 Row count, unique orders and unique customers
SELECT COUNT(*)                    AS total_rows,
       COUNT(DISTINCT order_id)    AS unique_orders,
       COUNT(DISTINCT customer_id) AS unique_customers
FROM retail_sales;

-- 3.4 Missing values check (every value should be 0)
SELECT
    SUM(customer_id IS NULL)         AS null_customer_id,
    SUM(age IS NULL)                 AS null_age,
    SUM(gender IS NULL)              AS null_gender,
    SUM(city IS NULL)                AS null_city,
    SUM(state IS NULL)               AS null_state,
    SUM(customer_segment IS NULL)    AS null_segment,
    SUM(order_date IS NULL)          AS null_order_date,
    SUM(product_category IS NULL)    AS null_category,
    SUM(product_subcategory IS NULL) AS null_subcategory,
    SUM(product_price IS NULL)       AS null_price,
    SUM(quantity IS NULL)            AS null_quantity,
    SUM(discount_percentage IS NULL) AS null_discount,
    SUM(final_price IS NULL)         AS null_final_price,
    SUM(payment_method IS NULL)      AS null_payment,
    SUM(shipping_type IS NULL)       AS null_shipping,
    SUM(delivery_days IS NULL)       AS null_delivery_days,
    SUM(return_status IS NULL)       AS null_return_status
FROM retail_sales;

-- 3.5 Duplicate order check (expected: no rows)
SELECT order_id, COUNT(*) AS occurrences
FROM retail_sales
GROUP BY order_id
HAVING COUNT(*) > 1;

-- 3.6 Date range of the data
SELECT MIN(order_date) AS first_order_date,
       MAX(order_date) AS last_order_date,
       DATEDIFF(MAX(order_date), MIN(order_date)) AS days_covered
FROM retail_sales;

-- 3.7 Business rule check:
--     final_price must equal product_price x quantity x (1 - discount/100)
--     Expected mismatches: 0
SELECT COUNT(*) AS price_mismatch_rows
FROM retail_sales
WHERE ABS(final_price - (product_price * quantity * (1 - discount_percentage / 100))) > 0.01;

-- 3.8 Consistency check: is_returned must match return_status
SELECT return_status, is_returned, COUNT(*) AS total_rows
FROM retail_sales
GROUP BY return_status, is_returned;

-- 3.9 Valid range check (invalid values should be 0)
SELECT
    SUM(age NOT BETWEEN 18 AND 100)           AS invalid_age,
    SUM(product_price <= 0)                   AS invalid_price,
    SUM(quantity <= 0)                        AS invalid_quantity,
    SUM(discount_percentage NOT BETWEEN 0 AND 100) AS invalid_discount,
    SUM(delivery_days <= 0)                   AS invalid_delivery_days
FROM retail_sales;

-- 3.10 City to state mapping check
SELECT state, city, COUNT(*) AS orders
FROM retail_sales
GROUP BY state, city
ORDER BY state, city;


/* =====================================================================
   SECTION 4 : UNIVARIATE ANALYSIS
   ===================================================================== */

/* ---------- 4A. NUMERICAL COLUMNS ---------- */

-- 4.1 Descriptive statistics of all numerical columns
SELECT 'age' AS column_name, COUNT(age) AS cnt,
       ROUND(AVG(age), 2) AS mean_value, MIN(age) AS min_value, MAX(age) AS max_value,
       ROUND(STDDEV_SAMP(age), 2) AS std_dev
FROM retail_sales
UNION ALL
SELECT 'product_price', COUNT(*), ROUND(AVG(product_price), 2), MIN(product_price),
       MAX(product_price), ROUND(STDDEV_SAMP(product_price), 2)
FROM retail_sales
UNION ALL
SELECT 'quantity', COUNT(*), ROUND(AVG(quantity), 2), MIN(quantity),
       MAX(quantity), ROUND(STDDEV_SAMP(quantity), 2)
FROM retail_sales
UNION ALL
SELECT 'discount_percentage', COUNT(*), ROUND(AVG(discount_percentage), 2), MIN(discount_percentage),
       MAX(discount_percentage), ROUND(STDDEV_SAMP(discount_percentage), 2)
FROM retail_sales
UNION ALL
SELECT 'final_price', COUNT(*), ROUND(AVG(final_price), 2), MIN(final_price),
       MAX(final_price), ROUND(STDDEV_SAMP(final_price), 2)
FROM retail_sales
UNION ALL
SELECT 'delivery_days', COUNT(*), ROUND(AVG(delivery_days), 2), MIN(delivery_days),
       MAX(delivery_days), ROUND(STDDEV_SAMP(delivery_days), 2)
FROM retail_sales;

-- 4.2 Median, Q1 (25%), Q3 (75%) and IQR of all numerical columns
WITH unpivoted AS (
    SELECT 'age' AS col, age AS val FROM retail_sales
    UNION ALL SELECT 'product_price',       product_price       FROM retail_sales
    UNION ALL SELECT 'quantity',            quantity            FROM retail_sales
    UNION ALL SELECT 'discount_percentage', discount_percentage FROM retail_sales
    UNION ALL SELECT 'final_price',         final_price         FROM retail_sales
    UNION ALL SELECT 'delivery_days',       delivery_days       FROM retail_sales
),
ranked AS (
    SELECT col, val,
           ROW_NUMBER() OVER (PARTITION BY col ORDER BY val) AS rn,
           COUNT(*)     OVER (PARTITION BY col)              AS n
    FROM unpivoted
)
SELECT col AS column_name,
       MAX(CASE WHEN rn = CEIL(0.25 * n) THEN val END) AS q1,
       MAX(CASE WHEN rn = CEIL(0.50 * n) THEN val END) AS median,
       MAX(CASE WHEN rn = CEIL(0.75 * n) THEN val END) AS q3,
       MAX(CASE WHEN rn = CEIL(0.75 * n) THEN val END)
     - MAX(CASE WHEN rn = CEIL(0.25 * n) THEN val END) AS iqr
FROM ranked
GROUP BY col
ORDER BY col;

-- 4.3 Mode of quantity and delivery_days
SELECT 'quantity' AS column_name, quantity AS mode_value, COUNT(*) AS frequency
FROM retail_sales GROUP BY quantity ORDER BY frequency DESC LIMIT 1;

SELECT 'delivery_days' AS column_name, delivery_days AS mode_value, COUNT(*) AS frequency
FROM retail_sales GROUP BY delivery_days ORDER BY frequency DESC LIMIT 1;

-- 4.4 Age distribution (10-year buckets)
WITH bucketed AS (
    SELECT CAST(FLOOR(age / 10) * 10 AS UNSIGNED) AS bucket_start
    FROM retail_sales
)
SELECT CONCAT(bucket_start, '-', bucket_start + 9) AS age_bucket,
       COUNT(*) AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM bucketed
GROUP BY bucket_start
ORDER BY bucket_start;

-- 4.5 Product price distribution (price ranges of 10,000)
WITH bucketed AS (
    SELECT CAST(FLOOR(product_price / 10000) * 10000 AS UNSIGNED) AS bucket_start
    FROM retail_sales
)
SELECT CONCAT(bucket_start, '-', bucket_start + 9999) AS price_range,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM bucketed
GROUP BY bucket_start
ORDER BY bucket_start;

-- 4.6 Quantity distribution
SELECT quantity, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales
GROUP BY quantity
ORDER BY quantity;

-- 4.7 Discount percentage distribution (bins of 5)
WITH bucketed AS (
    SELECT CAST(FLOOR(discount_percentage / 5) * 5 AS UNSIGNED) AS bucket_start
    FROM retail_sales
)
SELECT CONCAT(bucket_start, '-', bucket_start + 4, '%') AS discount_range,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM bucketed
GROUP BY bucket_start
ORDER BY bucket_start;

-- 4.8 Final price distribution (bins of 25,000)
WITH bucketed AS (
    SELECT CAST(FLOOR(final_price / 25000) * 25000 AS UNSIGNED) AS bucket_start
    FROM retail_sales
)
SELECT CONCAT(bucket_start, '-', bucket_start + 24999) AS final_price_range,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM bucketed
GROUP BY bucket_start
ORDER BY bucket_start;

-- 4.9 Delivery days distribution
SELECT delivery_days, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales
GROUP BY delivery_days
ORDER BY delivery_days;

/* ---------- 4B. CATEGORICAL COLUMNS ---------- */

-- 4.10 Gender
SELECT gender, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY gender ORDER BY orders DESC;

-- 4.11 Customer segment
SELECT customer_segment, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY customer_segment ORDER BY orders DESC;

-- 4.12 Age group
SELECT age_group, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY age_group ORDER BY age_group;

-- 4.13 State
SELECT state, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY state ORDER BY orders DESC;

-- 4.14 City
SELECT city, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY city ORDER BY orders DESC;

-- 4.15 Product category
SELECT product_category, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY product_category ORDER BY orders DESC;

-- 4.16 Product subcategory
SELECT product_category, product_subcategory, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales
GROUP BY product_category, product_subcategory
ORDER BY orders DESC;

-- 4.17 Payment method
SELECT payment_method, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY payment_method ORDER BY orders DESC;

-- 4.18 Shipping type
SELECT shipping_type, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY shipping_type ORDER BY orders DESC;

-- 4.19 Return status
SELECT return_status, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY return_status ORDER BY orders DESC;

-- 4.20 Orders by year
SELECT order_year, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales GROUP BY order_year ORDER BY order_year;

-- 4.21 Orders by month (calendar order)
SELECT order_month, order_month_name, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales
GROUP BY order_month, order_month_name
ORDER BY order_month;

-- 4.22 Orders by day of week
SELECT DAYOFWEEK(order_date) AS day_no, DAYNAME(order_date) AS day_name,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_total
FROM retail_sales
GROUP BY DAYOFWEEK(order_date), DAYNAME(order_date)
ORDER BY day_no;


/* =====================================================================
   SECTION 5 : BIVARIATE ANALYSIS
   ===================================================================== */

/* ---------- 5A. CATEGORICAL vs NUMERICAL ---------- */

-- 5.1 Product category vs revenue and average order value
SELECT product_category,
       COUNT(*)                     AS orders,
       ROUND(SUM(final_price), 2)   AS total_revenue,
       ROUND(AVG(final_price), 2)   AS avg_order_value,
       ROUND(AVG(product_price), 2) AS avg_unit_price,
       ROUND(AVG(discount_percentage), 2) AS avg_discount_pct
FROM retail_sales
GROUP BY product_category
ORDER BY total_revenue DESC;

-- 5.2 Customer segment vs revenue
SELECT customer_segment,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value,
       ROUND(AVG(quantity), 2)    AS avg_quantity
FROM retail_sales
GROUP BY customer_segment
ORDER BY total_revenue DESC;

-- 5.3 Gender vs spending
SELECT gender,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY gender;

-- 5.4 Age group vs spending
SELECT age_group,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY age_group
ORDER BY age_group;

-- 5.5 State vs revenue
SELECT state,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY state
ORDER BY total_revenue DESC;

-- 5.6 City vs revenue
SELECT city, state,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY city, state
ORDER BY total_revenue DESC;

-- 5.7 Payment method vs spending
SELECT payment_method,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY payment_method
ORDER BY total_revenue DESC;

-- 5.8 Shipping type vs delivery time
SELECT shipping_type,
       COUNT(*)                     AS orders,
       ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
       MIN(delivery_days)           AS min_delivery_days,
       MAX(delivery_days)           AS max_delivery_days
FROM retail_sales
GROUP BY shipping_type;

-- 5.9 Discount band vs revenue (clean labels)
SELECT CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value,
       ROUND(AVG(quantity), 2)    AS avg_quantity
FROM retail_sales
GROUP BY discount_range
ORDER BY MIN(discount_percentage);

/* ---------- 5B. RETURN ANALYSIS (CATEGORICAL vs TARGET) ---------- */

-- 5.10 Overall return rate
SELECT COUNT(*)                                   AS total_orders,
       SUM(is_returned)                           AS returned_orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales;

-- 5.11 Return rate by product category
SELECT product_category,
       COUNT(*)                                    AS orders,
       SUM(is_returned)                            AS returned_orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY product_category
ORDER BY return_rate_pct DESC;

-- 5.12 Return rate by product subcategory
SELECT product_category, product_subcategory,
       COUNT(*)                                    AS orders,
       SUM(is_returned)                            AS returned_orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY product_category, product_subcategory
ORDER BY return_rate_pct DESC;

-- 5.13 Return rate by customer segment
SELECT customer_segment,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY customer_segment
ORDER BY return_rate_pct DESC;

-- 5.14 Return rate by gender
SELECT gender,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY gender;

-- 5.15 Return rate by age group
SELECT age_group,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY age_group
ORDER BY age_group;

-- 5.16 Return rate by payment method
SELECT payment_method,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY payment_method
ORDER BY return_rate_pct DESC;

-- 5.17 Return rate by shipping type
SELECT shipping_type,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY shipping_type;

-- 5.18 Return rate by delivery days
SELECT delivery_days,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY delivery_days
ORDER BY delivery_days;

-- 5.19 Return rate by discount range
SELECT CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY discount_range
ORDER BY MIN(discount_percentage);

-- 5.20 Return rate by state
SELECT state,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY state
ORDER BY return_rate_pct DESC;

-- 5.21 Return rate by city
SELECT city,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY city
ORDER BY return_rate_pct DESC;

-- 5.22 Average numerical values: returned vs not returned
SELECT return_status,
       COUNT(*)                     AS orders,
       ROUND(AVG(age), 2)           AS avg_age,
       ROUND(AVG(product_price), 2) AS avg_price,
       ROUND(AVG(quantity), 2)      AS avg_quantity,
       ROUND(AVG(discount_percentage), 2) AS avg_discount_pct,
       ROUND(AVG(final_price), 2)   AS avg_final_price,
       ROUND(AVG(delivery_days), 2) AS avg_delivery_days
FROM retail_sales
GROUP BY return_status;

/* ---------- 5C. CATEGORICAL vs CATEGORICAL ---------- */

-- 5.23 Category x customer segment (order counts)
SELECT product_category,
       SUM(customer_segment = 'New')     AS new_customers,
       SUM(customer_segment = 'Regular') AS regular_customers,
       SUM(customer_segment = 'Premium') AS premium_customers
FROM retail_sales
GROUP BY product_category
ORDER BY product_category;

-- 5.24 Category x payment method (order counts)
SELECT product_category,
       SUM(payment_method = 'Credit Card')      AS credit_card,
       SUM(payment_method = 'Debit Card')       AS debit_card,
       SUM(payment_method = 'UPI')              AS upi,
       SUM(payment_method = 'Cash on Delivery') AS cash_on_delivery
FROM retail_sales
GROUP BY product_category
ORDER BY product_category;

-- 5.25 Age group x product category (order counts)
SELECT age_group,
       SUM(product_category = 'Electronics')    AS electronics,
       SUM(product_category = 'Fashion')        AS fashion,
       SUM(product_category = 'Beauty')         AS beauty,
       SUM(product_category = 'Health')         AS health,
       SUM(product_category = 'Grocery')        AS grocery,
       SUM(product_category = 'Home & Kitchen') AS home_kitchen
FROM retail_sales
GROUP BY age_group
ORDER BY age_group;

-- 5.26 Gender x product category (order counts)
SELECT product_category,
       SUM(gender = 'Male')   AS male_orders,
       SUM(gender = 'Female') AS female_orders
FROM retail_sales
GROUP BY product_category
ORDER BY product_category;

/* ---------- 5D. TIME ANALYSIS ---------- */

-- 5.27 Yearly revenue
SELECT order_year,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY order_year
ORDER BY order_year;

-- 5.28 Monthly revenue across all years (seasonality)
SELECT order_month, order_month_name,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue
FROM retail_sales
GROUP BY order_month, order_month_name
ORDER BY order_month;

-- 5.29 Year-month revenue trend
SELECT DATE_FORMAT(order_date, '%Y-%m') AS year_month_key,
       COUNT(*)                         AS orders,
       ROUND(SUM(final_price), 2)       AS total_revenue
FROM retail_sales
GROUP BY DATE_FORMAT(order_date, '%Y-%m')
ORDER BY year_month_key;

-- 5.30 Quarterly revenue
SELECT order_year, QUARTER(order_date) AS quarter_no,
       COUNT(*)                         AS orders,
       ROUND(SUM(final_price), 2)       AS total_revenue
FROM retail_sales
GROUP BY order_year, QUARTER(order_date)
ORDER BY order_year, quarter_no;

-- 5.31 Weekday vs weekend revenue
SELECT CASE WHEN DAYOFWEEK(order_date) IN (1, 7) THEN 'Weekend' ELSE 'Weekday' END AS day_type,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY day_type;


/* =====================================================================
   SECTION 6 : MULTIVARIATE ANALYSIS
   ===================================================================== */

-- 6.1 Category x year revenue
SELECT product_category,
       ROUND(SUM(CASE WHEN order_year = 2023 THEN final_price END), 2) AS revenue_2023,
       ROUND(SUM(CASE WHEN order_year = 2024 THEN final_price END), 2) AS revenue_2024,
       ROUND(SUM(CASE WHEN order_year = 2025 THEN final_price END), 2) AS revenue_2025,
       ROUND(SUM(final_price), 2)                                      AS total_revenue
FROM retail_sales
GROUP BY product_category
ORDER BY total_revenue DESC;

-- 6.2 State x category revenue
SELECT state,
       ROUND(SUM(CASE WHEN product_category = 'Electronics'    THEN final_price END), 2) AS electronics,
       ROUND(SUM(CASE WHEN product_category = 'Fashion'        THEN final_price END), 2) AS fashion,
       ROUND(SUM(CASE WHEN product_category = 'Beauty'         THEN final_price END), 2) AS beauty,
       ROUND(SUM(CASE WHEN product_category = 'Health'         THEN final_price END), 2) AS health,
       ROUND(SUM(CASE WHEN product_category = 'Grocery'        THEN final_price END), 2) AS grocery,
       ROUND(SUM(CASE WHEN product_category = 'Home & Kitchen' THEN final_price END), 2) AS home_kitchen
FROM retail_sales
GROUP BY state
ORDER BY state;

-- 6.3 Segment x category: average order value
SELECT customer_segment, product_category,
       COUNT(*)                   AS orders,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY customer_segment, product_category
ORDER BY customer_segment, avg_order_value DESC;

-- 6.4 Category x shipping type: return rate and delivery time
SELECT product_category, shipping_type,
       COUNT(*)                                    AS orders,
       ROUND(AVG(delivery_days), 2)                AS avg_delivery_days,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY product_category, shipping_type
ORDER BY product_category, shipping_type;

-- 6.5 Age group x gender: orders and average spend
SELECT age_group, gender,
       COUNT(*)                   AS orders,
       ROUND(AVG(final_price), 2) AS avg_order_value
FROM retail_sales
GROUP BY age_group, gender
ORDER BY age_group, gender;

-- 6.6 Segment x payment method: order counts
SELECT customer_segment,
       SUM(payment_method = 'Credit Card')      AS credit_card,
       SUM(payment_method = 'Debit Card')       AS debit_card,
       SUM(payment_method = 'UPI')              AS upi,
       SUM(payment_method = 'Cash on Delivery') AS cash_on_delivery
FROM retail_sales
GROUP BY customer_segment
ORDER BY customer_segment;

-- 6.7 Category x discount range: orders, average quantity, return rate
SELECT product_category,
       CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       COUNT(*)                                    AS orders,
       ROUND(AVG(quantity), 2)                     AS avg_quantity,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY product_category, discount_range
ORDER BY product_category, MIN(discount_percentage);

-- 6.8 Year x segment x category revenue
SELECT order_year, customer_segment, product_category,
       ROUND(SUM(final_price), 2) AS total_revenue
FROM retail_sales
GROUP BY order_year, customer_segment, product_category
ORDER BY order_year, customer_segment, total_revenue DESC;

-- 6.9 State x year revenue
SELECT state,
       ROUND(SUM(CASE WHEN order_year = 2023 THEN final_price END), 2) AS revenue_2023,
       ROUND(SUM(CASE WHEN order_year = 2024 THEN final_price END), 2) AS revenue_2024,
       ROUND(SUM(CASE WHEN order_year = 2025 THEN final_price END), 2) AS revenue_2025
FROM retail_sales
GROUP BY state
ORDER BY state;

-- 6.10 Age group x segment x return rate
SELECT age_group, customer_segment,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY age_group, customer_segment
ORDER BY age_group, customer_segment;


/* =====================================================================
   SECTION 7 : OUTLIER DETECTION (IQR METHOD)
   Rule : value < Q1 - 1.5 x IQR   or   value > Q3 + 1.5 x IQR
   ===================================================================== */

-- 7.1 IQR fences and outlier count for every numerical column
WITH unpivoted AS (
    SELECT 'age' AS col, age AS val FROM retail_sales
    UNION ALL SELECT 'product_price',       product_price       FROM retail_sales
    UNION ALL SELECT 'quantity',            quantity            FROM retail_sales
    UNION ALL SELECT 'discount_percentage', discount_percentage FROM retail_sales
    UNION ALL SELECT 'final_price',         final_price         FROM retail_sales
    UNION ALL SELECT 'delivery_days',       delivery_days       FROM retail_sales
),
ranked AS (
    SELECT col, val,
           ROW_NUMBER() OVER (PARTITION BY col ORDER BY val) AS rn,
           COUNT(*)     OVER (PARTITION BY col)              AS n
    FROM unpivoted
),
quartiles AS (
    SELECT col,
           MAX(CASE WHEN rn = CEIL(0.25 * n) THEN val END) AS q1,
           MAX(CASE WHEN rn = CEIL(0.75 * n) THEN val END) AS q3
    FROM ranked
    GROUP BY col
),
fences AS (
    SELECT col, q1, q3, (q3 - q1) AS iqr,
           q1 - 1.5 * (q3 - q1) AS lower_fence,
           q3 + 1.5 * (q3 - q1) AS upper_fence
    FROM quartiles
)
SELECT f.col AS column_name,
       f.q1, f.q3, f.iqr, f.lower_fence, f.upper_fence,
       SUM(u.val < f.lower_fence)                          AS lower_outliers,
       SUM(u.val > f.upper_fence)                          AS upper_outliers,
       SUM(u.val < f.lower_fence OR u.val > f.upper_fence) AS total_outliers,
       ROUND(100 * SUM(u.val < f.lower_fence OR u.val > f.upper_fence) / COUNT(*), 3) AS outlier_pct
FROM unpivoted u
JOIN fences f ON f.col = u.col
GROUP BY f.col, f.q1, f.q3, f.iqr, f.lower_fence, f.upper_fence
ORDER BY f.col;

-- 7.2 Top 20 highest orders by final price
SELECT order_id, customer_id, product_category, product_subcategory,
       product_price, quantity, discount_percentage, final_price
FROM retail_sales
ORDER BY final_price DESC
LIMIT 20;

-- 7.3 Bottom 20 lowest orders by final price
SELECT order_id, customer_id, product_category, product_subcategory,
       product_price, quantity, discount_percentage, final_price
FROM retail_sales
ORDER BY final_price ASC
LIMIT 20;

-- 7.4 Z-score outliers on final_price (|z| > 3)
WITH stats AS (
    SELECT AVG(final_price) AS mean_val, STDDEV_POP(final_price) AS std_val
    FROM retail_sales
)
SELECT COUNT(*) AS zscore_outliers_final_price
FROM retail_sales, stats
WHERE ABS(final_price - mean_val) / std_val > 3;

-- 7.5 Orders with the highest discount and highest quantity (bulk-discount orders)
SELECT order_id, product_category, product_price, quantity,
       discount_percentage, final_price
FROM retail_sales
WHERE discount_percentage = 30 AND quantity = 4
ORDER BY final_price DESC
LIMIT 20;


/* =====================================================================
   SECTION 8 : CORRELATION ANALYSIS (PEARSON)
   Formula : r = (E[xy] - E[x]E[y]) / (std_x x std_y)
   ===================================================================== */

SELECT 'age vs final_price' AS variable_pair,
       ROUND((AVG(age * final_price) - AVG(age) * AVG(final_price))
             / (STDDEV_POP(age) * STDDEV_POP(final_price)), 4) AS correlation
FROM retail_sales
UNION ALL
SELECT 'product_price vs quantity',
       ROUND((AVG(product_price * quantity) - AVG(product_price) * AVG(quantity))
             / (STDDEV_POP(product_price) * STDDEV_POP(quantity)), 4)
FROM retail_sales
UNION ALL
SELECT 'product_price vs final_price',
       ROUND((AVG(product_price * final_price) - AVG(product_price) * AVG(final_price))
             / (STDDEV_POP(product_price) * STDDEV_POP(final_price)), 4)
FROM retail_sales
UNION ALL
SELECT 'quantity vs final_price',
       ROUND((AVG(quantity * final_price) - AVG(quantity) * AVG(final_price))
             / (STDDEV_POP(quantity) * STDDEV_POP(final_price)), 4)
FROM retail_sales
UNION ALL
SELECT 'discount_percentage vs final_price',
       ROUND((AVG(discount_percentage * final_price) - AVG(discount_percentage) * AVG(final_price))
             / (STDDEV_POP(discount_percentage) * STDDEV_POP(final_price)), 4)
FROM retail_sales
UNION ALL
SELECT 'discount_percentage vs quantity',
       ROUND((AVG(discount_percentage * quantity) - AVG(discount_percentage) * AVG(quantity))
             / (STDDEV_POP(discount_percentage) * STDDEV_POP(quantity)), 4)
FROM retail_sales
UNION ALL
SELECT 'discount_percentage vs product_price',
       ROUND((AVG(discount_percentage * product_price) - AVG(discount_percentage) * AVG(product_price))
             / (STDDEV_POP(discount_percentage) * STDDEV_POP(product_price)), 4)
FROM retail_sales
UNION ALL
SELECT 'delivery_days vs final_price',
       ROUND((AVG(delivery_days * final_price) - AVG(delivery_days) * AVG(final_price))
             / (STDDEV_POP(delivery_days) * STDDEV_POP(final_price)), 4)
FROM retail_sales
UNION ALL
SELECT 'delivery_days vs is_returned',
       ROUND((AVG(delivery_days * is_returned) - AVG(delivery_days) * AVG(is_returned))
             / (STDDEV_POP(delivery_days) * STDDEV_POP(is_returned)), 4)
FROM retail_sales
UNION ALL
SELECT 'discount_percentage vs is_returned',
       ROUND((AVG(discount_percentage * is_returned) - AVG(discount_percentage) * AVG(is_returned))
             / (STDDEV_POP(discount_percentage) * STDDEV_POP(is_returned)), 4)
FROM retail_sales
UNION ALL
SELECT 'final_price vs is_returned',
       ROUND((AVG(final_price * is_returned) - AVG(final_price) * AVG(is_returned))
             / (STDDEV_POP(final_price) * STDDEV_POP(is_returned)), 4)
FROM retail_sales
UNION ALL
SELECT 'age vs is_returned',
       ROUND((AVG(age * is_returned) - AVG(age) * AVG(is_returned))
             / (STDDEV_POP(age) * STDDEV_POP(is_returned)), 4)
FROM retail_sales
UNION ALL
SELECT 'age vs quantity',
       ROUND((AVG(age * quantity) - AVG(age) * AVG(quantity))
             / (STDDEV_POP(age) * STDDEV_POP(quantity)), 4)
FROM retail_sales;


/* =====================================================================
   SECTION 9 : SKEWNESS AND KURTOSIS
   The formulas below are the sample-adjusted versions, which give the
   same values as pandas df[col].skew() and df[col].kurt().
   Interpretation:
     Skewness  : about 0 = symmetric, > 0 right-skewed, < 0 left-skewed
     Kurtosis  : excess kurtosis; 0 = normal, > 0 heavy tails,
                 < 0 light tails (flat distribution)
   ===================================================================== */

WITH unpivoted AS (
    SELECT 'age' AS col, age AS val FROM retail_sales
    UNION ALL SELECT 'product_price',       product_price       FROM retail_sales
    UNION ALL SELECT 'quantity',            quantity            FROM retail_sales
    UNION ALL SELECT 'discount_percentage', discount_percentage FROM retail_sales
    UNION ALL SELECT 'final_price',         final_price         FROM retail_sales
    UNION ALL SELECT 'delivery_days',       delivery_days       FROM retail_sales
),
base AS (
    SELECT col, COUNT(*) AS n, AVG(val) AS mean_val, STDDEV_POP(val) AS sd_pop
    FROM unpivoted
    GROUP BY col
),
moments AS (
    SELECT u.col, b.n,
           AVG(POW((u.val - b.mean_val) / b.sd_pop, 3)) AS g1,
           AVG(POW((u.val - b.mean_val) / b.sd_pop, 4)) - 3 AS g2
    FROM unpivoted u
    JOIN base b ON b.col = u.col
    GROUP BY u.col, b.n
)
SELECT col AS column_name,
       ROUND(SQRT(n * (n - 1)) / (n - 2) * g1, 4)                          AS skewness,
       ROUND((n - 1) / ((n - 2) * (n - 3)) * ((n + 1) * g2 + 6), 4)        AS kurtosis,
       CASE
           WHEN ABS(SQRT(n * (n - 1)) / (n - 2) * g1) < 0.5 THEN 'Approximately symmetric'
           WHEN SQRT(n * (n - 1)) / (n - 2) * g1 >= 0.5     THEN 'Right-skewed (positive)'
           ELSE 'Left-skewed (negative)'
       END AS skew_interpretation
FROM moments
ORDER BY col;


/* =====================================================================
   SECTION 10 : BUSINESS INSIGHTS (ADVANCED SQL)
   ===================================================================== */

-- 10.1 Key business KPIs
SELECT COUNT(DISTINCT order_id)                       AS total_orders,
       COUNT(DISTINCT customer_id)                    AS total_customers,
       ROUND(SUM(final_price), 2)                     AS total_revenue,
       ROUND(AVG(final_price), 2)                     AS avg_order_value,
       SUM(quantity)                                  AS total_units_sold,
       ROUND(AVG(discount_percentage), 2)             AS avg_discount_pct,
       ROUND(AVG(delivery_days), 2)                   AS avg_delivery_days,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2)    AS return_rate_pct,
       ROUND(SUM(CASE WHEN is_returned = 1 THEN final_price ELSE 0 END), 2) AS revenue_lost_to_returns
FROM retail_sales;

-- 10.2 Revenue lost due to returns, by category
SELECT product_category,
       ROUND(SUM(final_price), 2)                                            AS gross_revenue,
       ROUND(SUM(CASE WHEN is_returned = 1 THEN final_price ELSE 0 END), 2)  AS returned_revenue,
       ROUND(SUM(CASE WHEN is_returned = 0 THEN final_price ELSE 0 END), 2)  AS net_revenue,
       ROUND(100 * SUM(CASE WHEN is_returned = 1 THEN final_price ELSE 0 END)
             / SUM(final_price), 2)                                          AS revenue_loss_pct
FROM retail_sales
GROUP BY product_category
ORDER BY returned_revenue DESC;

-- 10.3 Top 10 subcategories by revenue
SELECT product_category, product_subcategory,
       ROUND(SUM(final_price), 2) AS total_revenue,
       SUM(quantity)              AS units_sold
FROM retail_sales
GROUP BY product_category, product_subcategory
ORDER BY total_revenue DESC
LIMIT 10;

-- 10.4 Top 3 subcategories inside every category (window function)
WITH sub_rev AS (
    SELECT product_category, product_subcategory,
           SUM(final_price) AS total_revenue
    FROM retail_sales
    GROUP BY product_category, product_subcategory
),
ranked AS (
    SELECT product_category, product_subcategory,
           ROUND(total_revenue, 2) AS total_revenue,
           RANK() OVER (PARTITION BY product_category ORDER BY total_revenue DESC) AS rank_in_category
    FROM sub_rev
)
SELECT * FROM ranked
WHERE rank_in_category <= 3
ORDER BY product_category, rank_in_category;

-- 10.5 State revenue ranking with share of total revenue
SELECT state,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(100 * SUM(final_price) / SUM(SUM(final_price)) OVER (), 2) AS revenue_share_pct,
       RANK() OVER (ORDER BY SUM(final_price) DESC) AS revenue_rank
FROM retail_sales
GROUP BY state
ORDER BY revenue_rank;

-- 10.6 Year-over-year revenue growth
WITH yearly AS (
    SELECT order_year, SUM(final_price) AS revenue
    FROM retail_sales
    GROUP BY order_year
)
SELECT order_year,
       ROUND(revenue, 2) AS revenue,
       ROUND(LAG(revenue) OVER (ORDER BY order_year), 2) AS previous_year_revenue,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY order_year))
             / LAG(revenue) OVER (ORDER BY order_year), 2) AS yoy_growth_pct
FROM yearly
ORDER BY order_year;

-- 10.7 Month-over-month revenue growth
WITH monthly AS (
    SELECT DATE_FORMAT(order_date, '%Y-%m') AS year_month_key,
           SUM(final_price) AS revenue
    FROM retail_sales
    GROUP BY DATE_FORMAT(order_date, '%Y-%m')
)
SELECT year_month_key,
       ROUND(revenue, 2) AS revenue,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY year_month_key))
             / LAG(revenue) OVER (ORDER BY year_month_key), 2) AS mom_growth_pct
FROM monthly
ORDER BY year_month_key;

-- 10.8 Running (cumulative) revenue by month
WITH monthly AS (
    SELECT DATE_FORMAT(order_date, '%Y-%m') AS year_month_key,
           SUM(final_price) AS revenue
    FROM retail_sales
    GROUP BY DATE_FORMAT(order_date, '%Y-%m')
)
SELECT year_month_key,
       ROUND(revenue, 2) AS monthly_revenue,
       ROUND(SUM(revenue) OVER (ORDER BY year_month_key), 2) AS cumulative_revenue
FROM monthly
ORDER BY year_month_key;

-- 10.9 3-month moving average of revenue
WITH monthly AS (
    SELECT DATE_FORMAT(order_date, '%Y-%m') AS year_month_key,
           SUM(final_price) AS revenue
    FROM retail_sales
    GROUP BY DATE_FORMAT(order_date, '%Y-%m')
)
SELECT year_month_key,
       ROUND(revenue, 2) AS monthly_revenue,
       ROUND(AVG(revenue) OVER (ORDER BY year_month_key
                                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS moving_avg_3m
FROM monthly
ORDER BY year_month_key;

-- 10.10 Best and worst month of each year
WITH monthly AS (
    SELECT order_year, order_month_name, order_month,
           SUM(final_price) AS revenue
    FROM retail_sales
    GROUP BY order_year, order_month_name, order_month
),
ranked AS (
    SELECT order_year, order_month_name, ROUND(revenue, 2) AS revenue,
           RANK() OVER (PARTITION BY order_year ORDER BY revenue DESC) AS best_rank,
           RANK() OVER (PARTITION BY order_year ORDER BY revenue ASC)  AS worst_rank
    FROM monthly
)
SELECT order_year,
       CASE WHEN best_rank = 1 THEN 'Best month' ELSE 'Worst month' END AS month_type,
       order_month_name, revenue
FROM ranked
WHERE best_rank = 1 OR worst_rank = 1
ORDER BY order_year, month_type;

-- 10.11 Customer value segmentation by spending tiers (quartiles)
WITH ranked AS (
    SELECT customer_id, final_price,
           NTILE(4) OVER (ORDER BY final_price DESC) AS spend_quartile
    FROM retail_sales
)
SELECT spend_quartile,
       CASE spend_quartile
            WHEN 1 THEN 'Top 25% (High value)'
            WHEN 2 THEN 'Upper-middle'
            WHEN 3 THEN 'Lower-middle'
            ELSE 'Bottom 25% (Low value)'
       END AS tier,
       COUNT(*)                   AS orders,
       ROUND(MIN(final_price), 2) AS min_order_value,
       ROUND(MAX(final_price), 2) AS max_order_value,
       ROUND(SUM(final_price), 2) AS total_revenue,
       ROUND(100 * SUM(final_price) / SUM(SUM(final_price)) OVER (), 2) AS revenue_share_pct
FROM ranked
GROUP BY spend_quartile
ORDER BY spend_quartile;

-- 10.12 Pareto analysis: share of revenue from the top 20% of orders
WITH ranked AS (
    SELECT final_price,
           PERCENT_RANK() OVER (ORDER BY final_price DESC) AS pct_rank
    FROM retail_sales
)
SELECT ROUND(100 * SUM(CASE WHEN pct_rank <= 0.20 THEN final_price ELSE 0 END)
             / SUM(final_price), 2) AS revenue_share_from_top_20pct_orders
FROM ranked;

-- 10.13 Top 10 customers by total spend
SELECT customer_id,
       COUNT(*)                   AS orders,
       ROUND(SUM(final_price), 2) AS total_spent
FROM retail_sales
GROUP BY customer_id
ORDER BY total_spent DESC
LIMIT 10;

-- 10.14 Does a higher discount increase quantity sold?
SELECT CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       ROUND(AVG(quantity), 3)    AS avg_quantity,
       ROUND(AVG(final_price), 2) AS avg_order_value,
       ROUND(SUM(final_price), 2) AS total_revenue
FROM retail_sales
GROUP BY discount_range
ORDER BY MIN(discount_percentage);

-- 10.15 Discount given (in rupees) by category
SELECT product_category,
       ROUND(SUM(product_price * quantity), 2)               AS revenue_before_discount,
       ROUND(SUM(final_price), 2)                            AS revenue_after_discount,
       ROUND(SUM(product_price * quantity - final_price), 2) AS total_discount_given,
       ROUND(100 * SUM(product_price * quantity - final_price)
             / SUM(product_price * quantity), 2)             AS effective_discount_pct
FROM retail_sales
GROUP BY product_category
ORDER BY total_discount_given DESC;

-- 10.16 Express vs Standard shipping performance
SELECT shipping_type,
       COUNT(*)                                    AS orders,
       ROUND(AVG(delivery_days), 2)                AS avg_delivery_days,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct,
       ROUND(AVG(final_price), 2)                  AS avg_order_value
FROM retail_sales
GROUP BY shipping_type;

-- 10.17 Slow deliveries (8 days or more) and their return rate
SELECT CASE WHEN delivery_days >= 8 THEN 'Slow (8+ days)'
            WHEN delivery_days >= 4 THEN 'Normal (4-7 days)'
            ELSE 'Fast (1-3 days)' END AS delivery_speed,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY delivery_speed
ORDER BY MIN(delivery_days);

-- 10.18 Highest-return city inside each state (window function)
WITH city_returns AS (
    SELECT state, city,
           COUNT(*) AS orders,
           ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
    FROM retail_sales
    GROUP BY state, city
)
SELECT state, city, orders, return_rate_pct,
       RANK() OVER (PARTITION BY state ORDER BY return_rate_pct DESC) AS rank_in_state
FROM city_returns
ORDER BY state, rank_in_state;

-- 10.19 Customer segment contribution to revenue and returns
SELECT customer_segment,
       ROUND(100 * SUM(final_price) / SUM(SUM(final_price)) OVER (), 2) AS revenue_share_pct,
       ROUND(100 * SUM(is_returned) / SUM(SUM(is_returned)) OVER (), 2) AS share_of_all_returns_pct,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2)                      AS return_rate_pct
FROM retail_sales
GROUP BY customer_segment;

-- 10.20 Repeat customers check (customers with more than one order)
SELECT orders_per_customer, COUNT(*) AS customers
FROM (
    SELECT customer_id, COUNT(*) AS orders_per_customer
    FROM retail_sales
    GROUP BY customer_id
) t
GROUP BY orders_per_customer
ORDER BY orders_per_customer;


/* =====================================================================
   SECTION 11 : VIEWS FOR POWER BI AND TABLEAU
   Connect Power BI / Tableau to the schema 'retail_eda' and import these
   views. They are already aggregated, clean and dashboard-ready.
   ===================================================================== */

-- 11.1 Master view with clean labels and derived columns (base for dashboards)
CREATE OR REPLACE VIEW vw_sales_master AS
SELECT order_id,
       customer_id,
       order_date,
       order_year,
       order_month,
       order_month_name,
       QUARTER(order_date)    AS order_quarter,
       DAYNAME(order_date)    AS order_day_name,
       gender,
       age,
       age_group,
       customer_segment,
       city,
       state,
       product_category,
       product_subcategory,
       product_price,
       quantity,
       discount_percentage,
       CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       final_price,
       (product_price * quantity) - final_price AS discount_amount,
       payment_method,
       shipping_type,
       delivery_days,
       return_status,
       is_returned,
       CASE WHEN is_returned = 1 THEN final_price ELSE 0 END AS returned_revenue,
       CASE WHEN is_returned = 0 THEN final_price ELSE 0 END AS net_revenue
FROM retail_sales;

-- 11.2 KPI summary view
CREATE OR REPLACE VIEW vw_kpi_summary AS
SELECT COUNT(DISTINCT order_id)                    AS total_orders,
       COUNT(DISTINCT customer_id)                 AS total_customers,
       ROUND(SUM(final_price), 2)                  AS total_revenue,
       ROUND(AVG(final_price), 2)                  AS avg_order_value,
       SUM(quantity)                               AS total_units_sold,
       ROUND(AVG(discount_percentage), 2)          AS avg_discount_pct,
       ROUND(AVG(delivery_days), 2)                AS avg_delivery_days,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct,
       ROUND(SUM(CASE WHEN is_returned = 1 THEN final_price ELSE 0 END), 2) AS returned_revenue
FROM retail_sales;

-- 11.3 Monthly trend view
CREATE OR REPLACE VIEW vw_monthly_trend AS
SELECT order_year,
       order_month,
       order_month_name,
       DATE_FORMAT(order_date, '%Y-%m')            AS year_month_key,
       COUNT(*)                                    AS orders,
       ROUND(SUM(final_price), 2)                  AS total_revenue,
       ROUND(AVG(final_price), 2)                  AS avg_order_value,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY order_year, order_month, order_month_name, DATE_FORMAT(order_date, '%Y-%m');

-- 11.4 Category performance view
CREATE OR REPLACE VIEW vw_category_performance AS
SELECT product_category,
       product_subcategory,
       COUNT(*)                                    AS orders,
       SUM(quantity)                               AS units_sold,
       ROUND(SUM(final_price), 2)                  AS total_revenue,
       ROUND(AVG(final_price), 2)                  AS avg_order_value,
       ROUND(AVG(discount_percentage), 2)          AS avg_discount_pct,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY product_category, product_subcategory;

-- 11.5 Geography performance view
CREATE OR REPLACE VIEW vw_geo_performance AS
SELECT state,
       city,
       COUNT(*)                                    AS orders,
       ROUND(SUM(final_price), 2)                  AS total_revenue,
       ROUND(AVG(final_price), 2)                  AS avg_order_value,
       ROUND(AVG(delivery_days), 2)                AS avg_delivery_days,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY state, city;

-- 11.6 Customer demographics view
CREATE OR REPLACE VIEW vw_customer_demographics AS
SELECT age_group,
       gender,
       customer_segment,
       COUNT(*)                                    AS orders,
       ROUND(SUM(final_price), 2)                  AS total_revenue,
       ROUND(AVG(final_price), 2)                  AS avg_order_value,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY age_group, gender, customer_segment;

-- 11.7 Returns analysis view
CREATE OR REPLACE VIEW vw_return_analysis AS
SELECT product_category,
       shipping_type,
       payment_method,
       CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       COUNT(*)                                    AS orders,
       SUM(is_returned)                            AS returned_orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct,
       ROUND(SUM(CASE WHEN is_returned = 1 THEN final_price ELSE 0 END), 2) AS returned_revenue
FROM retail_sales
GROUP BY product_category, shipping_type, payment_method, discount_range;

-- 11.8 Verify that all views were created
SHOW FULL TABLES IN retail_eda WHERE TABLE_TYPE = 'VIEW';

-- 11.9 Quick test of each view
SELECT * FROM vw_kpi_summary;
SELECT * FROM vw_monthly_trend ORDER BY year_month_key LIMIT 5;
SELECT * FROM vw_category_performance ORDER BY total_revenue DESC LIMIT 5;
SELECT * FROM vw_geo_performance ORDER BY total_revenue DESC LIMIT 5;
SELECT * FROM vw_customer_demographics LIMIT 5;
SELECT * FROM vw_return_analysis LIMIT 5;


/* =====================================================================
   SECTION 12 : PROJECT BRIEF CHECKS
   Analyses requested in the project brief (project_3_detail.pdf):
   Z-score outliers and the three multivariate examples.
   ===================================================================== */

-- 12.1 Z-score outliers (|z| > 3) for every numerical column
WITH unpivoted AS (
    SELECT 'age' AS col, age AS val FROM retail_sales
    UNION ALL SELECT 'product_price',       product_price       FROM retail_sales
    UNION ALL SELECT 'quantity',            quantity            FROM retail_sales
    UNION ALL SELECT 'discount_percentage', discount_percentage FROM retail_sales
    UNION ALL SELECT 'final_price',         final_price         FROM retail_sales
    UNION ALL SELECT 'delivery_days',       delivery_days       FROM retail_sales
),
stats AS (
    SELECT col, AVG(val) AS mean_val, STDDEV_POP(val) AS std_val
    FROM unpivoted
    GROUP BY col
)
SELECT u.col AS column_name,
       SUM(ABS(u.val - s.mean_val) / s.std_val > 3)                  AS z_outliers,
       ROUND(100 * SUM(ABS(u.val - s.mean_val) / s.std_val > 3) / COUNT(*), 3) AS share_pct
FROM unpivoted u
JOIN stats s ON s.col = u.col
GROUP BY u.col
ORDER BY u.col;

-- 12.2 What do the final_price outliers look like? (quantity and category)
SELECT quantity,
       COUNT(*) AS outlier_orders,
       MIN(product_price) AS min_unit_price
FROM retail_sales
WHERE final_price > 198057.67
GROUP BY quantity;

SELECT product_category,
       COUNT(*) AS outlier_orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_outliers
FROM retail_sales
WHERE final_price > 198057.67
GROUP BY product_category
ORDER BY outlier_orders DESC;

-- 12.3 Shipping type vs delivery days (distribution of delivery time)
SELECT shipping_type,
       CASE WHEN delivery_days <= 3 THEN '1-3 days'
            WHEN delivery_days <= 6 THEN '4-6 days'
            ELSE '7-10 days' END AS delivery_group,
       COUNT(*) AS orders,
       ROUND(AVG(delivery_days), 2) AS avg_delivery_days
FROM retail_sales
GROUP BY shipping_type, delivery_group
ORDER BY shipping_type, MIN(delivery_days);

-- 12.4 Multivariate example 1: category x discount range x final price
SELECT product_category,
       CASE
           WHEN discount_percentage <= 6  THEN '0-6%'
           WHEN discount_percentage <= 12 THEN '7-12%'
           WHEN discount_percentage <= 18 THEN '13-18%'
           WHEN discount_percentage <= 24 THEN '19-24%'
           ELSE '25-30%'
       END AS discount_range,
       ROUND(SUM(final_price) / 10000000, 1) AS revenue_crore,
       ROUND(AVG(final_price), 0)            AS avg_order_value
FROM retail_sales
GROUP BY product_category, discount_range
ORDER BY revenue_crore DESC
LIMIT 10;

-- 12.5 Multivariate example 2: customer segment x age band x spending
SELECT customer_segment,
       CASE WHEN age <= 29 THEN '18-29'
            WHEN age <= 45 THEN '30-45'
            ELSE '46-65' END AS age_band,
       COUNT(*)                   AS orders,
       ROUND(AVG(final_price), 0) AS avg_order_value
FROM retail_sales
GROUP BY customer_segment, age_band
ORDER BY avg_order_value DESC;

-- 12.6 Multivariate example 3: shipping type x delivery time x return rate
SELECT shipping_type,
       CASE WHEN delivery_days <= 3 THEN '1-3 days'
            WHEN delivery_days <= 6 THEN '4-6 days'
            ELSE '7-10 days' END AS delivery_group,
       COUNT(*)                                    AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY shipping_type, delivery_group
ORDER BY shipping_type, MIN(delivery_days);

-- 12.7 Checks of the brief's statements about segments and categories
SELECT customer_segment, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders,
       ROUND(AVG(final_price), 0) AS avg_order_value
FROM retail_sales
GROUP BY customer_segment
ORDER BY orders DESC;

SELECT product_category, COUNT(*) AS orders,
       ROUND(100 * SUM(is_returned) / COUNT(*), 2) AS return_rate_pct
FROM retail_sales
GROUP BY product_category
ORDER BY orders DESC;

/* =========================== END OF SCRIPT =========================== */
