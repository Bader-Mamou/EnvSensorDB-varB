/* =================================================================
   SCRIPT 06 : Intégration et Ingestion XML (Étape 3.2 - Variante B)
   ================================================================= */

-- 1. Table d'archivage des lots XML bruts

CREATE TABLE reseau.lot_xml (
    id SERIAL PRIMARY KEY,
    nom_fichier VARCHAR(100) NOT NULL,
    contenu_xml XML NOT NULL,
    date_import TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. Table d'isolement des mesures rejetées (Règle Zéro Perte)

CREATE TABLE reseau.mesure_isolee (
    id SERIAL PRIMARY KEY,
    station_code VARCHAR(20),
    capteur_code VARCHAR(20),
    instant TIMESTAMP,
    valeur_brute TEXT,
    motif_rejet VARCHAR(150) NOT NULL,
    date_rejet TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 3. Procédure d'ingestion et de contrôle qualité du flux XML
CREATE OR REPLACE PROCEDURE reseau.sp_charger_lot_xml(
    p_xml_content XML,
    p_nom_fichier VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    r RECORD;
    v_nb_valides INT := 0;
    v_nb_rejetes INT := 0;
BEGIN
    -- Sauvegarde du document XML original
    INSERT INTO reseau.lot_xml (nom_fichier, contenu_xml)
    VALUES (p_nom_fichier, p_xml_content);

    -- Ingestion et filtrage ligne par ligne via XMLTABLE
    FOR r IN
        SELECT *
        FROM XMLTABLE(
            XMLNAMESPACES('urn:reseau-capteurs:mesures' AS rs),
            '/rs:lots/rs:lot/rs:mesure'
            PASSING p_xml_content
            COLUMNS
                station_code VARCHAR(20) PATH '../rs:station',
                capteur_code VARCHAR(20) PATH 'rs:capteur',
                instant TIMESTAMP PATH 'rs:instant',
                temp_val NUMERIC(5,2) PATH 'rs:temperature',
                pm25_val NUMERIC(6,2) PATH 'rs:air/rs:pm25',
                pm10_val NUMERIC(6,2) PATH 'rs:air/rs:pm10',
                no2_val NUMERIC(6,2) PATH 'rs:air/rs:no2',
                bruit_val NUMERIC(5,2) PATH 'rs:bruit'
        )
    LOOP
        -- Contrôle 1 : Horodatage absent ou invalide
        IF r.instant IS NULL THEN
            INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
            VALUES (r.station_code, r.capteur_code, r.instant, 'N/A', 'Instant horodatage absent ou invalide');
            v_nb_rejetes := v_nb_rejetes + 1;
            CONTINUE;
        END IF;

        -- Contrôle 2 : Capteur inexistant dans le référentiel
        IF NOT EXISTS (SELECT 1 FROM reseau.capteur WHERE code = r.capteur_code) THEN
            INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
            VALUES (r.station_code, r.capteur_code, r.instant, 'N/A', 'Capteur non répertorié dans le référentiel');
            v_nb_rejetes := v_nb_rejetes + 1;
            CONTINUE;
        END IF;

        -- Contrôle 3.1 : Température
        IF r.temp_val IS NOT NULL THEN
            IF r.temp_val < -50.0 OR r.temp_val > 60.0 THEN
                INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                VALUES (r.station_code, r.capteur_code, r.instant, r.temp_val::text, 'Température hors plage physique (-50 à 60°C)');
                v_nb_rejetes := v_nb_rejetes + 1;
            ELSE
                BEGIN
                    INSERT INTO reseau.mesure_temperature (capteur_code, instant, valeur)
                    VALUES (r.capteur_code, r.instant, r.temp_val);
                    v_nb_valides := v_nb_valides + 1;
                EXCEPTION WHEN unique_violation THEN
                    INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                    VALUES (r.station_code, r.capteur_code, r.instant, r.temp_val::text, 'Mesure de température en doublon');
                    v_nb_rejetes := v_nb_rejetes + 1;
                END;
            END IF;

        -- Contrôle 3.2 : Qualité de l'Air (Type composé)
        ELSIF r.pm25_val IS NOT NULL OR r.pm10_val IS NOT NULL OR r.no2_val IS NOT NULL THEN
            IF r.pm25_val < 0 OR r.pm25_val > 1000 OR r.pm10_val < 0 OR r.pm10_val > 1000 OR r.no2_val < 0 OR r.no2_val > 1000 THEN
                INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                VALUES (
                    r.station_code,
                    r.capteur_code,
                    r.instant,
                    CONCAT('PM2.5:', r.pm25_val, ' PM10:', r.pm10_val, ' NO2:', r.no2_val),
                    'Concentration de polluant aberrante'
                );
                v_nb_rejetes := v_nb_rejetes + 1;
            ELSE
                BEGIN
                    INSERT INTO reseau.mesure_air (capteur_code, instant, valeur)
                    VALUES (r.capteur_code, r.instant, (r.pm25_val, r.pm10_val, r.no2_val)::reseau.type_mesure_air);
                    v_nb_valides := v_nb_valides + 1;
                EXCEPTION WHEN unique_violation THEN
                    INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                    VALUES (
                        r.station_code,
                        r.capteur_code,
                        r.instant,
                        CONCAT('PM2.5:', r.pm25_val),
                        'Mesure de qualité de l''air en doublon'
                    );
                    v_nb_rejetes := v_nb_rejetes + 1;
                END;
            END IF;

        -- Contrôle 3.3 : Sonomètre / Bruit (Variante B)
        ELSIF r.bruit_val IS NOT NULL THEN
            IF r.bruit_val < 0.0 OR r.bruit_val > 150.0 THEN
                INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                VALUES (r.station_code, r.capteur_code, r.instant, r.bruit_val::text, 'Niveau sonore hors plage (0 à 150 dB)');
                v_nb_rejetes := v_nb_rejetes + 1;
            ELSE
                BEGIN
                    INSERT INTO reseau.mesure_sonometre (capteur_code, instant, bruit)
                    VALUES (r.capteur_code, r.instant, r.bruit_val);
                    v_nb_valides := v_nb_valides + 1;
                EXCEPTION WHEN unique_violation THEN
                    INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                    VALUES (r.station_code, r.capteur_code, r.instant, r.bruit_val::text, 'Mesure de bruit en doublon');
                    v_nb_rejetes := v_nb_rejetes + 1;
                END;
            END IF;

        ELSE
            INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
            VALUES (r.station_code, r.capteur_code, r.instant, 'N/A', 'Balise de mesure inconnue ou vide');
            v_nb_rejetes := v_nb_rejetes + 1;
        END IF;
    END LOOP;

    RAISE NOTICE 'Traitement terminé. Mesures intégrées : %, Mesures isolées : %', v_nb_valides, v_nb_rejetes;
END;
$$;