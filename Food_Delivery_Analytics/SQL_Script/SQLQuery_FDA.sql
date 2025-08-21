use sql_powerBI_project 

-- We have 6 major tables here.
Select * from [customers]
Select * from [delivery_agents]
Select * from orders
Select * from order_items
Select * from payments
Select * from restaurants

-- Check row counts
SELECT COUNT(*) FROM customers;
SELECT COUNT(*) FROM restaurants;
SELECT COUNT(*) FROM orders;
SELECT COUNT(*) FROM order_items;
SELECT COUNT(*) FROM delivery_agents;
SELECT COUNT(*) FROM payments;

-- Sample preview
SELECT TOP 5 * FROM orders;

-- Check date ranges in orders
SELECT MIN(order_date) as First_Order , MAX(order_date) as Last_order FROM orders;


-- Orders → Customers
-- This query finds the number of orders placed by customers who don’t exist in the customers table.
SELECT COUNT(*) 
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- Orders → Restaurants
-- This query finds the number of orders placed by restaurants who don’t exist in the restaurants table.
SELECT COUNT(*) 
FROM orders o
LEFT JOIN restaurants r ON o.restaurant_id = r.restaurant_id
WHERE r.restaurant_id IS NULL;

-- Orders → Delivery Agents
SELECT COUNT(*) 
FROM orders o
LEFT JOIN delivery_agents a ON o.agent_id = a.agent_id
WHERE a.agent_id IS NULL;
go

-- Page 1: Executive Overview

-- 1. Total Sales (Sum of Sales)
CREATE VIEW vw_total_sales AS
SELECT SUM(order_amount) AS total_sales
FROM orders
WHERE status = 'Completed';

-- 2. Total Revenue, Orders, Avg Order Value, Cancellation Rate
CREATE VIEW vw_overview_kpis AS
SELECT 
    SUM(CASE WHEN status = 'Completed' THEN order_amount ELSE 0 END) AS total_revenue,
    COUNT(order_id) AS total_orders,
    AVG(order_amount) AS avg_order_value,
    CAST(SUM(CASE WHEN status = 'Cancelled' THEN 1 ELSE 0 END) * 100.0 / COUNT(order_id) AS DECIMAL(5,2)) AS cancellation_rate
FROM orders;
go
-- 3. Monthly Revenue Trend(We will use Line Chart here)

create VIEW vw_monthly_revenue AS
SELECT 
	format(order_date,'yyyy-MM') AS Month_Year,
    SUM(CASE WHEN status = 'Completed' THEN order_amount ELSE 0 END) AS total_revenue,
    COUNT(order_id) AS total_orders
FROM orders
GROUP BY format(order_date,'yyyy-MM');

-- 4. Orders by City

CREATE VIEW vw_orders_by_city AS
SELECT 
    c.city,
    COUNT(o.order_id) AS total_orders
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
GROUP BY c.city;

-- 5. Payment Mode Share

CREATE VIEW vw_payment_mode_share AS
SELECT 
    payment_mode,
    COUNT(order_id) AS total_orders,
    SUM(order_amount) AS total_revenue
FROM orders
WHERE status = 'Completed'
GROUP BY payment_mode;

-- Page 2: Customer Insights

-- 6. Top 10 Customers by Spend

CREATE VIEW vw_top_customers AS
SELECT TOP 10
    c.customer_id,
    c.customer_name,
    SUM(o.order_amount) AS total_spent,
    COUNT(o.order_id) AS total_orders
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.status = 'Completed'
GROUP BY c.customer_id, c.customer_name
ORDER BY total_spent DESC;

-- 7. Customer Segmentation (Loyal, Frequent, Occasional)

CREATE VIEW vw_customer_segments AS
WITH customer_orders AS (
    SELECT customer_id, COUNT(order_id) AS total_orders
    FROM orders
    WHERE status = 'Completed'
    GROUP BY customer_id
)
SELECT 
    customer_id,
    total_orders,
    NTILE(4) OVER (ORDER BY total_orders) AS quartile,
    CASE 
        WHEN NTILE(4) OVER (ORDER BY total_orders) = 4 THEN 'Loyal'
        WHEN NTILE(4) OVER (ORDER BY total_orders) IN (2,3) THEN 'Frequent'
        ELSE 'Occasional'
    END AS segment
FROM customer_orders;


-- 7. Customer Details (Orders, Spend)

