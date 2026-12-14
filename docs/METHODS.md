# Model and metric definitions

## From source to decision

1. prepare.py reads the seven CSV tables and assigns stable integer keys within each file set. The customer key belongs to the order-specific customer record. The buyer key represents customer_unique_id across purchases. Review text, postal codes, cities, seller details and geolocation stay out of the local build.
2. The schema enforces uniqueness, parent keys, valid review scores and nonnegative amounts. The loader checks every input row count and rejects unexpected columns in the compact archive. Missing input does not trigger simulated data.
3. v_scope filters the orders. Item totals, payment totals and one review per order are joined separately. The latest review answer wins. Ties use descending converted review key and score. The model keeps unrated orders. Delivery is late only when its calendar date is later than the promise.
4. fact_orders holds one row per purchase, with a unique index to enforce the grain. journeys sequences each buyer’s purchases by timestamp and then local order key. profiles holds a single record per buyer. The day of the first order is day zero.
5. Views aggregate the facts. Python verifies totals and writes CSV, JSON and an embedded HTML report. The workbook contains the same aggregate inputs in a fixed Excel template, two native PivotTables and a state lookup. A Windows refresh script copies a matching run into a new workbook.

## Study filters

All 99,441 orders are classified once. There are 2,963 orders with other statuses, 267 delivered purchases before January 2017 and 6,351 after July 2018. The resulting sample contains 89,860 delivered orders. This fixed 19-month window skips sparse 2016 activity and leaves time after July for fulfilment near the end of the source release. The observation date is 31 July 2018.

Purchase date determines the sales period. Delivery and review fields reflect eventual outcomes in the available snapshot, even when obtained later. This is a retrospective study. Buyers active before the start can be misclassified as newly observed. Purchases after the cutoff do not contribute to customer history. There is no cross-platform identity matching.

## Table relationships

| Base table | Grain and join key | Use |
|---|---|---|
| customers | customer, many records may share buyer | Link orders to a customer history and state |
| orders | ord, linked by customer | Purchase timestamp, final status and delivery dates |
| order_items | ord and line_no | Item price, freight and product |
| order_payments | ord and payment_no | Reconcile total paid |
| order_reviews | Review response linked by ord | Rating and latest answer |
| products | product | Portuguese category |
| translation | category_pt | English label, with Portuguese or Unclassified fallback |
| calendar | month_key and zero-based month_index | Explicit zero months and complete quarter flags |

## Reading the exports

| Report | Grain and calculation |
|---|---|
| summary | One row. Item sales equal the sum of price across delivered lines. Average order value divides sales by orders. Observed value divides by unique buyers. |
| sensitivity | Buyers first seen at least 90 days before cutoff. A second order may occur on day zero. The stricter metric checks every order on days 1–90. |
| monthly | Orders, active buyers, item sales and average order by month. Growth divides the change by prior sales. Missing or zero prior sales yield an empty rate. |
| quarterly | Six full quarters. July 2018 is excluded from this table only. |
| cohorts | One row per observable cohort and calendar age. M0 counts all members. M1 counts distinct buyers active the next month divided by initial cohort size. This is interval retention and can rise after a fall. |
| frequency | Count of buyers by exact order frequency and mean days to second order. Single-order buyers have no second-order interval. |
| segments | Counts and sales for mutually exclusive recency, frequency and monetary groups. |
| delivery | Delivery timing, mean elapsed days, rating counts, average stars and share of one- or two-star responses. Missing ratings are excluded from rating denominators. |
| states | State of customer record per order. A buyer can occur in several states. The late rate excludes unknown timing. |
| state_service | Orders and sales by state and timing. Source for both Excel PivotTables. |
| categories | Line-level sales and freight. Count distinct orders within each category. Only line revenue is additive across categories. |
| value | Mature and newer buyers by first-order amount, with a 180-day revenue estimate. |
| quality | Required checks compared with zero and separate counts of source anomalies. |
| coverage | Mutually exclusive reasons for inclusion or exclusion. |

Stored monetary measures use cents. CSV money fields use USD. The original BRL cents are retained for payment reconciliation. Each item is converted before aggregation using the purchase month. See [monthly exchange rates](EXCHANGE_RATES.md). CSV rate fields use fractions. The workbook applies percentage formats. Excel gross profit equals category item sales minus supplied total cost of goods sold. Gross margin divides this result by sales. A missing cost is unknown. No freight allocation, selling fees, refunds or taxes are estimated.

## RFM rules

These descriptive bands are analyst choices. They preserve ties among buyers with one purchase. They are not validated churn thresholds.

| Score | Recency at cutoff | Frequency | Cumulative item sales |
|---|---|---|---|
| 3 | 0–60 days | At least 3 | $60 or more |
| 2 | 61–180 days | 2 | $25 to below $60 |
| 1 | Over 180 days | 1 | Below $25 |

Apply the first matching rule. Recent high-value repeat buyers have F ≥ 2, R = 3 and M = 3. Dormant repeat buyers have F ≥ 2 and R = 1. Other repeat covers remaining F ≥ 2 buyers. Recent single buyers have R = 3. High-value single buyers are remaining singles with M = 3. All others fall in Other single. Totals reconcile to distinct customers.

## Customer value and checks

The 180-day revenue proxy uses purchase days 0 through 179 inclusive. Buyers with at least 179 days of follow-up are mature. Within each first-ticket band calculate their mean spend in that window after subtracting the first order. Add it to the average first order among less mature buyers in the same band. Already observed repeat orders from newer buyers do not enter this acquisition-time estimate. Validate against a later release before using it for forecasts.

The pipeline stops on a duplicate order fact, lost order, changed merchandise total, failed buyer count, incorrect month zero, invalid journey chronology or unreconciled aggregate. There are 521 multi-review orders, 622 missing reviews, eight unknown delivery timings, zero absent payment totals and 268 payment differences above one BRL cent. Those observations remain visible. The product dimension leaves 1,504 lines unclassified.

## Query design

A direct join of two item rows, two payment rows and two review rows would yield eight rows for one order. The small test fixture exercises exactly this case. Aggregating to order level first preserves 70 BRL ($21.94) of sales for its first order. Reusing fact_orders avoids repeating that join for each report. The index on buyer, purchased and ord supports chronological lookups. State and day share a composite index. Use the paired EXPLAIN queries to inspect the access plan on your own MySQL server.
