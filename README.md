# Olist customer behaviour and retention in USD

[**View the live dashboard**](https://ak-dev70.github.io/Olist-Customer-Retention/)

[Download the interactive dashboard](https://github.com/AK-Dev70/Olist-Customer-Retention/raw/refs/heads/main/outputs/Dashboard.html) and open the saved HTML file in your browser.

How many Olist buyers came back on a different day? Of 69,149 buyers with 90 days of follow-up, **903 returned on days 1–90 (1.31%)**. Counting additional orders on the purchase date raises that figure to 1,623 (2.35%). That distinction changes how a retention campaign should be measured.

[Business findings](docs/FINDINGS.md) · [Excel workbook](outputs/Olist_Analysis.xlsx) · [Offline dashboard](outputs/Dashboard.html) · [Metric definitions](docs/METHODS.md) · [Data attribution](DATA_LICENSE.md)

![Excel dashboard showing merchandise sales, the state selector and monthly results](docs/dashboard.png)

## Scope

This study uses the Brazilian E-Commerce Public Dataset by Olist. It covers purchases from January 2017 through July 2018 with final status delivered. The analysis treats the buyer’s first purchase within this window as their first observed order. The reports use US dollars ($). Every line is translated from Brazilian reais at the monthly rate for its purchase date. [View the exchange rates and rounding rules](docs/EXCHANGE_RATES.md). Item sales represent gross merchandise value (GMV). Freight, costs and marketplace income are separate concepts.

| Result | Value |
|---|---:|
| Raw orders scanned | 99,441 |
| Included orders | 89,860 |
| Unique buyers | 86,960 |
| Buyers with multiple orders | 2,609 |
| Item sales | $3,703,142.91 |
| Average order | $41.21 |
| Average observed spend per buyer | $42.58 |

## Review without installation

Use the live dashboard above, or download the project for offline use. Open **outputs/Dashboard.html** in a browser. A repository file viewer may show HTML source, so open the saved file locally. All data and logic are embedded. Select monthly sales, orders or average order value. In Retention, switch between customer counts and percentages. In Delivery, sort the state table by late rate.

Open **outputs/Olist_Analysis.xlsx** with Excel 2021 or Microsoft 365 for XLOOKUP. In Dashboard B13, select SP or RJ. The state row updates while the nationwide totals stay fixed. The two native PivotTables use Breakdown. The Categories sheet accepts optional total cost of goods sold in column H. Blank cells keep gross profit and margin unavailable. A zero cost means an explicitly known zero. The source provides no product cost figures.

## Rebuild on Windows

Use Python 3.11 or newer, including 3.12. The offline route uses only the standard library. From the extracted Olist folder open PowerShell or a VS Code terminal. Use python in place of py -3 if needed.

```powershell
py -3 --version
py -3 pipeline.py --mysql
py -3 -m unittest discover -s tests -v
```

The full offline ZIP includes data/olist.zip. For a GitHub checkout use the original release instructions below. Run_Windows.cmd runs the build and opens the refreshed dashboard. It leaves MySQL untouched. New results go in **build/**. The portable run executes the same schema and analysis SQL in SQLite, adding a Python DATEDIFF function. It writes a queryable retention.db, 14 CSV reports, reports.json, Dashboard.html and, when requested, workbench.sql. Rerunning replaces generated files. Keep personal work outside build. No credentials are stored.

### Rebuild from the original release

For a Git checkout or an independent reproduction, download the [Olist archive from Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce). Keep the original ZIP or extract its CSVs into one directory. Run the following with your actual download path.

```powershell
py -3 prepare.py "$HOME\Downloads\archive.zip"
py -3 pipeline.py --input data/rebuilt.zip --mysql --schema olist_review
```

The first step projects seven CSVs, changes identifiers consistently within the release and converts amounts into integer cents. The second runs the analysis. A changed row order can assign different internal IDs. Compare totals, not archive hashes. For a quick offline build use the bundled projection; no download or sign-in is needed. The spreadsheet mapping and narrative target this release and study window.

### Run the analysis in MySQL Workbench

1. Connect to a local MySQL Server 8.0.21+ or 8.4 account permitted to create a database, tables, views, indexes and routines. Workbench is the client. Start the server separately if needed.
2. Check **Schemas** for the intended database. Use a fresh name. The laptop script data/Workbench.sql uses olist_retention_usd. For another name, run `py -3 pipeline.py --mysql --schema olist_review_2` and select build/workbench.sql. The script contains projected data and SQL. It never drops a database.
3. Choose **File > Run SQL Script**. Select the standalone file and stop on errors. Do not run the numbered files in addition to the loader. The loader already contains files 01–05 plus the inserts. If the runner requests a default schema, select any accessible schema on this local server. The script issues CREATE DATABASE and USE before creating tables. If creation fails, stop and choose a new name.
4. Refresh Schemas, double-click the new schema, then open **sql/06_explore.sql**. Run one statement at a time with Ctrl+Enter. Check v_summary and v_quality first. Every error row must have zero exceptions. CALL state_monthly('SP') returns the monthly series for São Paulo.
5. Compare the two EXPLAIN plans for the same region and date range. Look at key, type and rows. The second query can use ix_fact_region. No speedup is assumed.

If the server reports an existing object, stop. A prior partial load can leave tables behind because MySQL DDL commits. Choose a fresh schema for the next build. If CREATE ROUTINE is denied, have the local database owner grant the relevant privilege or explore the views already created. The loader uses batched INSERTs and needs no LOCAL INFILE setting.

### Optional MySQL export and Excel refresh

For a cross-engine comparison, run the Python build first and load that exact generated script into MySQL. Install the connector only for this optional step. Replace the username and schema as appropriate. The password prompt is local. A mismatch stops the export and identifies the report.

```powershell
py -3 -m pip install mysql-connector-python
py -3 mysql_export.py --user root --schema olist_retention_usd
```

The exporter selects the 14 MySQL views, compares them with build/reports.json and writes build/mysql/. It never changes database records. For a non-default local port add `--port 3307`.

On Windows with desktop Excel, close the template and use **one** command below from PowerShell. The script opens the reference workbook read-only, copies the aggregate data, refreshes both PivotTables, checks national totals and saves a timestamped workbook. Allow it to finish before opening the copy.

```powershell
# After the portable run
.\refresh_excel.ps1

# After the optional MySQL export
.\refresh_excel.ps1 -MySql
```

The refresh targets this 19-month study and its existing report shapes. It stops on a different shape to avoid leaving stale cells. The workbook is a snapshot. Excel Refresh All alone updates its PivotTables from Breakdown. To change the underlying data, rerun the pipeline first. If local policy prevents PowerShell scripts, use the supplied workbook and CSVs. The HTML dashboard always rebuilds with Python.

## Repository guide

| Path | Purpose |
|---|---|
| prepare.py | Kaggle ZIP, regular CSV and gzip CSV intake |
| sql/01_schema.sql | Keys, types and study dates |
| sql/02_model.sql | Order facts, buyer journeys and RFM profiles |
| sql/03_analysis.sql | Cohorts, sales growth, service, geography, customer value and repeat definitions |
| sql/04_quality.sql | Reconciliation and coverage |
| sql/05_workbench.sql | Two MySQL stored procedures |
| sql/06_explore.sql | Portfolio queries and index comparison |
| pipeline.py, mysql_export.py | Build, export and reconcile |
| dashboard.html.in | Offline report template |
| refresh_excel.ps1, docs/refresh_map.json | Windows workbook refresh |
| tests/ | Boundary cases, source reconciliation and workbook checks |
| outputs/ | Saved Excel, HTML and CSV reports |

## Verification and publication

The full snapshot was run in SQLite and independently checked in Python. The saved Excel package was inspected for formulas, data, chart and PivotTable totals. A Node test exercises the five HTML views and three selectors using a lightweight DOM substitute. With Node installed, run `node tests/dashboard.cjs` after the full build. The [GitHub Actions checks](https://github.com/AK-Dev70/Olist-Customer-Retention/actions/workflows/checks.yml) passed with a small synthetic dataset on MySQL 8.4. Full-data MySQL execution and Windows desktop Excel refresh still need local verification.

The public project includes aggregate results, code and Excel. The full offline edition keeps the compressed input and standalone MySQL loader under data/. Git ignores those local files, build products and environment files. GitHub Pages publishes the live dashboard from the `docs` folder on `main`. To update the published snapshot after a new build, copy build/Dashboard.html to docs/index.html and outputs/Dashboard.html after checking the results.
