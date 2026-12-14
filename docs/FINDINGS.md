# How many customers came back?

## Decision

Use **a purchase on a later calendar day within 90 days** as the primary metric for a re-engagement experiment. Require 90 days of observation for every buyer and keep same-day orders as a separate diagnostic. The historical baseline for this measure is **1.31%**.

| Definition | Returning buyers | Eligible buyers | Rate |
|---|---:|---:|---:|
| At least two delivered orders in the full window | 2,609 | 86,960 | 3.00% |
| Another order on days 0–90 | 1,623 | 69,149 | 2.35% |
| Another order on days 1–90 | 903 | 69,149 | 1.31% |

The first row gives early buyers more time to return. The other two use the same eligible population. Of 746 buyers whose second order came on day zero, 26 also returned on a later date within 90 days. Subtracting all 746 from 1,623 would miss those 26. The correct later-day count is 1,623 − 746 + 26 = 903. Multiple orders on one day could reflect split purchases. These records cannot establish intent.

**How to reproduce** — Open summary.csv, sensitivity.csv or the Excel Summary sheet. In the SQL, compare v_summary with v_sensitivity.

## Three decisions worth testing

### 1. Start with a controlled follow-up

The study ends with 11,714 recent single-order buyers. Their follow-up time varies. Treat this as a candidate audience size, not an estimate of churn. For a prospective test, randomly assign eligible new buyers after their first purchase to a useful product follow-up or business as usual. Use a consistent contact window and measure later-day repeat orders per assigned buyer at day 90. Estimate lift with a confidence interval. Monitor opt-outs, returns and campaign expense before scaling. The historical data cannot measure this campaign’s impact.

### 2. Investigate late deliveries in Rio de Janeiro

Of 5,993 rated late orders, 63.69% received one or two stars. Among 83,237 rated on-time orders that share was 9.38%. Average scores were 2.22 and 4.28 out of five, respectively. Rio de Janeiro had 1,453 late orders out of 11,587, a 12.54% rate. São Paulo had more late orders in absolute terms, 1,532, but a lower rate of 4.11% among known timings.

Check promised delivery times, product mix, transport routes and review response rates. A controlled test of proactive delay notices could measure whether communication helps. These comparisons show association. They do not identify the cause of poor ratings.

### 3. Check the sales mix before increasing acquisition spend

From Q1 to Q2 2018, sales fell from $832,901.08 to $781,776.43, a 6.14% decrease in USD. Over that period the Brazilian real weakened against the dollar. The same orders measured in local currency show a 3.80% sales increase. Use the local measure for domestic operating performance and USD to assess the translated value. Order counts fell from 20,627 to 19,646 and average order value slipped from $40.38 to $39.79. Investigate which categories and price bands drove the increase. Health and beauty led item sales at $330,072.31, closely followed by watches and gifts at $325,198.84. Obtain product cost and return data before ranking these categories by profit.

## How much is a new customer worth?

For buyers whose first order was between $25 and $60, excluding $60, newer buyers spent $38.31 on their first order on average. Mature buyers in that band added $1.21 in repeat sales over 180 days. The resulting estimate is $39.52 per newer buyer. Most estimated value comes from the initial order. A discount applied to every first order could therefore be costly. Obtain contribution margins and incremental lift before setting a budget.

The 180-day estimate assumes comparable purchasing patterns across cohorts. It is a historical benchmark, with no claim of predictive accuracy or net lifetime profit.

## Interview walkthrough

1. Show Dashboard B13 and compare RJ with SP. Explain why the state with the highest late count can have a lower rate.
2. Show the retention heatmap. Explain that a blank future month differs from a measured zero.
3. Walk through the 26 overlapping buyers and explain the 1.31% baseline.
4. Open sql/02_model.sql. Explain how separately aggregating items and payments prevents duplicate revenue.
5. Run the quality views. Explain the 268 payment discrepancies above one BRL cent and why adding freight or replacing line sales with payment totals would change the metric.

After reproducing the analysis yourself, a concise résumé bullet could read “Analysed 89,860 delivered Olist orders with SQL and Excel, built 19 monthly customer cohorts and found that the 90-day repeat rate fell from 2.35% to 1.31% when same-day orders were excluded.” Mention MySQL specifically once you have run that route.
