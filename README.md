# Environmental Sensor Network Monitoring System (PostgreSQL ORDBMS)

## Project Overview

This repository contains the implementation of an advanced environmental monitoring network database system built using **PostgreSQL**. The project is developed for the **Advanced Database Concepts** module (ING 4 GL, Academic Year 2026/2027) at the **University of Béjaïa**.

The system monitors 4 Wilayas grouped into 2 geographical zones, collecting environmental metrics from physical monitoring stations equipped with multi-sensor arrays.

### Assigned Project Variant: **Variante B**
* **Geographical Coverage**:
  * **Zone 1**: Wilayas of **Alger** and **Blida** (6 Stations: `AL-01` to `AL-03`, `BL-01` to `BL-03`).
  * **Zone 2**: Wilayas of **Tizi Ouzou** and **Bouira** (6 Stations: `TO-01` to `TO-03`, `BO-01` to `BO-03`).
* **Sensor Infrastructure**: 3 sensors per station (36 sensors total across 12 stations):
  1. **Temperature** (`T1`) — Ambient thermal monitoring in °C.
  2. **Air Quality** (`A1`) — Multi-pollutant tracking ($\text{PM}_{2.5}$, $\text{PM}_{10}$, $\text{NO}_2$ in $\mu\text{g/m}^3$).
  3. **Sonomètre / Acoustic Level** (`S1`) — Specific metric for Variante B (noise levels in dB(A)).
* **Temporal Partitioning**: Weekly organization for zone data distribution.
* **XML Data Format**: Namespace-qualified elements (`urn:reseau-capteurs:mesures`, prefix `rs:`).
* **Target XML Report**: Automated summary of threshold breaches per sensor.

---

## Technical Architecture & Design Concepts

The database leverages PostgreSQL Object-Relational (ORDBMS) capabilities to ensure data integrity, auto-protection, and modular spatial/sensor operations directly within the engine:

1. **Composite Types (`CREATE TYPE`)**: Grouping spatial coordinates (`position_station`) and multi-attribute air quality measurements (`type_mesure_air`) into single composite objects.
2. **Native Table Inheritance (`INHERITS`)**: Implementing a generalization hierarchy for sensors (`capteur` parent table, inherited by `capteur_temperature`, `capteur_air`, `capteur_sonometre`), allowing polymorphic querying while keeping specialized sensor types isolated.
3. **Database Auto-Protection**: Enforcing physical domain validity at the schema level using `CHECK` constraints (e.g., non-negative noise levels, realistic thermal bounds, pollutant concentrations).
4. **Trigger-Based Referential Integrity**: Intercepting insertions into measurement tables to validate sensor existence against the inheritance hierarchy prior to storage.
5. **In-Database Business Operations**: Native PL/pgSQL functions for spatial distance calculations (Haversine), unit conversions, automated XML batch processing (`sp_charger_lot_xml`), and XML threshold breach reporting (`fn_generer_rapport_depassements`).
6. **Zero Data Loss Ingestion Pipeline**: Quarantining unparseable, out-of-bounds, unindexed, or duplicate readings in `mesure_isolee` with explicit error motifs.

---

## Completed Milestones (Scripts 01 to 07)

The database schema, business logic, CSV referential ingestion, XML batch ingestion engine, and XML reporting functions have been fully constructed and validated in PostgreSQL:

### `01_schema.sql` — Core Database & Station Directory
* Creates the `reseau` schema.
* Defines the master table `reseau.station` cataloging the 12 monitoring stations across Alger, Blida, Tizi Ouzou, and Bouira.
* Stores physical location using the composite type `reseau.position_station` (latitude, longitude, altitude).

### `02_referentiel.sql` — Sensor Generalization Hierarchy (`INHERITS`)
* Establishes the parent table `reseau.capteur` holding common equipment attributes (`code`, `station_code`, `type_capteur`, `date_mise_service`, `date_retrait`, `etat`).
* Implements child tables via PostgreSQL table inheritance:
  * `reseau.capteur_temperature`
  * `reseau.capteur_air`
  * `reseau.capteur_sonometre` (Variante B specialized sensor)
