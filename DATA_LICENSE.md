# Source and reuse

Olist, [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), Kaggle. The dataset is distributed under [Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-nc-sa/4.0/).

The source files used for this build came from the [raw gzip mirror](https://github.com/JustJay7/olist-late-delivery/tree/7f2445cf7d6a37a5fad07a5b4d252ec49b0cb805/data/raw), which [documents its upstream copy](https://github.com/JustJay7/olist-late-delivery/blob/7f2445cf7d6a37a5fad07a5b4d252ec49b0cb805/DATA_LICENSE.md). Only raw CSV data was used. All project queries, code, reports and interpretation were developed separately. No endorsement by Olist is implied.

The data projection, data in the local Workbench loader and derived data reports are shared under the same CC BY-NC-SA 4.0 licence. Retain attribution, indicate changes and follow the linked noncommercial and share-alike terms. This notice covers the data and its adaptations.

## Changes

Seven of nine tables are retained. Geolocation and sellers are unused. The compact projection preserves all rows from the seven inputs, replaces identifiers with integer keys, keeps state instead of city or postal code, omits free-text reviews and unrelated fields, truncates arrival and promise timestamps to calendar dates, and stores money in cents. Analysis filters are applied after loading. The workbook and HTML contain aggregates only.

| Raw input | Rows |
|---|---:|
| Customers | 99,441 |
| Orders | 99,441 |
| Order items | 112,650 |
| Order payments | 103,886 |
| Order reviews | 99,224 |
| Products | 32,951 |
| Category translations | 71 |

The local file data/olist.zip has SHA-256 digest `b44c0e26e492ef4a43f7adf5296d137d77c390ac5b3cfd9a690a5ce3834c6a08`. Regenerated ZIP metadata may change the digest.
