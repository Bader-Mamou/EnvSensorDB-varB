-- 06 : centre - mesure partitionnée par zone (partitions distantes)
\c centre
CREATE TABLE mesure (
    zone        SMALLINT,   -- peut être omise : déduite du capteur
    capteur     VARCHAR(20) NOT NULL,
    instant     TIMESTAMP   NOT NULL,
    temperature d_temperature,
    air         qualite_air,
    bruit       d_bruit
) PARTITION BY LIST (zone);

CREATE EXTENSION postgres_fdw;

CREATE SERVER serveur_zone1 FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host '127.0.0.1', port :'port', dbname 'zone1');
CREATE USER MAPPING FOR CURRENT_USER SERVER serveur_zone1 OPTIONS (user :'USER', password :'mdp');
CREATE FOREIGN TABLE mesure_zone1 PARTITION OF mesure FOR VALUES IN (1)
    SERVER serveur_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure');

CREATE SERVER serveur_zone2 FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host '127.0.0.1', port :'port', dbname 'zone2');
CREATE USER MAPPING FOR CURRENT_USER SERVER serveur_zone2 OPTIONS (user :'USER', password :'mdp');
CREATE FOREIGN TABLE mesure_zone2 PARTITION OF mesure FOR VALUES IN (2)
    SERVER serveur_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure');

-- Insertion sans zone : la partition par défaut la déduit de la station du capteur
-- puis réinsère la mesure dans la bonne partition. Elle ne stocke rien.
CREATE TABLE mesure_routage PARTITION OF mesure DEFAULT;

CREATE FUNCTION fn_router_mesure() RETURNS trigger
LANGUAGE plpgsql SET search_path = reseau AS $$
BEGIN
    IF NEW.zone IS NOT NULL THEN
        RAISE EXCEPTION 'Zone inconnue : %', NEW.zone USING ERRCODE = 'check_violation';
    END IF;
    SELECT s.zone INTO NEW.zone
    FROM capteur c JOIN station s ON s.code = c.station
    WHERE c.code = NEW.capteur;
    IF NEW.zone IS NULL THEN
        RAISE EXCEPTION 'Capteur non répertorié : %', NEW.capteur USING ERRCODE = 'foreign_key_violation';
    END IF;
    INSERT INTO mesure VALUES (NEW.*);
    RETURN NULL;
END $$;
CREATE TRIGGER trg_router_mesure BEFORE INSERT ON mesure_routage
    FOR EACH ROW EXECUTE FUNCTION fn_router_mesure();

CREATE TABLE mesure_isolee (
    lot          TEXT,
    capteur      TEXT,
    instant_brut TEXT,     -- texte : l'instant peut être invalide
    brut         TEXT,
    motif        TEXT NOT NULL CHECK (motif IN ('valeur impossible', 'valeur manquante',
                     'format invalide', 'capteur inconnu', 'doublon'))
);

-- Test de dépassement appliqué aux objets : une mesure et un seuil du référentiel
CREATE FUNCTION fn_depasse_seuil(m mesure, s seuil) RETURNS BOOLEAN
LANGUAGE sql STABLE SET search_path = reseau AS $$
    SELECT fn_tester_depassement_seuil(
        CASE
            WHEN s.type_capteur = 'temperature' AND s.grandeur = 'valeur' THEN m.temperature::numeric
            WHEN s.type_capteur = 'air' AND s.grandeur = 'pm25' THEN (m.air).pm25::numeric
            WHEN s.type_capteur = 'air' AND s.grandeur = 'pm10' THEN (m.air).pm10::numeric
            WHEN s.type_capteur = 'air' AND s.grandeur = 'no2'  THEN (m.air).no2::numeric
            WHEN s.type_capteur = 'bruit' AND s.grandeur = 'niveau' THEN m.bruit::numeric
        END, s.valeur, s.borne)
$$;
