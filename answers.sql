-- Zippto Night Owl analysis, SQLite 3.x.
-- Import the cleaned CSVs as orders_delivered_clean, refunds_clean, stores,
-- experiment_assignment, cost_rider_by_hour. Keep money in INR.
-- Launch boundary is inclusive: 2026-09-28 00:00:00 IST.

-- Q1. Delivered orders after cleaning, all 16 weeks.
SELECT COUNT(*) AS delivered_orders FROM orders_delivered_clean;

-- Q2. Net GMV by city since launch (subtract linked refunds).
WITH refunds AS (
 SELECT original_order_id, SUM(refund_amount) AS refund_gmv
 FROM refunds_clean GROUP BY original_order_id
)
SELECT d.city, SUM(d.gmv-COALESCE(r.refund_gmv,0)) AS net_gmv_inr
FROM orders_delivered_clean d LEFT JOIN refunds r ON r.original_order_id=d.order_id
WHERE d.created_at_ist >= '2026-09-28 00:00:00'
GROUP BY d.city ORDER BY net_gmv_inr DESC;

-- Q3. Night share of delivered orders since launch.
SELECT 100.0*SUM(CASE WHEN is_night='True' THEN 1 ELSE 0 END)/COUNT(*) AS night_share_pct
FROM orders_delivered_clean WHERE created_at_ist >= '2026-09-28 00:00:00';

-- Q4. GMV AOV for night and day.
SELECT CASE WHEN is_night='True' THEN 'night' ELSE 'day' END AS hour_band,
       AVG(gmv) AS aov_gmv_inr, COUNT(*) AS orders
FROM orders_delivered_clean WHERE created_at_ist >= '2026-09-28 00:00:00'
GROUP BY hour_band;

-- Q5. On-time share (delivered_minutes <= promised_minutes).
SELECT CASE WHEN is_night='True' THEN 'night' ELSE 'day' END AS hour_band,
       100.0*AVG(CASE WHEN on_time='True' THEN 1.0 ELSE 0.0 END) AS on_time_pct
FROM orders_delivered_clean WHERE created_at_ist >= '2026-09-28 00:00:00'
GROUP BY hour_band;

-- Q6. Margin per order by night/day; includes zero-order store-nights in night overhead.
-- Recursive calendar spans launch through final observed delivered order date.
WITH RECURSIVE dates(d) AS (
 SELECT date('2026-09-28')
 UNION ALL SELECT date(d,'+1 day') FROM dates
 WHERE d < (SELECT date(MAX(created_at_ist)) FROM orders_delivered_clean)
),
night_fixed AS (
 SELECT SUM(CASE WHEN s.night_enabled='True' THEN 2300.0 ELSE 0 END) AS cost
 FROM dates CROSS JOIN stores s
),
base AS (
 SELECT d.*, CAST(strftime('%H',d.created_at_ist) AS INTEGER) AS hr,
        .22*(d.gmv-d.discount)+d.delivery_fee AS net_revenue,
        c.rider_cost_per_order+7.0 AS variable_cost
 FROM orders_delivered_clean d JOIN cost_rider_by_hour c
 ON c.hour=CAST(strftime('%H',d.created_at_ist) AS INTEGER)
 WHERE d.created_at_ist >= '2026-09-28 00:00:00'
),
agg AS (
 SELECT CASE WHEN is_night='True' THEN 'night' ELSE 'day' END AS hour_band,
        COUNT(*) AS orders, SUM(net_revenue-variable_cost) AS variable_contribution
 FROM base GROUP BY hour_band
)
SELECT hour_band, (variable_contribution-CASE WHEN hour_band='night' THEN (SELECT cost FROM night_fixed) ELSE 0 END)/orders AS cm_per_order_inr
FROM agg;

-- Q7. City with lowest night CM/order, with city-specific enabled store cost.
WITH RECURSIVE dates(d) AS (
 SELECT date('2026-09-28') UNION ALL SELECT date(d,'+1 day') FROM dates
 WHERE d < (SELECT date(MAX(created_at_ist)) FROM orders_delivered_clean)
), fixed AS (
 SELECT s.city, COUNT(*)*2300.0*(SELECT COUNT(*) FROM dates) AS cost
 FROM stores s WHERE s.night_enabled='True' GROUP BY s.city
), n AS (
 SELECT d.city, COUNT(*) AS orders,
        SUM(.22*(d.gmv-d.discount)+d.delivery_fee-c.rider_cost_per_order-7.0) AS contrib
 FROM orders_delivered_clean d JOIN cost_rider_by_hour c
 ON c.hour=CAST(strftime('%H',d.created_at_ist) AS INTEGER)
 WHERE d.created_at_ist >= '2026-09-28 00:00:00' AND d.is_night='True'
 GROUP BY d.city
)
SELECT n.city,(n.contrib-COALESCE(f.cost,0))/n.orders AS night_cm_per_order
FROM n LEFT JOIN fixed f ON f.city=n.city ORDER BY night_cm_per_order LIMIT 1;

