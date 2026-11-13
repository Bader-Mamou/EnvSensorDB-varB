

-- ==========================================
-- MINI-PROJET : RESEAU DE CAPTEURS
-- VARIANTE B : SONOMETRE
-- Script 01 : Schema and Stations
-- ==========================================

-- 1. Create project schema
CREATE SCHEMA IF NOT EXISTS reseau;

-- 2. Create a composite type for station position
DO $$
BEGIN
    CREATE TYPE reseau.position_station AS (
        latitude  NUMERIC(9,6),
        longitude NUMERIC(9,6),
        altitude  NUMERIC(8,2)
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

-- 3. Create the station table
CREATE TABLE IF NOT EXISTS reseau.station (
    code VARCHAR(10) PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    wilaya VARCHAR(50) NOT NULL,

    zone SMALLINT NOT NULL,

    position reseau.position_station NOT NULL,

    -- Valid zones
    CONSTRAINT chk_zone
        CHECK (zone IN (1, 2)),

    -- Variant B: wilaya / zone correspondence
    CONSTRAINT chk_wilaya_zone
        CHECK (
            (wilaya IN ('Alger', 'Blida') AND zone = 1)
            OR
            (wilaya IN ('Tizi Ouzou', 'Bouira') AND zone = 2)
        ),

    -- Geographic validation
    CONSTRAINT chk_latitude
        CHECK (
            (position).latitude BETWEEN -90 AND 90
        ),

    CONSTRAINT chk_longitude
        CHECK (
            (position).longitude BETWEEN -180 AND 180
        ),

    CONSTRAINT chk_coordinates
        CHECK (
            (position).latitude IS NOT NULL
            AND (position).longitude IS NOT NULL
            AND (position).altitude IS NOT NULL
        )
);

-- 4. Verify creation
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'reseau';


-- ================================================================= 
-- SCRIPT 02 : Référentiel des Capteurs avec Héritage PostgreSQL (INHERITS) 
-- Variante B : Température, Qualité de l'Air, Sonomètre 
-- ================================================================= 

-- 2. Table Mère : Capteur (propriétés communes à tous les capteurs) 
CREATE TABLE reseau.capteur ( 
    code VARCHAR(20) PRIMARY KEY, 
    station_code VARCHAR(10) NOT NULL REFERENCES reseau.station(code), 
    type_capteur VARCHAR(20) NOT NULL CHECK (type_capteur IN ('temperature', 'air', 'sonometre')), 
    date_mise_service DATE NOT NULL, 
    date_retrait DATE, 
    etat VARCHAR(20) NOT NULL CHECK (etat IN ('actif', 'inactif', 'en_maintenance')), 
    CONSTRAINT chk_dates_service CHECK (date_retrait IS NULL OR date_retrait >= date_mise_service) 
); 

-- 3. Table Fille 1 : Capteur Température 
CREATE TABLE reseau.capteur_temperature ( 
    -- Hérite des colonnes : code, station_code, type_capteur, date_mise_service, date_retrait, etat 
    CONSTRAINT pk_capteur_temp PRIMARY KEY (code) 
) INHERITS (reseau.capteur); 

-- 4. Table Fille 2 : Capteur Qualité de l'air 
CREATE TABLE reseau.capteur_air ( 
    CONSTRAINT pk_capteur_air PRIMARY KEY (code) 
) INHERITS (reseau.capteur); 

-- 5. Table Fille 3 : Capteur Sonomètre (Spécifique Variante B) 
CREATE TABLE reseau.capteur_sonometre ( 
    CONSTRAINT pk_capteur_sono PRIMARY KEY (code) 
) INHERITS (reseau.capteur);
-- 5. Verify table creation

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'reseau'
ORDER BY table_name;

-------------------------------------
/* ================================================================= 
   SCRIPT 03 : Types composés et Tables de Mesures (Variante B) 
   ================================================================= */ 


/* 2. Création des Types Composés (Objets) */ 

/* Type composé pour la position d'une station (Latitude, Longitude, Altitude) */ 
CREATE TYPE reseau.type_position AS ( 
    latitude NUMERIC(8,5), 
    longitude NUMERIC(8,5), 
    altitude NUMERIC(6,2) 
); 

/* Type composé pour la qualité de l'air (PM2.5, PM10, NO2 en µg/m³) */ 
CREATE TYPE reseau.type_mesure_air AS ( 
    pm25 NUMERIC(6,2), 
    pm10 NUMERIC(6,2), 
    no2 NUMERIC(6,2) 
); 

/* 3. Tables de Mesures avec Auto-Protection (Contraintes CHECK) */ 

/* Table 1 : Mesures de Température (°C) */ 
CREATE TABLE reseau.mesure_temperature ( 
    id BIGSERIAL PRIMARY KEY, 
    capteur_code VARCHAR(20) NOT NULL, 
    instant TIMESTAMP NOT NULL, 
    valeur NUMERIC(5,2) NOT NULL, 
    /* Auto-protection : plage de température physique plausible (-50°C à +60°C) */ 
    CONSTRAINT chk_temp_physique CHECK (valeur BETWEEN -50.0 AND 60.0), 
    CONSTRAINT unq_mesure_temp UNIQUE (capteur_code, instant) 
); 

/* Table 2 : Mesures de Qualité de l'Air (Utilise le TYPE COMPOSÉ type_mesure_air) */ 
CREATE TABLE reseau.mesure_air ( 
    id BIGSERIAL PRIMARY KEY, 
    capteur_code VARCHAR(20) NOT NULL, 
    instant TIMESTAMP NOT NULL, 
    valeur reseau.type_mesure_air NOT NULL, 
    /* Auto-protection : concentrations de polluants non négatives et réalistes */ 
    CONSTRAINT chk_air_pm25 CHECK ((valeur).pm25 >= 0.0 AND (valeur).pm25 <= 1000.0), 
    CONSTRAINT chk_air_pm10 CHECK ((valeur).pm10 >= 0.0 AND (valeur).pm10 <= 1000.0), 
    CONSTRAINT chk_air_no2 CHECK ((valeur).no2 >= 0.0 AND (valeur).no2 <= 1000.0), 
    CONSTRAINT unq_mesure_air UNIQUE (capteur_code, instant) 
); 

/* Table 3 : Mesures Sonomètre (Variante B - Niveau sonore en dB(A)) */ 
CREATE TABLE reseau.mesure_sonometre ( 
    id BIGSERIAL PRIMARY KEY, 
    capteur_code VARCHAR(20) NOT NULL, 
    instant TIMESTAMP NOT NULL, 
    bruit NUMERIC(5,2) NOT NULL, 
    /* Auto-protection : niveau sonore physiquement valide (0 à 150 dB(A)) */ 
    CONSTRAINT chk_bruit_physique CHECK (bruit BETWEEN 0.0 AND 150.0), 
    CONSTRAINT unq_mesure_sono UNIQUE (capteur_code, instant) 
); 
-----------------------------------------------------------------
/* 4. Trigger de Validation d'Intégrité Référentielle sur la Hiérarchie des Capteurs */ 
CREATE OR REPLACE FUNCTION reseau.fn_verifier_capteur_existant() 
RETURNS TRIGGER AS $$ 
BEGIN 
    IF NOT EXISTS (SELECT 1 FROM reseau.capteur WHERE code = NEW.capteur_code) THEN 
        RAISE EXCEPTION 'Erreur d''intégrité : Le capteur % n''existe pas dans le référentiel.', NEW.capteur_code; 
    END IF; 
    RETURN NEW; 
END; 
$$ LANGUAGE plpgsql; 

/* Application du trigger sur chaque table de mesures */ 
CREATE TRIGGER trg_valider_capteur_temp 
    BEFORE INSERT OR UPDATE ON reseau.mesure_temperature 
    FOR EACH ROW 
    EXECUTE FUNCTION reseau.fn_verifier_capteur_existant(); 

CREATE TRIGGER trg_valider_capteur_air 
    BEFORE INSERT OR UPDATE ON reseau.mesure_air 
    FOR EACH ROW 
    EXECUTE FUNCTION reseau.fn_verifier_capteur_existant(); 

CREATE TRIGGER trg_valider_capteur_sono 
    BEFORE INSERT OR UPDATE ON reseau.mesure_sonometre 
    FOR EACH ROW 
    EXECUTE FUNCTION reseau.fn_verifier_capteur_existant();

-----------------------------------------------------------------
/* =================================================================
   SCRIPT 04 : Fonctions et Opérations Métier en Base (Étape 3.1)
   Variante B : Distance, Conversion d'unités et Contrôle de seuils
   ================================================================= */



/* 1. Calcul de la distance en km entre deux positions (Formule d'Haversine) */
CREATE OR REPLACE FUNCTION reseau.fn_distance_km(
    pos1 reseau.type_position,
    pos2 reseau.type_position
) RETURNS NUMERIC AS $$
DECLARE
    lat1 NUMERIC;
    lon1 NUMERIC;
    lat2 NUMERIC;
    lon2 NUMERIC;
    dlat NUMERIC;
    dlon NUMERIC;
    a NUMERIC;
    c NUMERIC;
    r CONSTANT NUMERIC := 6371.0; /* Rayon moyen de la Terre en km */
BEGIN
    IF pos1 IS NULL OR pos2 IS NULL THEN
        RETURN NULL;
    END IF;

    /* Conversion des degrés en radians */
    lat1 := radians((pos1).latitude);
    lon1 := radians((pos1).longitude);
    lat2 := radians((pos2).latitude);
    lon2 := radians((pos2).longitude);

    dlat := lat2 - lat1;
    dlon := lon2 - lon1;

    a := sin(dlat / 2.0)^2 + cos(lat1) * cos(lat2) * sin(dlon / 2.0)^2;
    c := 2.0 * atan2(sqrt(a), sqrt(1.0 - a));

    RETURN ROUND((r * c)::numeric, 3);
END;
$$ LANGUAGE plpgsql IMMUTABLE;


/* 2. Conversion de température (°C vers Fahrenheit 'F' ou Kelvin 'K') */
CREATE OR REPLACE FUNCTION reseau.fn_convertir_temperature(
    valeur_celsius NUMERIC,
    unite_cible VARCHAR
) RETURNS NUMERIC AS $$
BEGIN
    IF valeur_celsius IS NULL THEN
        RETURN NULL;
    END IF;

    IF UPPER(unite_cible) IN ('F', 'FAHRENHEIT') THEN
        RETURN ROUND(((valeur_celsius * 9.0 / 5.0) + 32.0)::numeric, 2);
    ELSIF UPPER(unite_cible) IN ('K', 'KELVIN') THEN
        RETURN ROUND((valeur_celsius + 273.15)::numeric, 2);
    ELSIF UPPER(unite_cible) IN ('C', 'CELSIUS') THEN
        RETURN valeur_celsius;
    ELSE
        RAISE EXCEPTION 'Unité cible inconnue : %. Utiliser C, F ou K.', unite_cible;
    END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;


/* 3. Test de dépassement d'un seuil (Borne min ou max) */
CREATE OR REPLACE FUNCTION reseau.fn_tester_depassement_seuil(
    valeur_mesure NUMERIC,
    valeur_seuil NUMERIC,
    type_borne VARCHAR
) RETURNS BOOLEAN AS $$
BEGIN
    IF valeur_mesure IS NULL OR valeur_seuil IS NULL THEN
        RETURN FALSE;
    END IF;

    IF LOWER(type_borne) IN ('max', 'maximum', 'sup') THEN
        RETURN valeur_mesure > valeur_seuil;
    ELSIF LOWER(type_borne) IN ('min', 'minimum', 'inf') THEN
        RETURN valeur_mesure < valeur_seuil;
    ELSE
        RAISE EXCEPTION 'Type de borne invalide : %. Utiliser max ou min.', type_borne;
    END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;