* Enables unified querying (`SELECT * FROM reseau.capteur`) across all sensor subclasses.

### `03_mesures.sql` — Composite Types, Measurement Storage & Triggers
* Defines composite types:
  * `reseau.position_station`: `(latitude NUMERIC(8,5), longitude NUMERIC(8,5), altitude NUMERIC(6,2))`
  * `reseau.type_mesure_air`: `(pm25 NUMERIC(6,2), pm10 NUMERIC(6,2), no2 NUMERIC(6,2))`
* Constructs measurement tables with physical domain auto-protection constraints:
  * `reseau.mesure_temperature` (`CHECK` bound: -50°C to +60°C)
  * `reseau.mesure_air` (Composite object, `CHECK` bounds: 0 to 1000 µg/m³)
  * `reseau.mesure_sonometre` (`CHECK` bound: 0 to 150 dB(A))
* Implements the trigger function `reseau.fn_verifier_capteur_existant()` and attaches triggers (`trg_valider_capteur_*`) to prevent insertions of measurements referencing non-existent sensors.

### `04_fonctions.sql` — In-Database Business Operations
* **Spatial Distance (`reseau.fn_distance_km`)**: Calculates the Haversine distance in kilometers between two `position_station` objects.
* **Temperature Conversion (`reseau.fn_convertir_temperature`)**: Converts Celsius values to Fahrenheit (°F) or Kelvin (K).
* **Threshold Testing (`reseau.fn_tester_depassement_seuil`)**: Evaluates measured values against minimum or maximum safety boundaries.

### `05_import_csv.sql` — Automated CSV Reference Data Ingestion
* **Automated Staging & Ingestion**: Ingests raw CSV files (`stations_B.csv`, `capteurs_B.csv`, `seuils_B.csv`) into temporary staging tables (`CREATE TEMP TABLE`) using PostgreSQL `COPY` / GUI Import.
* **ORDBMS Data Transformation**: Uses SQL `INSERT INTO ... SELECT` queries to construct composite types (`ROW(lat, lon, alt)::position_station`) and dispatch sensors into their respective inherited child tables (`capteur_temperature`, `capteur_air`, `capteur_sonometre`).
* **Constraint Synchronization**: Updated `capteur_type_capteur_check` to accept both `'bruit'` and `'sonometre'`.
* **Ingested Totals**: 12 stations, 36 sensors (12 temperature, 12 air quality, 12 sonometer), and 6 regulatory threshold limits.

### `06_integration_xml.sql` — XML Data Stream Processing & Zero-Loss Pipeline (Étape 3.2)
* **Raw Audit Archiving**: Creates `reseau.lot_xml` to back up complete, unedited XML payloads (`lots_B.xml`).
* **Quarantine Table (`reseau.mesure_isolee`)**: Implements the **Zero Data Loss** rule by storing rejected records with detailed error motifs (`motif_rejet`).
* **XML Ingestion Procedure (`reseau.sp_charger_lot_xml`)**:
  * Parses XML elements via `XMLTABLE` with namespace `urn:reseau-capteurs:mesures` (`rs:` prefix).
  * Safely converts empty XML string tags (`""`) to `NULL` via `NULLIF(TRIM(...), '')` to prevent numeric syntax exceptions.
  * Filters measurements across 3 quality gates: timestamp presence, sensor existence in referential table, and physical domain boundaries.
  * Captures duplicate timestamps gracefully with `EXCEPTION WHEN unique_violation THEN`.
* **Batch Import Results (`lots_B.xml`)**:
  * **33,363 Valid Measurements Integrated**: 11,295 temperature, 11,151 air quality, and 10,917 sound level measurements.
  * **611 Isolated Anomalies**: Quarantined with error logs (out-of-bounds readings, missing timestamps, duplicate records, unindexed sensors).

