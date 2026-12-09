/* =================================================================
   BLOC 4 : CONFIGURATION DU NŒUD CENTRAL (FDW & Vues Unifiées)
   ================================================================= */

-- 1. Extension FDW pour la communication inter-bases
CREATE EXTENSION IF NOT EXISTS postgres_fdw;
CREATE SCHEMA IF NOT EXISTS reseau;

-- Types composés sur le centre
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

-- Référentiel Maître sur le Centre
CREATE TABLE reseau.station (
    code VARCHAR(20) PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    wilaya VARCHAR(50) NOT NULL,
    zone INT CHECK (zone IN (1, 2)),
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

CREATE TABLE reseau.seuil (
    id SERIAL PRIMARY KEY,
    type_capteur VARCHAR(30) NOT NULL,
    grandeur VARCHAR(30) NOT NULL,
    borne VARCHAR(10) CHECK (borne IN ('min', 'max')),
    valeur NUMERIC(6,2) NOT NULL,
    unite VARCHAR(20) NOT NULL
);

-- 2. Configuration des serveurs distants FDW (Zone 1 et Zone 2)
CREATE SERVER server_zone1 FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host 'localhost', dbname 'zone1', port '5432');
CREATE SERVER server_zone2 FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host 'localhost', dbname 'zone2', port '5432');

-- Remplacez 'postgres' par votre vrai mot de passe PostgreSQL si différent
CREATE USER MAPPING FOR CURRENT_USER SERVER server_zone1
    OPTIONS (user 'postgres', password 'postgres');
CREATE USER MAPPING FOR CURRENT_USER SERVER server_zone2
    OPTIONS (user 'postgres', password 'postgres');

-- 3. Importation / Déclaration des Tables Distantes (Foreign Tables)
CREATE FOREIGN TABLE reseau.ft_mesure_temp_z1 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur NUMERIC(5,2)
) SERVER server_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure_temperature');

CREATE FOREIGN TABLE reseau.ft_mesure_temp_z2 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur NUMERIC(5,2)
) SERVER server_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure_temperature');

CREATE FOREIGN TABLE reseau.ft_mesure_air_z1 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur reseau.type_mesure_air
) SERVER server_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure_air');

CREATE FOREIGN TABLE reseau.ft_mesure_air_z2 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur reseau.type_mesure_air
) SERVER server_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure_air');

CREATE FOREIGN TABLE reseau.ft_mesure_sono_z1 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    bruit NUMERIC(5,2)
) SERVER server_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure_sonometre');

CREATE FOREIGN TABLE reseau.ft_mesure_sono_z2 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    bruit NUMERIC(5,2)
) SERVER server_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure_sonometre');

-- 4. Vues Unifiées Transparentes pour le Centre
CREATE VIEW reseau.mesure_temperature AS
    SELECT * FROM reseau.ft_mesure_temp_z1
    UNION ALL
    SELECT * FROM reseau.ft_mesure_temp_z2;

CREATE VIEW reseau.mesure_air AS
    SELECT * FROM reseau.ft_mesure_air_z1
    UNION ALL
    SELECT * FROM reseau.ft_mesure_air_z2;

CREATE VIEW reseau.mesure_sonometre AS
    SELECT * FROM reseau.ft_mesure_sono_z1
    UNION ALL
    SELECT * FROM reseau.ft_mesure_sono_z2;