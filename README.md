# Environmental Sensor Network Monitoring System (PostgreSQL ORDBMS)

## Project Overview

This repository contains the implementation of an advanced environmental monitoring network database system built using **PostgreSQL**. The project is developed for the **Advanced Database Concepts** module (ING 4 GL, Academic Year 2026/2027) at the **University of Béjaïa**.

The system monitors 4 Wilayas grouped into 2 geographical zones, collecting environmental metrics from physical monitoring stations equipped with multi-sensor arrays.

### Assigned Project Variant: **Variante B**
* **Geographical Coverage**:
  * **Zone 1**: Wilayas of **Alger** and **Blida** (6 Stations: `AL-01` to `AL-03`, `BL-01` to `BL-03`).
  * **Zone 2**: Wilayas of **Tizi Ouzou** and **Bouira** (6 Stations: `TO-01` to `TO-03`, `BO-01` to `BO-03`).
* **Sensor Infrastructure**: 3 sensors per station:
  1. **Temperature** (`T1`) — Ambient thermal monitoring in °C.
  2. **Air Quality** (`A1`) — Multi-pollutant tracking ($\text{PM}_{2.5}$, $\text{PM}_{10}$, $\text{NO}_2$ in $\mu\text{g/m}^3$).
  3. **Sonomètre / Acoustic Level** (`S1`) — Specific metric for Variante B (noise levels in dB(A)).
* **Temporal Partitioning**: Weekly organization for zone data distribution.
* **XML Data Format**: Namespace-qualified elements (`urn:reseau-capteurs:mesures`, prefix `rs:`).
* **Target XML Report**: Automated summary of threshold breaches per sensor.

---

## Technical Architecture & Design Concepts

The database leverages PostgreSQL Object-Relational (ORDBMS) capabilities to ensure data integrity, auto-protection, and modular spatial/sensor operations directly within the engine:

1. **Composite Types (`CREATE TYPE`)**: Grouping spatial coordinates (`type_position`) and multi-attribute air quality measurements (`type_mesure_air`) into single composite objects.
2. **Native Table Inheritance (`INHERITS`)**: Implementing a generalization hierarchy for sensors, allowing polymorphic querying while keeping specialized sensor types isolated.
3. **Database Auto-Protection**: Enforcing physical domain validity at the schema level using `CHECK` constraints (e.g., non-negative noise levels, realistic thermal bounds).
4. **Trigger-Based Referential Integrity**: Intercepting insertions into measurement tables to validate sensor existence against the inheritance hierarchy prior to storage.
5. **In-Database Business Operations**: Native PL/pgSQL functions for spatial distance calculations, unit conversions, and threshold breach detection.

---

## Completed Milestones (Scripts 01 to 04)

The database schema and business logic layer have been fully constructed in the following ordered SQL scripts:

### `01_schema.sql` — Core Database & Station Directory
* Creates the `reseau` schema.
* Defines the master table `reseau.station` cataloging the 12 monitoring stations across Alger, Blida, Tizi Ouzou, and Bouira.
* Stores physical location using the composite type `reseau.type_position` (latitude, longitude, altitude).

### `02_referentiel.sql` — Sensor Generalization Hierarchy (`INHERITS`)
* Establishes the parent table `reseau.capteur` holding common equipment attributes (`code`, `station_code`, `type_capteur`, `date_mise_service`, `date_retrait`, `etat`).
* Implements child tables via PostgreSQL table inheritance:
  * `reseau.capteur_temperature`
  * `reseau.capteur_air`
  * `reseau.capteur_sonometre` (Variante B specialized sensor)
* Enables unified querying (`SELECT * FROM reseau.capteur`) across all sensor subclasses.

### `03_mesures.sql` — Composite Types, Measurement Storage & Triggers
* Defines composite types:
  * `reseau.type_position`: `(latitude NUMERIC(8,5), longitude NUMERIC(8,5), altitude NUMERIC(6,2))`
  * `reseau.type_mesure_air`: `(pm25 NUMERIC(6,2), pm10 NUMERIC(6,2), no2 NUMERIC(6,2))`
* Constructs measurement tables with physical domain auto-protection constraints:
  * `reseau.mesure_temperature` (`CHECK` bound: -50°C to +60°C)
  * `reseau.mesure_air` (Composite object, `CHECK` bounds: 0 to 1000 µg/m³)
  * `reseau.mesure_sonometre` (`CHECK` bound: 0 to 150 dB(A))
* Implements the trigger function `reseau.fn_verifier_capteur_existant()` and attaches triggers (`trg_valider_capteur_*`) to prevent insertions of measurements referencing non-existent sensors.

### `04_fonctions.sql` — In-Database Business Operations
* **Spatial Distance (`reseau.fn_distance_km`)**: Calculates the Haversine distance in kilometers between two `type_position` objects.
* **Temperature Conversion (`reseau.fn_convertir_temperature`)**: Converts Celsius values to Fahrenheit (°F) or Kelvin (K).
* **Threshold Testing (`reseau.fn_tester_depassement_seuil`)**: Evaluates measured values against minimum or maximum safety boundaries.

---

## Remaining Roadmap & Next Steps

The next phases of the project will focus on loading reference data, processing daily XML streams, generating XML reports, and distributing the database across regional nodes.

| Phase | Script File | Objective / Requirements |
| :--- | :--- | :--- |
| **Phase 5** | `05_referentiel_data.sql` | **Reference Data Populating**: Insert the 12 stations, 36 sensors, and safety thresholds from `stations_B.csv`, `capteurs_B.csv`, and `seuils_B.csv`. |
| **Phase 6** | `06_integration_xml.sql` | **XML Processing & Quality Control (Étape 3.2)**: 100% SQL ingestion (`XMLTABLE`) of `lots_B.xml` with namespace `urn:reseau-capteurs:mesures`. Handle 5 anomaly types (impossible values, missing timestamps, unknown sensors, malformed data, duplicates) with **Zero Data Loss** by isolating bad rows in `reseau.mesure_isolee`. |
| **Phase 7** | `07_rapports_xml.sql` | **SQL XML Reporting (Étape 3.2)**: Generate automated XML reports summarizing threshold breaches per sensor using SQL XML functions (`XMLELEMENT`, `XMLAGG`). |
| **Phase 8** | `08_distribution.sql` | **Distributed 3-Database System (Étape 3.3)**: Split architecture into `centre`, `zone1`, and `zone2` databases. Implement weekly temporal partitioning, central transparent routing, and reference synchronization. |
| **Final** | `Report & Defense` | Prepare the 10-page technical report and demonstration script suite. |

---

## Getting Started & Execution Order

To execute the project SQL scripts in pgAdmin or psql, run them sequentially in numerical order:

```bash
# Execution order in PostgreSQL
psql -d postgres -f 01_schema.sql
psql -d postgres -f 02_referentiel.sql
psql -d postgres -f 03_mesures.sql
psql -d postgres -f 04_fonctions.sql
psql -d postgres -f 05_referentiel_data.sql # Next step
```