### `07_rapport_xml.sql` — Automated SQL XML Breach Reporting (Étape 3.2)
* **PL/pgSQL XML Generator (`reseau.fn_generer_rapport_depassements`)**: Accepts a date range (`p_date_debut`, `p_date_fin`) and returns a fully structured XML document (`version 1.0`, `standalone="yes"`).
* **Multi-Metric Evaluation**: Evaluates 5 metric categories:
  1. Temperature breaches (Min < 0°C, Max > 35°C).
  2. Air Quality $\text{PM}_{2.5}$ breaches (> 25 µg/m³).
  3. Air Quality $\text{PM}_{10}$ breaches (> 50 µg/m³).
  4. Air Quality $\text{NO}_2$ breaches (> 100 µg/m³).
  5. Acoustic Noise level breaches (> 70 dB(A)).
* **Complete Sensor Inclusion**: Uses `LEFT JOIN` and SQL XML aggregators (`xmlroot`, `xmlelement`, `xmlagg`) so that compliant sensors with 0 breaches are included in the report.

---

## Remaining Roadmap & Next Steps

With reference data, batch XML ingestion, and XML reporting successfully completed, the final database design phase is focused on regional distribution and central aggregation.

| Phase | Script File | Status | Objective / Requirements |
| :--- | :--- | :---: | :--- |
| **Phase 1** | `01_schema.sql` | **[x] Done** | Core `reseau` schema and station directory with `position_station` composite type. |
| **Phase 2** | `02_referentiel.sql` | **[x] Done** | Sensor generalization hierarchy using PostgreSQL table inheritance (`INHERITS`). |
| **Phase 3** | `03_mesures.sql` | **[x] Done** | Measurement tables, composite type `type_mesure_air`, domain `CHECK` bounds, and triggers. |
| **Phase 4** | `04_fonctions.sql` | **[x] Done** | Haversine spatial distance, unit conversion, and threshold testing functions. |
| **Phase 5** | `05_import_csv.sql` | **[x] Done** | Automated CSV staging and ORDBMS transformation for stations, capteurs, and seuils. |
| **Phase 6** | `06_integration_xml.sql` | **[x] Done** | 100% SQL XML batch ingestion procedure (`sp_charger_lot_xml`) with Zero Data Loss quarantine. |
| **Phase 7** | `07_rapport_xml.sql` | **[x] Done** | Automated XML threshold breach report generation function (`fn_generer_rapport_depassements`). |
| **Phase 8** | `08_distribution.sql` | **[ ] Next** | **Distributed 3-Database Architecture (Étape 3.3)**: Partition database into `centre`, `zone1`, and `zone2` nodes using Foreign Data Wrappers (`postgres_fdw`), weekly temporal partitioning, and central transparent routing. |
| **Final** | `Report & Defense` | **[ ] Pending** | Prepare technical report (10 pages max) and presentation slide deck/defense script. |

---

## Execution Order

To re-create or execute the full project pipeline in pgAdmin or `psql`:

```sql
-- 1. Schema & Station setup
\i 01_schema.sql

-- 2. Sensor inheritance hierarchy
\i 02_referentiel.sql

-- 3. Measurement tables & validation triggers
\i 03_mesures.sql

-- 4. In-database utility functions
\i 04_fonctions.sql

-- 5. Automated CSV reference data import
\i 05_import_csv.sql

-- 6. XML ingestion procedure & execution on lots_B.xml
\i 06_integration_xml.sql
CALL reseau.sp_charger_lot_xml(pg_read_file('/path/to/lots_B.xml')::xml, 'lots_B.xml');

-- 7. Generate XML threshold breach report
\i 07_rapport_xml.sql
SELECT reseau.fn_generer_rapport_depassements('2026-01-01 00:00:00', '2026-04-30 23:59:59');

-- 8. Next step: Distributed FDW Architecture
-- \i 08_distribution.sql
```
