# US dollar reporting

The [Federal Reserve H.10 monthly series EXBZUS](https://fred.stlouisfed.org/data/EXBZUS) gives Brazilian reais per US dollar. Each delivered item's price and freight are divided separately by the rate for the purchase month and rounded half up to USD cents. For example, an item priced at 319.01 BRL in January 2017 is worth $100.00 at 3.1901 BRL per dollar. These are monthly translations and may differ from the exchange rate available at a particular checkout.

The original order items and payments remain in Brazilian centavos. The usd_items table supplies converted amounts for sales, category shares, spending bands, order averages and 180-day revenue. Quality checks reconcile payments in their original currency. The order window and all customer counts are unchanged. The two new USD spending thresholds are $25 and $60. Reclassifying buyers can change segment sizes.

The rates are stored in sql/01_schema.sql as integers scaled by 10,000. SQL file 02 applies the conversion. Run the first query in sql/06_explore.sql to inspect the rates. No live exchange-rate service is required.

| Purchase month | BRL per USD |
|---|---:|
| 2017-01 | 3.1901 |
| 2017-02 | 3.1057 |
| 2017-03 | 3.1275 |
| 2017-04 | 3.1390 |
| 2017-05 | 3.2043 |
| 2017-06 | 3.2954 |
| 2017-07 | 3.1994 |
| 2017-08 | 3.1478 |
| 2017-09 | 3.1325 |
| 2017-10 | 3.1923 |
| 2017-11 | 3.2629 |
| 2017-12 | 3.2950 |
| 2018-01 | 3.2115 |
| 2018-02 | 3.2507 |
| 2018-03 | 3.2790 |
| 2018-04 | 3.4089 |
| 2018-05 | 3.6316 |
| 2018-06 | 3.7710 |
| 2018-07 | 3.8221 |