--CREATE VIEW vw_customer_details AS
--SELECT 
--    c.customer_id,
--    c.customer_name,
--    COUNT(o.order_id) AS total_orders,
--    SUM(o.order_amount) AS total_spent
--FROM customers c
--LEFT JOIN orders o ON c.customer_id = o.customer_id AND o.status = 'Completed'
--GROUP BY c.customer_id, c.customer_name;

-- 8. Churned Customers
Alter VIEW vw_customer_churned AS
WITH last_order AS (
    SELECT customer_id, MAX(order_date) AS last_order_date
    FROM orders
    WHERE status = 'Completed'
    GROUP BY customer_id
)
SELECT 
    c.customer_id,
    c.customer_name,
    last_order_date,
    DATEDIFF(DAY, last_order_date, GETDATE()) AS days_since_last_order
FROM last_order l
JOIN customers c ON l.customer_id = c.customer_id
WHERE last_order_date < DATEADD(DAY, -90, GETDATE());



-- Added 9.Customer Acquisition vs Retention Revenue

;WITH first_order AS (
    SELECT customer_id, 
	MIN(order_date) AS first_order_date
    FROM orders
    GROUP BY customer_id
)
SELECT 
    CASE
	WHEN o.order_date = f.first_order_date THEN 'New Customer'
    ELSE 'Repeat Customer'
	END AS customer_type,
    SUM(o.order_amount) AS total_revenue,
    COUNT(DISTINCT o.customer_id) AS customer_count
FROM orders o
JOIN first_order f 
ON o.customer_id = f.customer_id
WHERE o.status = 'Completed'
GROUP BY CASE
	WHEN o.order_date = f.first_order_date THEN 'New Customer'
    ELSE 'Repeat Customer'
	END;

-- Page 3: Restaurant Insights

-- 1. Top 10 Restaurants by Revenue

CREATE VIEW vw_top_restaurants AS
SELECT TOP 10
    r.restaurant_name,
    SUM(o.order_amount) AS total_revenue,
    COUNT(o.order_id) AS total_orders
FROM orders o
JOIN restaurants r ON o.restaurant_id = r.restaurant_id
WHERE o.status = 'Completed'
GROUP BY r.restaurant_name
ORDER BY total_revenue DESC;

--New 2. City Benchmarking

