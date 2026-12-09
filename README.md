# Montpawn Data Warehouse

Final project for the Business Intelligence course at Universidad Anáhuac México (November 2026), built by a team of 4.

An end-to-end business intelligence solution for Montpawn, a case company that buys and sells second-hand products: from raw source files to a data warehouse in Oracle, KPI dashboards and analytical queries.

## What it does

- Loads **331,961 acquisition records** and **91,607 sales records** from 4 source files into a staging area.
- Builds a **star schema** with 4 dimensions (time, product, branch and indicator) and one fact table, `H_PRODUCTO`, partitioned by sale period.
- Cleans and corrects the data during the load, flagging pricing anomalies in **5.32% of records** (17,656).
- Validates the load with ETL tests and referential-integrity checks.
- Speeds up queries with a materialized view and bitmap indexes, and compares execution plans.
- Answers the company's business questions with SQL, including analytic (window) functions.
- Tracks 2 KPIs against their targets in an Oracle APEX dashboard and a Tableau visualization.

## Results

| KPI | Value | Target | Status |
|---|---|---|---|
| Average days of inventory | 24.12 | Under 30 days | Met |
| Profit margin | 37.14% | Over 35% | Met |

## Repository contents

| Folder | Contents |
|---|---|
| `sql/` | 12 Oracle scripts, numbered in execution order |
| `kpi/` | KPI results, overall and by month |
| `tableau/` | Tableau workbook and its input file (profit by state) |

### SQL scripts

| Script | Purpose |
|---|---|
| `01_stage.sql` | Staging area check |
| `02_dimensiones.sql` | Creates and loads the dimensions, with cleaning and transformation |
| `03_hecho.sql` | Creates the partitioned fact table and loads it |
| `04_validaciones.sql` | ETL tests and referential integrity |
| `05_metadatos.sql` | Technical metadata in the data dictionary |
| `06_implementacion.sql` | Materialized view, bitmap indexes and execution plans |
| `07_explotacion.sql` | Answers to the business questions |
| `08_sql_analitico.sql` | Additional queries with analytic SQL |
| `09_apex_vistas.sql` | Views behind the APEX application and KPI dashboard |
| `10_export_tableau.sql` | Query that produces the Tableau input file |
| `11_consultas_extra.sql` | Extra queries by region and level, and more analytic SQL |
| `12_evidencia.sql` | Queries that back the figures cited in the report |

Script comments are in Spanish.

## Tools

Oracle Database (26ai Free), SQL, Oracle SQL Developer, Oracle APEX, Tableau, DataCleaner.

## Live dashboard, report and video

- **Live dashboard (Oracle APEX, public access):** https://gf4f2d53e20dadb-ingodylar.adb.us-phoenix-1.oraclecloudapps.com/ords/r/montpawn_rg/montpawn-dashboard-bi/home
- **Full report (128 pages) and demo video:** not included in this repository because they contain the team members' personal information. Available on request.

## Notes

The source data files belong to the course case and are not included, so the scripts cannot be run as-is without them.
