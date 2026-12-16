CREATE SCHEMA IF NOT EXISTS reseau;
SET search_path TO reseau, public;

-- ==========================================
-- 0. NETTOYAGE COMPLET (VUES, TABLES DISTANTES, TABLES LOCALES)
-- ==========================================
DROP VIEW IF EXISTS reseau.mesure CASCADE;
DROP VIEW IF EXISTS reseau.mesure_temperature CASCADE;
DROP VIEW IF EXISTS reseau.mesure_sonometre CASCADE;
DROP VIEW IF EXISTS reseau.mesure_isolee CASCADE;

DROP FOREIGN TABLE IF EXISTS reseau.ft_mesure_temp_z1 CASCADE;
DROP FOREIGN TABLE IF EXISTS reseau.ft_mesure_temp_z2 CASCADE;
DROP FOREIGN TABLE IF EXISTS reseau.ft_mesure_sono_z1 CASCADE;
DROP FOREIGN TABLE IF EXISTS reseau.ft_mesure_sono_z2 CASCADE;
DROP FOREIGN TABLE IF EXISTS reseau.ft_mesure_isolee_z1 CASCADE;
DROP FOREIGN TABLE IF EXISTS reseau.ft_mesure_isolee_z2 CASCADE;

DROP TABLE IF EXISTS reseau.capteur CASCADE;
DROP TABLE IF EXISTS reseau.station CASCADE;
DROP TABLE IF EXISTS reseau.seuil CASCADE;

-- ==========================================
-- 1. TYPES COMPOSITES & DOMAINES
-- ==========================================
DO $$ BEGIN
    CREATE TYPE reseau.position_station AS (
        latitude NUMERIC(8,5),
        longitude NUMERIC(8,5),
        altitude NUMERIC(6,2)
    );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE TYPE reseau.qualite_air AS (
        pm25 NUMERIC(5,2),
        pm10 NUMERIC(5,2),
        no2 NUMERIC(5,2)
    );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ==========================================
-- 2. CRÉATION DES TABLES DU RÉFÉRENTIEL
-- ==========================================
CREATE TABLE reseau.station (
    code VARCHAR(20) PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    wilaya VARCHAR(50) NOT NULL,
    zone INT NOT NULL CHECK (zone IN (1, 2)),
    coordonnees reseau.position_station NOT NULL
);

CREATE TABLE reseau.capteur (
    code VARCHAR(20) PRIMARY KEY,
    station_code VARCHAR(20) REFERENCES reseau.station(code),
    type_capteur VARCHAR(20) NOT NULL,
    date_mise_service DATE NOT NULL,
    date_retrait DATE,
    etat VARCHAR(20) DEFAULT 'actif'
);

CREATE TABLE reseau.seuil (
    type_capteur VARCHAR(20) NOT NULL,
    grandeur VARCHAR(20) NOT NULL,
    borne VARCHAR(10) NOT NULL,
    valeur NUMERIC(8,2) NOT NULL,
    unite VARCHAR(20) NOT NULL
);

-- ==========================================
-- 3. IMPORTATION PAR COPY DE TOUS LES CSV
-- ==========================================

-- A. Import des Stations (Zone 1 + Zone 2)
CREATE TEMP TABLE temp_stations_centre (
    code VARCHAR(20),
    nom VARCHAR(100),
    wilaya VARCHAR(50),
    zone INT,
    latitude NUMERIC(8,5),
    longitude NUMERIC(8,5),
    altitude_m NUMERIC(6,2)
);

COPY temp_stations_centre
FROM 'C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/stations_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

INSERT INTO reseau.station (code, nom, wilaya, zone, coordonnees)
SELECT
    code,
    nom,
    wilaya,
    zone,
    ROW(latitude, longitude, altitude_m)::reseau.position_station
FROM temp_stations_centre;

DROP TABLE temp_stations_centre;

-- B. Import des Capteurs
CREATE TEMP TABLE temp_capteurs_centre (
    code VARCHAR(20),
    station VARCHAR(20),
    type VARCHAR(20),
    mise_en_service DATE,
    date_retrait DATE,
    etat VARCHAR(20)
);

COPY temp_capteurs_centre
FROM 'C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/capteurs_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

INSERT INTO reseau.capteur (code, station_code, type_capteur, date_mise_service, date_retrait, etat)
SELECT code, station, type, mise_en_service, date_retrait, etat
FROM temp_capteurs_centre;

DROP TABLE temp_capteurs_centre;

-- C. Import des Seuils
COPY reseau.seuil (type_capteur, grandeur, borne, valeur, unite)
FROM 'C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/seuils_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- ==========================================
-- 4. CONFIGURATION FDW (SERVEURS & MAPPINGS)
-- ==========================================
CREATE EXTENSION IF NOT EXISTS postgres_fdw;

