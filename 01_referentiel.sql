-- 01 : référentiel commun au centre et aux zones
\encoding UTF8
CREATE SCHEMA reseau;
SET search_path = reseau, public;
SELECT current_database() AS base \gset
ALTER DATABASE :"base" SET search_path = reseau, public;

CREATE DOMAIN d_temperature   AS NUMERIC(5,2) CHECK (VALUE BETWEEN -50 AND 60);
CREATE DOMAIN d_concentration AS NUMERIC(6,2) CHECK (VALUE BETWEEN 0 AND 1000);
CREATE DOMAIN d_bruit         AS NUMERIC(5,2) CHECK (VALUE BETWEEN 0 AND 150);

CREATE TYPE position_station AS (latitude NUMERIC(8,5), longitude NUMERIC(8,5), altitude NUMERIC(8,2));
CREATE TYPE qualite_air AS (pm25 d_concentration, pm10 d_concentration, no2 d_concentration);

CREATE TABLE station (
    code        VARCHAR(10) PRIMARY KEY,
    nom         VARCHAR(100) NOT NULL,
    wilaya      VARCHAR(50)  NOT NULL,
    zone        SMALLINT     NOT NULL,
    coordonnees position_station NOT NULL,
    CHECK ((wilaya IN ('Alger','Blida') AND zone = 1) OR (wilaya IN ('Tizi Ouzou','Bouira') AND zone = 2)),
    CHECK (COALESCE((coordonnees).latitude  BETWEEN -90 AND 90, FALSE)),
    CHECK (COALESCE((coordonnees).longitude BETWEEN -180 AND 180, FALSE))
);

CREATE TABLE capteur (
    code            VARCHAR(20) PRIMARY KEY,
    station         VARCHAR(10) NOT NULL REFERENCES station(code),
    mise_en_service DATE NOT NULL,
    date_retrait    DATE,
    etat            VARCHAR(20) NOT NULL CHECK (etat IN ('actif','inactif','hors_service')),
    CHECK (date_retrait IS NULL OR date_retrait >= mise_en_service)
);

-- L'héritage ne garantit pas l'unicité du code dans toute la hiérarchie : trigger.
CREATE FUNCTION fn_code_unique() RETURNS trigger
LANGUAGE plpgsql SET search_path = reseau AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM capteur WHERE code = NEW.code) THEN
        RAISE EXCEPTION 'Le code capteur % existe déjà', NEW.code USING ERRCODE = 'unique_violation';
    END IF;
    RETURN NEW;
END $$;

CREATE TABLE capteur_temperature (PRIMARY KEY (code), FOREIGN KEY (station) REFERENCES station(code)) INHERITS (capteur);
CREATE TRIGGER trg_integrite BEFORE INSERT ON capteur_temperature FOR EACH ROW EXECUTE FUNCTION fn_code_unique();

CREATE TABLE capteur_air (PRIMARY KEY (code), FOREIGN KEY (station) REFERENCES station(code)) INHERITS (capteur);
CREATE TRIGGER trg_integrite BEFORE INSERT ON capteur_air FOR EACH ROW EXECUTE FUNCTION fn_code_unique();

CREATE TABLE capteur_bruit (PRIMARY KEY (code), FOREIGN KEY (station) REFERENCES station(code)) INHERITS (capteur);
CREATE TRIGGER trg_integrite BEFORE INSERT ON capteur_bruit FOR EACH ROW EXECUTE FUNCTION fn_code_unique();

CREATE TABLE seuil (
    type_capteur VARCHAR(20) NOT NULL,
    grandeur     VARCHAR(20) NOT NULL,
    borne        VARCHAR(10) NOT NULL CHECK (borne IN ('min','max')),
    valeur       NUMERIC(8,2) NOT NULL,
    unite        VARCHAR(20) NOT NULL,
    PRIMARY KEY (type_capteur, grandeur, borne)
);
