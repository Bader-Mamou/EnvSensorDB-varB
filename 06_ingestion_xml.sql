-- 06 : ingestion XML au centre ; chaque mesure est routée vers sa zone
CREATE TABLE lot_xml (
    id          SERIAL PRIMARY KEY,
    nom_fichier TEXT NOT NULL,
    contenu_xml XML NOT NULL,
    date_import TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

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

        IF v_instant IS NULL THEN
            v_motif := 'Horodatage absent ou invalide';
        ELSIF v_zone IS NULL THEN
            v_motif := 'Station non répertoriée';
        ELSE
            -- Les domaines, contraintes et triggers de la zone font le contrôle
            BEGIN
                INSERT INTO mesure VALUES (v_zone, r.capteur, v_instant, v_t,
                    CASE WHEN num_nonnulls(r.pm25, r.pm10, r.no2) > 0
                         THEN ROW(v_p25, v_p10, v_no2)::qualite_air END,
                    v_b);
                v_ok := v_ok + 1;
            EXCEPTION
                WHEN unique_violation THEN v_motif := 'Mesure en doublon';
                WHEN foreign_key_violation THEN v_motif := 'Capteur non répertorié';
                WHEN check_violation OR numeric_value_out_of_range THEN v_motif := 'Valeur absente, non numérique ou hors plage';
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
