/* =================================================================
   SCRIPT 05 (REVISÉ) : Importation Automatique des Fichiers CSV
   ================================================================= */

-- -----------------------------------------------------------------
-- ÉTAPE A : Importation des Stations (stations_B.csv)
-- -----------------------------------------------------------------
CREATE TEMP TABLE temp_station (
    code VARCHAR(20),
    nom VARCHAR(100),
    wilaya VARCHAR(50),
    zone INT,
    latitude NUMERIC(8,5),
    longitude NUMERIC(8,5),
    altitude_m INT
);

-- Option A : Commande COPY 
COPY temp_station
FROM 'C:\Users\bader\Desktop\Cabdd\projet\donnees_variante_B/stations_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Transformation des colonnes plates vers le Type Composé (position_station)
INSERT INTO reseau.station (code, nom, wilaya, zone, position)
SELECT
    code,
    nom,
    wilaya,
    zone,
    ROW(latitude, longitude, altitude_m)::reseau.position_station
FROM temp_station;

DROP TABLE temp_station;

-- -----------------------------------------------------------------
-- ÉTAPE B : Importation des Capteurs (capteurs_B.csv)
-- -----------------------------------------------------------------
CREATE TEMP TABLE temp_capteur (
    code VARCHAR(20),
    station VARCHAR(20),
    type VARCHAR(30),
    mise_en_service DATE,
    date_retrait DATE,
    etat VARCHAR(20)
);

COPY temp_capteur
FROM 'C:\Users\bader\Desktop\Cabdd\projet\donnees_variante_B/capteurs_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Transformation & Dispatch vers la hiérarchie d'héritage (INHERITS)
INSERT INTO reseau.capteur_temperature (code, station_code, type_capteur, date_mise_service, date_retrait, etat)
SELECT code, station, type, mise_en_service, date_retrait, etat
FROM temp_capteur
WHERE type = 'temperature';

INSERT INTO reseau.capteur_air (code, station_code, type_capteur, date_mise_service, date_retrait, etat)
SELECT code, station, type, mise_en_service, date_retrait, etat
FROM temp_capteur
WHERE type = 'air';

INSERT INTO reseau.capteur_sonometre (code, station_code, type_capteur, date_mise_service, date_retrait, etat)
SELECT code, station, type, mise_en_service, date_retrait, etat
FROM temp_capteur
WHERE type = 'bruit';

DROP TABLE temp_capteur;

-- -----------------------------------------------------------------
-- ÉTAPE C : Importation des Seuils (seuils_B.csv)
-- -----------------------------------------------------------------
CREATE TEMP TABLE temp_seuil (
    type VARCHAR(30),
    grandeur VARCHAR(30),
    borne VARCHAR(10),
    valeur NUMERIC(6,2),
    unite VARCHAR(20)
);

COPY temp_seuil
FROM 'C:\Users\bader\Desktop\Cabdd\projet\donnees_variante_B/seuils_B.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

INSERT INTO reseau.seuil (type_capteur, grandeur, borne, valeur, unite)
SELECT type, grandeur, borne, valeur, unite
FROM temp_seuil;

DROP TABLE temp_seuil;