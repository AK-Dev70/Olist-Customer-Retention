-- MySQL only. Run with the generated schema active.
DELIMITER //
CREATE PROCEDURE segment_detail(IN requested_segment VARCHAR(64),IN min_orders INT)
SQL SECURITY INVOKER
BEGIN
  IF min_orders<1 OR min_orders IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='min_orders must be positive';
  END IF;
  SELECT cohort,segment,COUNT(*) AS buyers,ROUND(SUM(spend)/100,2) AS sales_usd,
    ROUND(AVG(spend)/100,2) AS value_usd
  FROM profiles WHERE (requested_segment IS NULL OR segment=requested_segment)
    AND purchases>=min_orders
  GROUP BY cohort,segment ORDER BY cohort,segment;
END//
CREATE PROCEDURE state_monthly(IN region_code CHAR(2))
SQL SECURITY INVOKER
BEGIN
  SELECT month_key,COUNT(*) AS orders_total,ROUND(SUM(gmv)/100,2) AS sales_usd,
    ROUND(AVG(rating),2) AS stars
  FROM fact_orders WHERE state_code=region_code GROUP BY month_key ORDER BY month_key;
END//
DELIMITER ;
