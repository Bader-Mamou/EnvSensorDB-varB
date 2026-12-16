/* =================================================================
   BLOC 3 : CONFIGURATION DU NŒUD RÉGIONAL ZONE 2
   ================================================================= */

CREATE SCHEMA IF NOT EXISTS reseau;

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

CREATE TABLE reseau.station (
    code VARCHAR(20) PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    wilaya VARCHAR(50) NOT NULL,
    zone INT CHECK (zone = 2),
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

-- Partitions hebdomadaires Zone 2
CREATE TABLE reseau.mesure_temp_z2_2026_w01 PARTITION OF reseau.mesure_temperature
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-01-08 00:00:00');
CREATE TABLE reseau.mesure_air_z2_2026_w01 PARTITION OF reseau.mesure_air
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-01-08 00:00:00');
CREATE TABLE reseau.mesure_sono_z2_2026_w01 PARTITION OF reseau.mesure_sonometre
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-01-08 00:00:00');



CALL reseau.sp_charger_lot_xml(
    pg_read_file('C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/lots_B.xml')::xml,
    'lots_B.xml'
);


TRUNCATE TABLE reseau.mesure_isolee;





SET search_path TO reseau, public;

-- A. IMPORT DES STATIONS (Zone 2 uniquement)
CREATE TEMP TABLE temp_stations (
    code VARCHAR(20),
    nom VARCHAR(100),
    wilaya VARCHAR(50),
    zone INT,
    latitude NUMERIC(8,5),
    longitude NUMERIC(8,5),
    altitude_m NUMERIC(6,2)
);

COPY temp_stations
FROM 'C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/stations_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

INSERT INTO reseau.station (code, nom, wilaya, zone, position)
SELECT
    code,
    nom,
    wilaya,
    zone,
    ROW(latitude, longitude, altitude_m)::reseau.position_station
FROM temp_stations
WHERE zone = 2
ON CONFLICT (code) DO NOTHING;

DROP TABLE temp_stations;

-- B. IMPORT DES CAPTEURS (Zone 2 uniquement)
CREATE TEMP TABLE temp_capteurs (
    code VARCHAR(20),
    station VARCHAR(20),
    type VARCHAR(20),
    mise_en_service DATE,
    date_retrait DATE,
    etat VARCHAR(20)
);

COPY temp_capteurs
FROM 'C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/capteurs_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

INSERT INTO reseau.capteur (code, station_code, type_capteur, date_mise_service, date_retrait, etat)
SELECT
    c.code,
    c.station,
    c.type,
    c.mise_en_service,
    c.date_retrait,
    c.etat
FROM temp_capteurs c
JOIN reseau.station s ON s.code = c.station
WHERE s.zone = 2
ON CONFLICT (code) DO NOTHING;

DROP TABLE temp_capteurs;






SET search_path TO reseau, public;

-- Création des partitions par défaut (absorbent automatiquement toutes les dates)
CREATE TABLE IF NOT EXISTS reseau.mesure_temp_default
    PARTITION OF reseau.mesure_temperature DEFAULT;

CREATE TABLE IF NOT EXISTS reseau.mesure_air_default
    PARTITION OF reseau.mesure_air DEFAULT;

CREATE TABLE IF NOT EXISTS reseau.mesure_sono_default
    PARTITION OF reseau.mesure_sonometre DEFAULT;