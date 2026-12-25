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

-- Q10. Duplicate rows removed (run against original raw orders.csv before cleaning).
-- Exact rule: identical order attributes after city normalization and UTC->IST,
-- excluding created_at/source_system; prefer source_system='app'.
-- The supplied archive has only cleaned output. Its CLEANING_NOTES.md records 3,702.
-- SELECT COUNT(*) FROM (SELECT normalized_order_key,COUNT(*) n FROM raw_orders GROUP BY normalized_order_key HAVING n>1);

-- Q11. Raw rows with UTC timestamps (run against original raw orders.csv).
-- The supplied archive has only cleaned output. Its CLEANING_NOTES.md records 102,224.
-- SELECT COUNT(*) FROM raw_orders WHERE created_at LIKE '%Z';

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
