-- 07 : ingestion XML au centre ; chaque mesure est routée vers sa zone
\c centre
CREATE TABLE lot_xml (
    id          SERIAL PRIMARY KEY,
    nom_fichier TEXT NOT NULL,
    contenu_xml XML NOT NULL,
    date_import TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Lots bruts, un par ligne, au format XML d'origine
CREATE VIEW v_lot AS
SELECT l.id AS id_fichier, x.station, x.envoi, x.contenu
FROM lot_xml l,
     XMLTABLE(XMLNAMESPACES('urn:reseau-capteurs:mesures' AS rs),
              '/rs:lots/rs:lot' PASSING l.contenu_xml
              COLUMNS station TEXT PATH 'rs:station', envoi TEXT PATH 'rs:envoi',
                      contenu XML PATH '.') x;

CREATE FUNCTION fn_vers_nombre(t TEXT) RETURNS NUMERIC LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE WHEN t ~ '^\s*-?\d+(\.\d+)?\s*$' THEN t::numeric END
$$;

CREATE FUNCTION fn_vers_instant(t TEXT) RETURNS TIMESTAMP LANGUAGE plpgsql STABLE AS $$
BEGIN
    IF t IS NULL OR t !~ '^\s*\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\s*$' THEN RETURN NULL; END IF;
    RETURN t::timestamp;
EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN RETURN NULL;
END $$;

CREATE PROCEDURE sp_charger_lot_xml(p_xml XML, p_nom_fichier TEXT)
LANGUAGE plpgsql SET search_path = reseau AS $$
DECLARE
    r RECORD;
    v_instant TIMESTAMP;
    v_zone SMALLINT;
    v_t NUMERIC; v_p25 NUMERIC; v_p10 NUMERIC; v_no2 NUMERIC; v_b NUMERIC;
    v_motif TEXT;
    v_type TEXT;
    v_zone_capteur SMALLINT;
    v_attendus TEXT[];
    v_ok INT := 0;
    v_ko INT := 0;
BEGIN
    INSERT INTO lot_xml (nom_fichier, contenu_xml) VALUES (p_nom_fichier, p_xml);

    FOR r IN
        SELECT x.* FROM XMLTABLE(
            XMLNAMESPACES('urn:reseau-capteurs:mesures' AS rs),
            '/rs:lots/rs:lot/rs:mesure' PASSING p_xml
            COLUMNS
                station TEXT PATH '../rs:station', envoi TEXT PATH '../rs:envoi',
                capteur TEXT PATH 'rs:capteur',    instant TEXT PATH 'rs:instant',
                temp  TEXT PATH 'rs:temperature',  pm25 TEXT PATH 'rs:air/rs:pm25',
                pm10  TEXT PATH 'rs:air/rs:pm10',  no2  TEXT PATH 'rs:air/rs:no2',
                bruit TEXT PATH 'rs:bruit',        brut XML  PATH '.') x
    LOOP
        v_motif := NULL;
        v_instant := fn_vers_instant(r.instant);
        v_t := fn_vers_nombre(r.temp);   v_p25 := fn_vers_nombre(r.pm25);
        v_p10 := fn_vers_nombre(r.pm10); v_no2 := fn_vers_nombre(r.no2);
        v_b := fn_vers_nombre(r.bruit);
        SELECT zone INTO v_zone FROM station WHERE code = r.station;
        SELECT p.relname, s.zone INTO v_type, v_zone_capteur
        FROM capteur c
        JOIN pg_class p ON p.oid = c.tableoid
        JOIN station s ON s.code = c.station
        WHERE c.code = r.capteur;

        -- Grandeurs attendues selon le type du capteur
        v_attendus := CASE v_type
            WHEN 'capteur_temperature' THEN ARRAY[r.temp]
            WHEN 'capteur_air' THEN ARRAY[r.pm25, r.pm10, r.no2]
            WHEN 'capteur_bruit' THEN ARRAY[r.bruit]
        END;

        -- Un seul motif par mesure : le premier rencontré dans cet ordre
        IF NULLIF(btrim(r.capteur), '') IS NULL OR NULLIF(btrim(r.station), '') IS NULL
           OR NULLIF(btrim(r.instant), '') IS NULL THEN
            v_motif := 'valeur manquante';
        ELSIF v_type IS NULL OR v_zone IS DISTINCT FROM v_zone_capteur THEN
            v_motif := 'capteur inconnu';
        ELSIF EXISTS (SELECT 1 FROM unnest(v_attendus) a WHERE NULLIF(btrim(a), '') IS NULL) THEN
            v_motif := 'valeur manquante';
        ELSIF v_instant IS NULL
           OR EXISTS (SELECT 1 FROM unnest(v_attendus) a WHERE fn_vers_nombre(a) IS NULL) THEN
            v_motif := 'format invalide';
        ELSE
            -- Les domaines, contraintes et triggers de la zone contrôlent les valeurs
            BEGIN
                INSERT INTO mesure VALUES (v_zone, r.capteur, v_instant, v_t,
                    CASE WHEN num_nonnulls(r.pm25, r.pm10, r.no2) > 0
                         THEN ROW(v_p25, v_p10, v_no2)::qualite_air END,
                    v_b);
                v_ok := v_ok + 1;
            EXCEPTION
                WHEN unique_violation THEN v_motif := 'doublon';
                WHEN foreign_key_violation THEN v_motif := 'capteur inconnu';
                WHEN check_violation OR data_exception THEN v_motif := 'valeur impossible';
            END;
        END IF;

        IF v_motif IS NOT NULL THEN
            INSERT INTO mesure_isolee
            VALUES (r.station || ' ' || r.envoi, r.capteur, r.instant, r.brut::text, v_motif);
            v_ko := v_ko + 1;
        END IF;
    END LOOP;
    RAISE NOTICE 'Mesures intégrées : %, isolées : %', v_ok, v_ko;
END $$;

CALL sp_charger_lot_xml(pg_read_file(:'xml')::xml, 'lots_B.xml');
ANALYZE;
SELECT (SELECT count(*) FROM mesure) AS integrees, (SELECT count(*) FROM mesure_isolee) AS isolees;
