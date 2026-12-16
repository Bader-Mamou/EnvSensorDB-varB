-- 02 : mesures d'une zone, partitionnées par semaine (variable :zone)
CREATE TABLE mesure (
    zone        SMALLINT    NOT NULL,
    capteur     VARCHAR(20) NOT NULL,
    instant     TIMESTAMP   NOT NULL,
    temperature d_temperature,
    air         qualite_air,
    bruit       d_bruit,
    CHECK (num_nonnulls(temperature, air, bruit) = 1),
    PRIMARY KEY (capteur, instant)
) PARTITION BY RANGE (instant);
ALTER TABLE mesure ADD CONSTRAINT chk_zone_locale CHECK (zone = :zone);

DO $$
DECLARE d DATE := '2025-12-29';   -- lundi de la semaine ISO 2026-W01
BEGIN
    WHILE d < '2027-01-04' LOOP
        EXECUTE format('CREATE TABLE reseau.%I PARTITION OF reseau.mesure FOR VALUES FROM (%L) TO (%L)',
                       'mesure_' || to_char(d, 'IYYY"_s"IW'), d, d + 7);
        d := d + 7;
    END LOOP;
END $$;
CREATE TABLE mesure_defaut PARTITION OF mesure DEFAULT;

-- Intégrité : capteur existant, dans la bonne zone, avec la bonne grandeur
CREATE FUNCTION fn_verifier_mesure() RETURNS trigger
LANGUAGE plpgsql SET search_path = reseau AS $$
DECLARE v_table TEXT; v_zone SMALLINT;
BEGIN
    SELECT p.relname, s.zone INTO v_table, v_zone
    FROM capteur c
    JOIN pg_class p ON p.oid = c.tableoid
    JOIN station s ON s.code = c.station
    WHERE c.code = NEW.capteur;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Capteur non répertorié : %', NEW.capteur USING ERRCODE = 'foreign_key_violation';
    END IF;
    IF v_zone <> NEW.zone THEN
        RAISE EXCEPTION 'Le capteur % est en zone %', NEW.capteur, v_zone USING ERRCODE = 'check_violation';
    END IF;
    IF (v_table = 'capteur_temperature' AND NEW.temperature IS NULL)
       OR (v_table = 'capteur_air' AND (NEW.air IS NULL OR (NEW.air).pm25 IS NULL
           OR (NEW.air).pm10 IS NULL OR (NEW.air).no2 IS NULL))
       OR (v_table = 'capteur_bruit' AND NEW.bruit IS NULL) THEN
        RAISE EXCEPTION 'Grandeur absente ou incompatible avec %', NEW.capteur USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER trg_verifier_mesure BEFORE INSERT OR UPDATE ON mesure
    FOR EACH ROW EXECUTE FUNCTION fn_verifier_mesure();
