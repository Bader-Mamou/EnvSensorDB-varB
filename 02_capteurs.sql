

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
    etat VARCHAR(20) NOT NULL CHECK (etat IN ('actif', 'inactif', 'hors_service')), 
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


-- 1. Supprimer la contrainte restrictive actuelle
ALTER TABLE reseau.capteur
    DROP CONSTRAINT IF EXISTS capteur_type_capteur_check;

-- 2. Ajouter la contrainte mise à jour incluant 'bruit'
ALTER TABLE reseau.capteur
    ADD CONSTRAINT capteur_type_capteur_check
    CHECK (type_capteur IN ('temperature', 'air', 'bruit', 'sonometre'));