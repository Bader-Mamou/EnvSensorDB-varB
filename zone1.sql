/* =================================================================
   BLOC 2 : CONFIGURATION DU NŒUD RÉGIONAL ZONE 1
   ================================================================= */

CREATE SCHEMA IF NOT EXISTS reseau;

-- Types composés requis localement
CREATE TYPE reseau.position_station AS (
    latitude NUMERIC(8,5),
    longitude NUMERIC(8,5),
    altitude NUMERIC(6,2)
);

CREATE TYPE reseau.type_mesure_air AS (
    pm25 NUMERIC(6,2),
    pm10 NUMERIC(6,2),
    no2 NUMERIC(6,2)
);

-- Tables de référence locales (copie synchronisée)
CREATE TABLE reseau.station (
    code VARCHAR(20) PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    wilaya VARCHAR(50) NOT NULL,
    zone INT CHECK (zone = 1),
    position reseau.position_station NOT NULL
);

CREATE TABLE reseau.capteur (
    code VARCHAR(20) PRIMARY KEY,
    station_code VARCHAR(20) REFERENCES reseau.station(code),
    type_capteur VARCHAR(30) NOT NULL,
    date_mise_service DATE NOT NULL,
    date_retrait DATE,
    etat VARCHAR(20) DEFAULT 'actif'
);

-- Tables de Mesures Partitionnées par Semaine (Variante B)
CREATE TABLE reseau.mesure_temperature (
    capteur_code VARCHAR(20) NOT NULL,
    instant TIMESTAMP NOT NULL,
    valeur NUMERIC(5,2) CHECK (valeur BETWEEN -50.0 AND 60.0),
    PRIMARY KEY (capteur_code, instant)
) PARTITION BY RANGE (instant);

CREATE TABLE reseau.mesure_air (
    capteur_code VARCHAR(20) NOT NULL,
    instant TIMESTAMP NOT NULL,
    valeur reseau.type_mesure_air NOT NULL,
    PRIMARY KEY (capteur_code, instant)
) PARTITION BY RANGE (instant);

CREATE TABLE reseau.mesure_sonometre (
    capteur_code VARCHAR(20) NOT NULL,
    instant TIMESTAMP NOT NULL,
    bruit NUMERIC(5,2) CHECK (bruit BETWEEN 0.0 AND 150.0),
    PRIMARY KEY (capteur_code, instant)
) PARTITION BY RANGE (instant);

-- Création des partitions hebdomadaires pour le T1 2026 (Exemple S01 à S02)
CREATE TABLE reseau.mesure_temp_z1_2026_w01 PARTITION OF reseau.mesure_temperature
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-01-08 00:00:00');
CREATE TABLE reseau.mesure_temp_z1_2026_w02 PARTITION OF reseau.mesure_temperature
    FOR VALUES FROM ('2026-01-08 00:00:00') TO ('2026-01-15 00:00:00');

CREATE TABLE reseau.mesure_air_z1_2026_w01 PARTITION OF reseau.mesure_air
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-01-08 00:00:00');
CREATE TABLE reseau.mesure_air_z1_2026_w02 PARTITION OF reseau.mesure_air
    FOR VALUES FROM ('2026-01-08 00:00:00') TO ('2026-01-15 00:00:00');

CREATE TABLE reseau.mesure_sono_z1_2026_w01 PARTITION OF reseau.mesure_sonometre
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-01-08 00:00:00');
CREATE TABLE reseau.mesure_sono_z1_2026_w02 PARTITION OF reseau.mesure_sonometre
    FOR VALUES FROM ('2026-01-08 00:00:00') TO ('2026-01-15 00:00:00');