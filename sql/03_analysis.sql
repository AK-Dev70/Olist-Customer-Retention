-- Currency in report views is USD. Rates are fractions. NULL denotes unavailable.
CREATE VIEW v_summary AS
SELECT COUNT(*) AS buyers,SUM(purchases) AS order_count,ROUND(SUM(spend)/100.0,2) AS sales_usd,
       ROUND(SUM(spend)/100.0/SUM(purchases),2) AS aov_usd,
       SUM(CASE WHEN purchases>1 THEN 1 ELSE 0 END) AS repeat_buyers,
       AVG(CASE WHEN purchases>1 THEN 1.0 ELSE 0 END) AS repeat_rate,
       SUM(CASE WHEN observed_days>=90 THEN 1 ELSE 0 END) AS eligible_90,
       SUM(CASE WHEN observed_days>=90 AND second_day<=90 THEN 1 ELSE 0 END) AS returned_90,
       AVG(CASE WHEN observed_days>=90 THEN CASE WHEN second_day<=90 THEN 1.0 ELSE 0 END END) AS rate_90,
       ROUND(AVG(spend)/100.0,2) AS observed_value_usd
FROM profiles;

CREATE VIEW v_segments AS
SELECT segment,COUNT(*) AS buyers,SUM(purchases) AS order_count,ROUND(SUM(spend)/100.0,2) AS sales_usd,
       ROUND(AVG(recency),1) AS avg_recency_days,ROUND(AVG(spend)/100.0,2) AS value_usd
FROM profiles GROUP BY segment;

CREATE VIEW v_frequency AS
SELECT purchases,COUNT(*) AS buyers,ROUND(SUM(spend)/100.0,2) AS sales_usd,
       ROUND(AVG(second_day),1) AS mean_days_to_second
FROM profiles GROUP BY purchases;

CREATE VIEW v_monthly AS
WITH revenue AS (
 SELECT c.month_key,COUNT(f.ord) AS order_count,COALESCE(SUM(f.gmv),0) AS sales,
        COUNT(DISTINCT f.buyer) AS active_buyers
 FROM calendar c LEFT JOIN fact_orders f ON c.month_key=f.month_key GROUP BY c.month_key
), prior AS (
 SELECT a.*, LAG(sales) OVER (ORDER BY month_key) AS previous_sales FROM revenue a
)
SELECT month_key,order_count,ROUND(sales/100.0,2) AS sales_usd,active_buyers,
       ROUND(sales/100.0/NULLIF(order_count,0),2) AS aov_usd,
       (sales-previous_sales)*1.00000000/NULLIF(previous_sales,0) AS mom
FROM prior;

CREATE VIEW v_quarterly AS
WITH quarters AS (
 SELECT c.quarter_key,COUNT(f.ord) AS order_count,COALESCE(SUM(f.gmv),0) AS sales
 FROM calendar c LEFT JOIN fact_orders f ON f.month_key=c.month_key
 WHERE c.full_quarter=1 GROUP BY c.quarter_key
), prior AS (
 SELECT q.*, LAG(sales) OVER (ORDER BY quarter_key) AS previous_sales FROM quarters q
)
SELECT quarter_key,order_count,ROUND(sales/100.0,2) AS sales_usd,
       (sales-previous_sales)*1.00000000/NULLIF(previous_sales,0) AS qoq
FROM prior;

-- Months that have not happened are omitted. Observed months with no returns are zeros.
CREATE VIEW v_cohorts AS
WITH bases AS (
 SELECT cohort,start_index,COUNT(*) AS buyers FROM profiles GROUP BY cohort,start_index
), active AS (
 SELECT p.cohort,j.month_index,COUNT(DISTINCT j.buyer) AS active_count
 FROM journeys j JOIN profiles p ON j.buyer=p.buyer GROUP BY p.cohort,j.month_index
)
SELECT b.cohort,m.month_index-b.start_index AS month_age,b.buyers,COALESCE(a.active_count,0) AS active_buyers,
       COALESCE(a.active_count,0)*1.00000000/b.buyers AS retention
