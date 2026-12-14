-- Materialise the expensive joins once. Both engines execute this file unchanged.
CREATE INDEX ix_status_date ON orders(status_code,purchased);
CREATE INDEX ix_review_latest ON order_reviews(ord,answered,review_key);
CREATE INDEX ix_buyer ON customers(buyer);
CREATE INDEX ix_category ON products(category_pt);

CREATE VIEW v_scope AS
SELECT o.*,c.buyer,c.state_code
FROM orders o JOIN customers c ON c.customer=o.customer CROSS JOIN settings s
WHERE o.status_code='delivered' AND DATE(o.purchased) BETWEEN s.start_day AND s.end_day;

-- Convert nonnegative line amounts to USD cents with half-up rounding.
-- Keep original cents for the independent payment audit.
CREATE TABLE usd_items AS
SELECT i.ord,i.line_no,i.product,i.price_cents AS raw_price,i.freight_cents AS raw_freight,
 CAST(FLOOR((i.price_cents*10000.00000000+x.brl_per_usd_1e4/2.0)/x.brl_per_usd_1e4) AS SIGNED) AS price_cents,
 CAST(FLOOR((i.freight_cents*10000.00000000+x.brl_per_usd_1e4/2.0)/x.brl_per_usd_1e4) AS SIGNED) AS freight_cents
FROM order_items i JOIN v_scope s ON s.ord=i.ord
JOIN fx_monthly x ON x.month_key=SUBSTR(s.purchased,1,7);
CREATE UNIQUE INDEX ix_usd_order_line ON usd_items(ord,line_no);

-- Collapse lines, split tenders and multiple reviews separately. One row per order.
CREATE TABLE fact_orders AS
WITH item_totals AS (
  SELECT ord,SUM(price_cents) AS gmv,SUM(freight_cents) AS freight,SUM(raw_price) AS raw_gmv,SUM(raw_freight) AS raw_freight,COUNT(*) AS units
  FROM usd_items GROUP BY ord
), payments AS (
  SELECT ord,SUM(paid_cents) AS paid FROM order_payments GROUP BY ord
), rated AS (
  SELECT ord,rating,ROW_NUMBER() OVER (
    PARTITION BY ord ORDER BY answered DESC,review_key DESC,rating DESC
  ) AS pos FROM order_reviews
)
SELECT o.ord,o.buyer,o.state_code,o.purchased,DATE(o.purchased) AS day_key,
       m.month_key,m.month_index,m.quarter_key,m.full_quarter,l.gmv,l.freight,l.units,
       l.raw_gmv,l.raw_freight,p.paid AS raw_paid,r.rating,DATEDIFF(o.arrived,DATE(o.purchased)) AS transit_days,
       CASE WHEN o.arrived IS NULL OR o.promised IS NULL THEN 'Unknown'
            WHEN o.arrived>o.promised THEN 'Late' ELSE 'On time' END AS service
FROM v_scope o JOIN item_totals l ON l.ord=o.ord
JOIN calendar m ON m.month_key=SUBSTR(o.purchased,1,7)
LEFT JOIN payments p ON p.ord=o.ord
LEFT JOIN rated r ON r.ord=o.ord AND r.pos=1;

CREATE UNIQUE INDEX ix_fact_ord ON fact_orders(ord);
CREATE INDEX ix_fact_history ON fact_orders(buyer,purchased,ord);
CREATE INDEX ix_fact_month ON fact_orders(month_index);
CREATE INDEX ix_fact_region ON fact_orders(state_code,day_key);

CREATE TABLE journeys AS
WITH ranked AS (
 SELECT f.*, ROW_NUMBER() OVER (PARTITION BY buyer ORDER BY purchased,ord) AS purchase_no,
        MIN(day_key) OVER (PARTITION BY buyer) AS first_day,
        LAG(day_key) OVER (PARTITION BY buyer ORDER BY purchased,ord) AS prior_day
 FROM fact_orders f
)
SELECT buyer,ord,month_key,month_index,day_key,first_day,purchase_no,gmv,
       DATEDIFF(day_key,first_day) AS age_days,DATEDIFF(day_key,prior_day) AS gap_days
FROM ranked;
CREATE INDEX ix_journey ON journeys(buyer,purchase_no);

-- Explicit RFM bands preserve ties in the many one-order accounts.
CREATE TABLE profiles AS
WITH history AS (
 SELECT buyer,MIN(month_key) AS cohort, MIN(month_index) AS start_index,
        MIN(first_day) AS acquired,MAX(day_key) AS last_day,COUNT(*) AS purchases,
        SUM(gmv) AS spend,MAX(CASE WHEN purchase_no=1 THEN gmv END) AS initial_gmv,
        SUM(CASE WHEN age_days<180 THEN gmv ELSE 0 END) AS first_180,
        MIN(CASE WHEN purchase_no=2 THEN age_days END) AS second_day
 FROM journeys GROUP BY buyer
), scores AS (
 SELECT h.*,DATEDIFF(s.end_day,acquired) AS observed_days,
        DATEDIFF(s.end_day,last_day) AS recency,
        CASE WHEN DATEDIFF(s.end_day,last_day)<=60 THEN 3
             WHEN DATEDIFF(s.end_day,last_day)<=180 THEN 2 ELSE 1 END AS r_score,
        CASE WHEN purchases>=3 THEN 3 WHEN purchases=2 THEN 2 ELSE 1 END AS f_score,
        CASE WHEN spend>=6000 THEN 3 WHEN spend>=2500 THEN 2 ELSE 1 END AS m_score
 FROM history h CROSS JOIN settings s
)
SELECT x.*, CASE WHEN f_score>=2 AND r_score=3 AND m_score=3 THEN 'Recent high-value repeat'
 WHEN f_score>=2 AND r_score=1 THEN 'Dormant repeat'
 WHEN f_score>=2 THEN 'Other repeat'
 WHEN r_score=3 THEN 'Recent single'
 WHEN m_score=3 THEN 'High-value single'
 ELSE 'Other single' END AS segment,
 CASE WHEN initial_gmv<2500 THEN 'A. Under $25' WHEN initial_gmv<6000 THEN 'B. $25 to under $60'
 ELSE 'C. $60 and above' END AS ticket_band
FROM scores x;
CREATE UNIQUE INDEX ix_profile_buyer ON profiles(buyer);
CREATE INDEX ix_profile_cohort ON profiles(start_index);
