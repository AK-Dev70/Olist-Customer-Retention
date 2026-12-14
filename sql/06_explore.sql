SELECT month_key, brl_per_usd_1e4 / 10000.0 AS brl_per_usd FROM fx_monthly ORDER BY month_key;
-- Select your new schema in Workbench. Run one statement at a time or run all.
SELECT * FROM v_quality ORDER BY severity;
SELECT * FROM v_summary;
SELECT * FROM v_monthly ORDER BY month_key;
SELECT * FROM v_quarterly ORDER BY quarter_key;
SELECT * FROM v_segments ORDER BY buyers DESC;
SELECT * FROM v_frequency ORDER BY purchases;
SELECT * FROM v_cohorts ORDER BY cohort,month_age;
SELECT * FROM v_delivery;
SELECT * FROM v_states ORDER BY sales_usd DESC;
SELECT * FROM v_categories ORDER BY sales_usd DESC;
SELECT * FROM v_value ORDER BY ticket_band;
CALL segment_detail(NULL,2);
CALL state_monthly('SP');
-- Same answer, compare key, estimated rows and access type on your server.
EXPLAIN SELECT SUM(gmv) FROM fact_orders IGNORE INDEX (ix_fact_region)
 WHERE state_code='AC' AND day_key BETWEEN '2018-01-01' AND '2018-01-31';
EXPLAIN SELECT SUM(gmv) FROM fact_orders
 WHERE state_code='AC' AND day_key BETWEEN '2018-01-01' AND '2018-01-31';
SELECT * FROM v_sensitivity;