FROM bases b JOIN calendar m ON m.month_index>=b.start_index
LEFT JOIN active a ON a.cohort=b.cohort AND a.month_index=m.month_index;

CREATE VIEW v_delivery AS
SELECT service,COUNT(*) AS order_count,COUNT(rating) AS rated,ROUND(AVG(rating),3) AS stars,
       ROUND(AVG(transit_days),2) AS days_to_delivery,
       AVG(CASE WHEN rating IS NULL THEN NULL WHEN rating<=2 THEN 1.00000000 ELSE 0 END) AS low_rating_rate
FROM fact_orders GROUP BY service;

CREATE VIEW v_states AS
SELECT state_code,COUNT(*) AS order_count,COUNT(DISTINCT buyer) AS buyers,
       ROUND(SUM(gmv)/100.0,2) AS sales_usd,ROUND(AVG(gmv)/100.0,2) AS aov_usd,
       AVG(CASE WHEN service='Late' THEN 1.00000000 WHEN service='On time' THEN 0 END) AS late_rate,
       ROUND(AVG(rating),3) AS stars
FROM fact_orders GROUP BY state_code;

CREATE VIEW v_categories AS
SELECT COALESCE(t.category_en,p.category_pt,'Unclassified') AS category,
       COUNT(*) AS units,COUNT(DISTINCT f.ord) AS order_count,
       ROUND(SUM(i.price_cents)/100.0,2) AS sales_usd,ROUND(SUM(i.freight_cents)/100.0,2) AS freight_usd,
       ROUND(SUM(i.price_cents)*1.00000000/NULLIF((SELECT SUM(gmv) FROM fact_orders),0),8) AS sales_share
FROM fact_orders f JOIN usd_items i ON f.ord=i.ord JOIN products p ON p.product=i.product
LEFT JOIN translation t ON t.category_pt=p.category_pt GROUP BY COALESCE(t.category_en,p.category_pt,'Unclassified');

-- Finite-horizon revenue proxy for CLV at acquisition. Only fully observed histories train it.
CREATE VIEW v_value AS
WITH mature AS (
 SELECT ticket_band,COUNT(*) AS sample_size,AVG(first_180-initial_gmv) AS extra,
        AVG(first_180) AS value_180 FROM profiles WHERE observed_days>=179 GROUP BY ticket_band
), recent AS (
 SELECT ticket_band,COUNT(*) AS new_buyers,AVG(initial_gmv) AS first_ticket FROM profiles
 WHERE observed_days<179 GROUP BY ticket_band
)
SELECT m.ticket_band,m.sample_size,ROUND(m.value_180/100.0,2) AS historical_180_usd,
       ROUND(m.extra/100.0,2) AS repeat_component_usd,r.new_buyers,
       ROUND(r.first_ticket/100.0,2) AS new_first_usd,
       ROUND((r.first_ticket+m.extra)/100.0,2) AS estimated_180_usd
FROM mature m LEFT JOIN recent r ON m.ticket_band=r.ticket_band;

CREATE VIEW v_state_service AS
SELECT state_code,service,COUNT(*) AS order_count,ROUND(SUM(gmv)/100.0,2) AS sales_usd
FROM fact_orders GROUP BY state_code,service;

-- A buyer who bought twice on day zero can still return on a later day.
CREATE VIEW v_sensitivity AS
WITH follow_up AS (
 SELECT buyer,MAX(CASE WHEN age_days BETWEEN 1 AND 90 THEN 1 ELSE 0 END) AS later
 FROM journeys GROUP BY buyer
)
SELECT COUNT(*) AS eligible,
 SUM(CASE WHEN p.second_day=0 THEN 1 ELSE 0 END) AS same_day_second,
 SUM(f.later) AS later_buyers,AVG(f.later*1.00000000) AS later_rate,
 SUM(CASE WHEN p.second_day=0 THEN f.later ELSE 0 END) AS both_types
FROM profiles p JOIN follow_up f ON p.buyer=f.buyer WHERE p.observed_days>=90;