Create view City_Benchmarking as
SELECT 
    c.city,
    COUNT(o.order_id) AS total_orders,
    SUM(CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS cancellation_rate,
    SUM(o.order_amount) AS total_revenue,
    AVG(o.order_amount) AS avg_order_value
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
GROUP BY c.city
-- ORDER BY total_revenue DESC;

-- 3. Cancellation Rate by Restaurant

Create view  Cancellation_Rate_by_Restaurant as 
SELECT top 5 r.restaurant_name,
       COUNT(CASE WHEN o.status = 'Cancelled' THEN 1 END)*100.0 / COUNT(*) AS cancellation_rate
FROM orders o
JOIN restaurants r ON o.restaurant_id = r.restaurant_id
GROUP BY r.restaurant_name
order by cancellation_rate desc

-- 4. Top vs Bottom Quartile Restaurants
Create view Top_bottom_Quartile as
WITH restaurant_revenue AS (
    SELECT 
        r.restaurant_id,
        r.restaurant_name,
        SUM(o.order_amount) AS total_revenue
    FROM orders o
    JOIN restaurants r ON o.restaurant_id = r.restaurant_id
    WHERE o.status = 'completed'
    GROUP BY r.restaurant_id, r.restaurant_name
),
ranked AS (
    SELECT *,
        NTILE(4) OVER (ORDER BY total_revenue DESC) AS quartile
    FROM restaurant_revenue
)
SELECT 
    quartile,
    COUNT(*) AS restaurant_count,
    SUM(total_revenue) AS total_revenue,
    AVG(total_revenue) AS avg_revenue
FROM ranked
WHERE quartile = 1 OR quartile = 4
GROUP BY quartile;


-- 5. Revenue by Cuisine

CREATE VIEW vw_cuisine_revenue AS
SELECT 
    r.cuisine_type,
    SUM(o.order_amount) AS total_revenue
FROM orders o
JOIN restaurants r ON o.restaurant_id = r.restaurant_id
WHERE o.status = 'Completed'
GROUP BY r.cuisine_type;

-- 6. % Revenue from Top 5 Restaurants

CREATE VIEW vw_top5_restaurant_contribution AS
WITH rest_revenue AS (
    SELECT r.restaurant_id,
	SUM(o.order_amount) AS revenue
    FROM orders o
    JOIN restaurants r ON o.restaurant_id = r.restaurant_id
    WHERE o.status = 'Completed'
    GROUP BY r.restaurant_id
)
SELECT 
    SUM(CASE WHEN rank_id <= 5 THEN revenue ELSE 0 END) * 100.0 / SUM(revenue) AS top5_revenue_pct
FROM (
    SELECT restaurant_id, revenue, RANK() OVER (ORDER BY revenue DESC) AS rank_id
    FROM rest_revenue
) t;

--  Page 4: Delivery & Agent Insights

-- 12. Orders by City (Map)

CREATE VIEW vw_city_orders AS
SELECT 
    c.city,
    COUNT(o.order_id) AS total_orders,
    SUM(o.order_amount) AS total_revenue
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.status = 'Completed'
GROUP BY c.city;

-- 13. Avg Delivery Time per Agent

CREATE VIEW vw_agent_delivery_time AS
SELECT 
    a.agent_id,
    a.agent_name,
    AVG(o.delivery_time_minutes) AS avg_delivery_time,
    COUNT(o.order_id) AS total_deliveries
FROM orders o
JOIN delivery_agents a ON o.agent_id = a.agent_id
WHERE o.status = 'Completed'
GROUP BY a.agent_id, a.agent_name;

-- 14. Best & Worst Performing Agents

Alter VIEW vw_agent_performance AS
SELECT 
    a.agent_id,
    a.agent_name,
    COUNT(o.order_id) AS total_orders,
    AVG(o.delivery_time_minutes) AS avg_delivery_time
FROM orders o
JOIN delivery_agents a ON o.agent_id = a.agent_id
WHERE o.status = 'Completed'
GROUP BY a.agent_id, a.agent_name

--  Page 5: Time-based Analysis (Growth Trends)
-- 1. Yearly Growth (YoY %)

Alter VIEW vw_yearly_trends AS
WITH yearly AS (
  SELECT 
      YEAR(order_date) AS order_year,
      SUM(order_amount) AS total_revenue,
      COUNT(order_id) AS total_orders
  FROM orders
  WHERE status = 'Completed'
  GROUP BY YEAR(order_date)
)
SELECT 
    order_year,
    total_revenue,
    total_orders,
    LAG(total_revenue) OVER (ORDER BY order_year) AS prev_year_revenue,
    ((total_revenue - LAG(total_revenue) OVER (ORDER BY order_year)) * 100.0 /
        NULLIF(LAG(total_revenue) OVER (ORDER BY order_year),0)) AS YoY_Revenue_Growth_Pct,
    ((total_orders - LAG(total_orders) OVER (ORDER BY order_year)) * 100.0 /
        NULLIF(LAG(total_orders) OVER (ORDER BY order_year),0)) AS YoY_Orders_Growth_Pct
FROM yearly;


-- 2. Monthly Growth % (MoM)

Alter view  Mom_percentage as 
WITH monthly AS (
  SELECT 
  format(order_date,'yyyy-MM') as Month_year,
  SUM(order_amount) AS total_revenue,
  COUNT(order_id) AS total_orders
  FROM orders
  WHERE status = 'Completed'
  GROUP BY format(order_date,'yyyy-MM') 
)
SELECT 
    Month_year,
    total_revenue,
    total_orders,
    LAG(total_revenue) OVER (ORDER BY Month_year) AS prev_month_revenue,
    ((total_revenue - LAG(total_revenue) OVER (ORDER BY Month_year)) * 100.0 /
        NULLIF(LAG(total_revenue) OVER (ORDER BY Month_year),0)) AS MoM_Revenue_Growth_Pct,
    ((total_orders - LAG(total_orders) OVER (ORDER BY Month_year)) * 100.0 /
        NULLIF(LAG(total_orders) OVER (ORDER BY Month_year),0)) AS MoM_Orders_Growth_Pct
FROM monthly;


-- 3. Will work on this further Seasonal Growth % (YoY by Quarter)
select * from sesional_trends

Create view sesional_trends as
WITH seasonal AS (
  SELECT 
      YEAR(order_date) AS order_year,
      DATEPART(QUARTER, order_date) AS order_quarter,
      SUM(order_Amount) AS total_revenue,
      COUNT(order_id) AS total_orders
  FROM orders
  WHERE status = 'Completed'
  GROUP BY YEAR(order_date), DATEPART(QUARTER, order_date)
)
SELECT 
    order_year,
    order_quarter,
    total_revenue,
    total_orders,
    LAG(total_revenue) OVER (PARTITION BY order_quarter ORDER BY order_year) AS prev_year_revenue,
    ((total_revenue - LAG(total_revenue) OVER (PARTITION BY order_quarter ORDER BY order_year)) * 100.0 /
        NULLIF(LAG(total_revenue) OVER (PARTITION BY order_quarter ORDER BY order_year),0)) AS Seasonal_Revenue_Growth_Pct
FROM seasonal;

-- 4. Will work on this further Monthly Growth (YoY by Hour)

create view vw_Monthly_trends as 
WITH monthly_hourly AS (
  SELECT 
      YEAR(order_date) AS order_year,
      MONTH(order_date) AS order_month,
      SUM(order_amount) AS total_revenue,
      COUNT(order_id) AS total_orders
  FROM orders
  WHERE status = 'Completed'
  GROUP BY YEAR(order_date), MONTH(order_date), DATEPART(HOUR, order_date)
)
SELECT 
    order_year,
    order_month,
    total_revenue,
    total_orders,
    LAG(total_orders) OVER (
        PARTITION BY  order_year 
        ORDER BY order_month
    ) AS prev_month_orders,
    ((total_orders - LAG(total_orders) OVER (
        PARTITION BY  order_year 
        ORDER BY order_month
    )) * 100.0 / NULLIF(LAG(total_orders) OVER (
        PARTITION BY  order_year 
        ORDER BY order_month
    ),0)) AS Hourly_Order_MoM_Growth_Pct
FROM monthly_hourly
WHERE order_year = 2024 



-- 5. Weekday vs Weekend 

Create view Weekday_vs_Weekend as
WITH day_type_data AS (
    SELECT 
        CASE 
            WHEN DATEPART(WEEKDAY, order_date) IN (1, 7) THEN 'Weekend'
            ELSE 'Weekday'
        END AS day_type,
        COUNT(order_id) AS total_orders,
        SUM(order_amount) AS total_revenue,
        COUNT(DISTINCT CAST(order_date AS DATE)) AS total_days
    FROM orders
    WHERE status = 'Completed'
    GROUP BY CASE 
                WHEN DATEPART(WEEKDAY, order_date) IN (1, 7) THEN 'Weekend'
                ELSE 'Weekday'
             END
)
SELECT 
    day_type,
    total_orders,
    total_revenue,
    total_orders * 1.0 / total_days AS avg_orders_per_day,
    total_revenue * 1.0 / total_days AS avg_revenue_per_day,
    total_revenue * 1.0 / total_orders AS avg_order_value
FROM day_type_data;



-- Monthly Orders & Revenue
;WITH monthly_data AS (
    SELECT 
        YEAR(order_date) AS yr,
        MONTH(order_date) AS mn,
        COUNT(order_id) AS total_orders,
        SUM(order_amount) AS total_revenue
    FROM orders
    WHERE status = 'completed'
    GROUP BY YEAR(order_date), MONTH(order_date)
),
trend AS (
    SELECT 
        yr, mn, total_orders, total_revenue,
        LAG(total_orders,1) OVER (ORDER BY yr,mn) AS prev_orders,
        LAG(total_revenue,1) OVER (ORDER BY yr,mn) AS prev_revenue
    FROM monthly_data
)
SELECT TOP 1
    (total_orders + ISNULL(total_orders - prev_orders,0)) AS forecast_next_orders,
    (total_revenue + ISNULL(total_revenue - prev_revenue,0)) AS forecast_next_revenue
FROM trend
ORDER BY yr DESC, mn DESC;




-- Customer Churn Prediction

;WITH customer_stats AS (
    SELECT 
        customer_id,
        MAX(order_date) AS last_order_date,
        COUNT(order_id) AS total_orders,
        SUM(order_amount) AS total_spent
    FROM orders
    WHERE status = 'completed'
    GROUP BY customer_id
)
SELECT 
    customer_id,
    DATEDIFF(DAY, last_order_date, GETDATE()) AS recency_days,
    total_orders AS frequency,
    total_spent AS monetary,
    CASE 
        WHEN DATEDIFF(DAY, last_order_date, GETDATE()) > 250 THEN 'At Risk'
        WHEN DATEDIFF(DAY, last_order_date, GETDATE()) > 300 THEN 'Churned'
        ELSE 'Active'
    END AS churn_status
FROM customer_stats;

-- 3. Payment Method Impact

SELECT 
    o.payment_mode,
    COUNT(o.order_id) AS total_orders,
    SUM(o.order_amount) AS total_revenue,
    SUM(CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
    SUM(CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS cancellation_rate
FROM orders o
GROUP BY o.payment_mode
ORDER BY cancellation_rate DESC;

