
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