DO $$ BEGIN
    CREATE SERVER serveur_zone1 FOREIGN DATA WRAPPER postgres_fdw
        OPTIONS (host 'localhost', dbname 'zone1', port '5432');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE SERVER serveur_zone2 FOREIGN DATA WRAPPER postgres_fdw
        OPTIONS (host 'localhost', dbname 'zone2', port '5432');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE USER MAPPING FOR postgres SERVER serveur_zone1
        OPTIONS (user 'postgres', password 'postgres');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
    CREATE USER MAPPING FOR postgres SERVER serveur_zone2
        OPTIONS (user 'postgres', password 'postgres');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ==========================================
-- 5. TABLES DISTANTES & VUES UNIFIÉES
-- ==========================================

-- Températures distantes
CREATE FOREIGN TABLE reseau.ft_mesure_temp_z1 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur NUMERIC(5,2)
) SERVER serveur_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure_temperature');

CREATE FOREIGN TABLE reseau.ft_mesure_temp_z2 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur NUMERIC(5,2)
) SERVER serveur_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure_temperature');

-- Sonomètres distants (Bruit)
CREATE FOREIGN TABLE reseau.ft_mesure_sono_z1 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    niveau NUMERIC(5,2)
) SERVER serveur_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure_sonometre');

CREATE FOREIGN TABLE reseau.ft_mesure_sono_z2 (
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    niveau NUMERIC(5,2)
) SERVER serveur_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure_sonometre');

-- Rejets distants
CREATE FOREIGN TABLE reseau.ft_mesure_isolee_z1 (
    lot VARCHAR(100),
    capteur_code VARCHAR(20),
    instant_brut VARCHAR(50),
    brut TEXT,
    motif TEXT
) SERVER serveur_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure_isolee');

CREATE FOREIGN TABLE reseau.ft_mesure_isolee_z2 (
    lot VARCHAR(100),
    capteur_code VARCHAR(20),
    instant_brut VARCHAR(50),
    brut TEXT,
    motif TEXT
) SERVER serveur_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure_isolee');

-- Vues unifiées centrales
CREATE VIEW reseau.mesure_temperature AS
    SELECT 1 AS zone, capteur_code, instant, valeur FROM reseau.ft_mesure_temp_z1
    UNION ALL
    SELECT 2 AS zone, capteur_code, instant, valeur FROM reseau.ft_mesure_temp_z2;

CREATE VIEW reseau.mesure_sonometre AS
    SELECT 1 AS zone, capteur_code, instant, niveau FROM reseau.ft_mesure_sono_z1
    UNION ALL
    SELECT 2 AS zone, capteur_code, instant, niveau FROM reseau.ft_mesure_sono_z2;

CREATE VIEW reseau.mesure_isolee AS
    SELECT * FROM reseau.ft_mesure_isolee_z1
    UNION ALL
    SELECT * FROM reseau.ft_mesure_isolee_z2;

-- Vue générale 'mesure' conforme au sujet
CREATE VIEW reseau.mesure AS
    SELECT 1 AS zone, capteur_code AS capteur, instant, valeur AS temperature, NULL::numeric AS bruit
    FROM reseau.ft_mesure_temp_z1
    UNION ALL
    SELECT 2 AS zone, capteur_code AS capteur, instant, valeur AS temperature, NULL::numeric AS bruit
    FROM reseau.ft_mesure_temp_z2
    UNION ALL
    SELECT 1 AS zone, capteur_code AS capteur, instant, NULL::numeric AS temperature, niveau AS bruit
    FROM reseau.ft_mesure_sono_z1
    UNION ALL
    SELECT 2 AS zone, capteur_code AS capteur, instant, NULL::numeric AS temperature, niveau AS bruit
    FROM reseau.ft_mesure_sono_z2;

SET search_path TO reseau, public;

-- 1. Mettre à jour le mot de passe pour le serveur zone1
ALTER USER MAPPING FOR postgres SERVER serveur_zone1
    OPTIONS (SET password 'mamouni2005');

-- 2. Mettre à jour le mot de passe pour le serveur zone2
ALTER USER MAPPING FOR postgres SERVER serveur_zone2
    OPTIONS (SET password 'mamouni2005');

-- 3. Forcer l'IPv4 (127.0.0.1) pour éviter tout problème de résolution ::1 (IPv6)
ALTER SERVER serveur_zone1 OPTIONS (SET host '127.0.0.1');
ALTER SERVER serveur_zone2 OPTIONS (SET host '127.0.0.1');