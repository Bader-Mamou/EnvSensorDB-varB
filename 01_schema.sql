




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

-----------------------------
/* 1. Mise à jour de la contrainte de vérification sur la table mère capteur */
ALTER TABLE reseau.capteur 
    DROP CONSTRAINT IF EXISTS capteur_etat_check CASCADE;

ALTER TABLE reseau.capteur 
    ADD CONSTRAINT capteur_etat_check 
    CHECK (etat IN ('actif', 'inactif', 'hors_service'));