-- Q8. Repeat rate among customers with >=1 night order.
WITH c AS (
 SELECT customer_id,COUNT(*) AS n FROM orders_delivered_clean
 WHERE created_at_ist >= '2026-09-28 00:00:00' AND is_night='True'
 GROUP BY customer_id
)
SELECT 100.0*SUM(CASE WHEN n>=2 THEN 1 ELSE 0 END)/COUNT(*) AS night_repeat_pct FROM c;

-- Q9. Refunded GMV / GMV, by original delivered order hour band.
WITH r AS (SELECT original_order_id,SUM(refund_amount) AS refund_gmv FROM refunds_clean GROUP BY original_order_id)
SELECT CASE WHEN d.is_night='True' THEN 'night' ELSE 'day' END AS hour_band,
       100.0*SUM(COALESCE(r.refund_gmv,0))/SUM(d.gmv) AS refund_rate_pct
FROM orders_delivered_clean d LEFT JOIN r ON r.original_order_id=d.order_id
WHERE d.created_at_ist >= '2026-09-28 00:00:00' GROUP BY hour_band;

-- Q10. Duplicate order rows removed.
-- Import the original orders.csv as raw_orders. This mirrors clean.py: normalize
-- city first, then deduplicate on every order attribute except created_at and
-- source_system. NULL/blank promo codes are equivalent at this stage.
WITH normalized AS (
 SELECT order_id,customer_id,store_id,rider_id,
        CASE lower(trim(city))
          WHEN 'bombay' THEN 'Mumbai' WHEN 'mumbai' THEN 'Mumbai'
          WHEN 'bengaluru' THEN 'Bengaluru' WHEN 'bangalore' THEN 'Bengaluru' WHEN 'blr' THEN 'Bengaluru'
          WHEN 'gurugram' THEN 'Gurugram' WHEN 'gurgaon' THEN 'Gurugram'
          WHEN 'hyderabad' THEN 'Hyderabad' WHEN 'hyd' THEN 'Hyderabad'
        END AS city,
        status,CAST(gmv AS REAL) AS gmv,CAST(discount AS REAL) AS discount,
        CAST(delivery_fee AS REAL) AS delivery_fee,COALESCE(NULLIF(trim(promo_code),''),'') AS promo_code,
        CAST(promised_minutes AS INTEGER) AS promised_minutes,
        CAST(delivered_minutes AS INTEGER) AS delivered_minutes,is_test
 FROM raw_orders
), duplicate_groups AS (
 SELECT order_id,customer_id,store_id,rider_id,city,status,gmv,discount,delivery_fee,
        promo_code,promised_minutes,delivered_minutes,is_test,COUNT(*) AS n
 FROM normalized
 GROUP BY order_id,customer_id,store_id,rider_id,city,status,gmv,discount,delivery_fee,
          promo_code,promised_minutes,delivered_minutes,is_test
 HAVING COUNT(*)>1
)
SELECT COALESCE(SUM(n-1),0) AS duplicate_rows_removed FROM duplicate_groups;

-- Q11. Raw rows with UTC timestamps (run against original raw_orders).
SELECT COUNT(*) AS raw_utc_rows FROM raw_orders WHERE created_at LIKE '%Z';

-- Q12. Night orders per assigned user; lift = free_delivery / control - 1.
WITH users AS (
 SELECT customer_id,experiment_group FROM experiment_assignment
), night_orders AS (
 SELECT customer_id,COUNT(*) AS night_orders FROM orders_delivered_clean
 WHERE created_at_ist >= '2026-09-28 00:00:00' AND is_night='True'
 GROUP BY customer_id
)
SELECT u.experiment_group, COUNT(*) AS assigned_users,
       1.0*SUM(COALESCE(n.night_orders,0))/COUNT(*) AS night_orders_per_assigned_user
FROM users u LEFT JOIN night_orders n ON n.customer_id=u.customer_id
GROUP BY u.experiment_group;
