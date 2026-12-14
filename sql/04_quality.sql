-- One row per test. Investigate warnings separately from structural failures.
CREATE VIEW v_quality AS
SELECT 'Missing fact rows' AS test_name, 'error' AS severity,
 (SELECT COUNT(*) FROM v_scope)-(SELECT COUNT(*) FROM fact_orders) AS exceptions
UNION ALL SELECT 'Source sales gap in BRL cents','error',
 (SELECT SUM(i.price_cents) FROM order_items i JOIN v_scope o ON i.ord=o.ord)-(SELECT SUM(raw_gmv) FROM fact_orders)
UNION ALL SELECT 'USD sales gap in cents','error',
 (SELECT SUM(price_cents) FROM usd_items)-(SELECT SUM(gmv) FROM fact_orders)
UNION ALL SELECT 'Missing exchange rates','error',COUNT(*) FROM calendar c
 LEFT JOIN fx_monthly x ON x.month_key=c.month_key WHERE x.month_key IS NULL
UNION ALL SELECT 'Buyer profile count difference','error',
 (SELECT COUNT(DISTINCT buyer) FROM fact_orders)-(SELECT COUNT(*) FROM profiles)
UNION ALL SELECT 'Month zero mismatch','error',COUNT(*) FROM v_cohorts WHERE month_age=0 AND active_buyers<>buyers
UNION ALL SELECT 'Invalid time order','error',COUNT(*) FROM journeys WHERE gap_days<0 OR age_days<0
UNION ALL SELECT 'Missing review','info',COUNT(*) FROM fact_orders WHERE rating IS NULL
UNION ALL SELECT 'Unknown delivery timing','info',COUNT(*) FROM fact_orders WHERE service='Unknown'
UNION ALL SELECT 'Payment absent','info',COUNT(*) FROM fact_orders WHERE raw_paid IS NULL
UNION ALL SELECT 'Payment gap above one BRL cent','info',COUNT(*) FROM fact_orders WHERE ABS(raw_gmv+raw_freight-raw_paid)>1
UNION ALL SELECT 'Orders with multiple reviews','info',COUNT(*) FROM
 (SELECT r.ord FROM order_reviews r JOIN fact_orders f ON f.ord=r.ord GROUP BY r.ord HAVING COUNT(*)>1) multiples;

CREATE VIEW v_coverage AS
SELECT CASE WHEN status_code<>'delivered' THEN 'Other status'
 WHEN DATE(purchased)<s.start_day THEN 'Before window'
 WHEN DATE(purchased)>s.end_day THEN 'After window' ELSE 'Included' END AS scope_group,
 COUNT(*) AS order_count
FROM orders CROSS JOIN settings s GROUP BY 1;
