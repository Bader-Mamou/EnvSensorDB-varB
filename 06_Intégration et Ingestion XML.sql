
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
    v_instant TIMESTAMP;
    v_temp NUMERIC(5,2);
    v_pm25 NUMERIC(6,2);
    v_pm10 NUMERIC(6,2);
    v_no2 NUMERIC(6,2);
    v_bruit NUMERIC(5,2);
    v_nb_valides INT := 0;
    v_nb_rejetes INT := 0;
BEGIN
    -- 1. Sauvegarde du document XML original
    INSERT INTO reseau.lot_xml (nom_fichier, contenu_xml)
    VALUES (p_nom_fichier, p_xml_content);

    -- 2. Ingestion et extraction XML sous forme de TEXT (évite l'erreur de conversion sur "")
    FOR r IN
        SELECT *
        FROM XMLTABLE(
            XMLNAMESPACES('urn:reseau-capteurs:mesures' AS rs),
            '/rs:lots/rs:lot/rs:mesure'
            PASSING p_xml_content
            COLUMNS
                station_code VARCHAR(20) PATH '../rs:station',
                capteur_code VARCHAR(20) PATH 'rs:capteur',
                instant_str TEXT PATH 'rs:instant',
                temp_str TEXT PATH 'rs:temperature',
                pm25_str TEXT PATH 'rs:air/rs:pm25',
                pm10_str TEXT PATH 'rs:air/rs:pm10',
                no2_str TEXT PATH 'rs:air/rs:no2',
                bruit_str TEXT PATH 'rs:bruit'
        )
    LOOP
        -- Conversion sécurisée des chaînes en types SQL (les "" deviennent NULL)
        BEGIN
            v_instant := NULLIF(TRIM(r.instant_str), '')::TIMESTAMP;
        EXCEPTION WHEN OTHERS THEN
            v_instant := NULL;
        END;

        BEGIN
            v_temp := NULLIF(TRIM(r.temp_str), '')::NUMERIC(5,2);
        EXCEPTION WHEN OTHERS THEN
            v_temp := NULL;
        END;

        BEGIN
            v_pm25 := NULLIF(TRIM(r.pm25_str), '')::NUMERIC(6,2);
        EXCEPTION WHEN OTHERS THEN
            v_pm25 := NULL;
        END;

        BEGIN
            v_pm10 := NULLIF(TRIM(r.pm10_str), '')::NUMERIC(6,2);
        EXCEPTION WHEN OTHERS THEN
            v_pm10 := NULL;
        END;

        BEGIN
            v_no2 := NULLIF(TRIM(r.no2_str), '')::NUMERIC(6,2);
        EXCEPTION WHEN OTHERS THEN
            v_no2 := NULL;
        END;

        BEGIN
            v_bruit := NULLIF(TRIM(r.bruit_str), '')::NUMERIC(5,2);
        EXCEPTION WHEN OTHERS THEN
            v_bruit := NULL;
        END;

        -- Contrôle 1 : Horodatage absent ou invalide
        IF v_instant IS NULL THEN
            INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
            VALUES (r.station_code, r.capteur_code, NULL, COALESCE(r.instant_str, 'N/A'), 'Instant horodatage absent ou invalide');
            v_nb_rejetes := v_nb_rejetes + 1;
            CONTINUE;
        END IF;

        -- Contrôle 2 : Capteur inexistant dans le référentiel
        IF NOT EXISTS (SELECT 1 FROM reseau.capteur WHERE code = r.capteur_code) THEN
            INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
            VALUES (r.station_code, r.capteur_code, v_instant, COALESCE(r.capteur_code, 'N/A'), 'Capteur non répertorié dans le référentiel');
            v_nb_rejetes := v_nb_rejetes + 1;
            CONTINUE;
        END IF;

        -- Contrôle 3.1 : Température
        IF v_temp IS NOT NULL THEN
            IF v_temp < -50.0 OR v_temp > 60.0 THEN
                INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                VALUES (r.station_code, r.capteur_code, v_instant, v_temp::text, 'Température hors plage physique (-50 à 60°C)');
                v_nb_rejetes := v_nb_rejetes + 1;
            ELSE
                BEGIN
                    INSERT INTO reseau.mesure_temperature (capteur_code, instant, valeur)
                    VALUES (r.capteur_code, v_instant, v_temp);
                    v_nb_valides := v_nb_valides + 1;
                EXCEPTION WHEN unique_violation THEN  --doublons
                    INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                    VALUES (r.station_code, r.capteur_code, v_instant, v_temp::text, 'Mesure de température en doublon');
                    v_nb_rejetes := v_nb_rejetes + 1;
                END;
            END IF;

        -- Contrôle 3.2 : Qualité de l'Air (Type composé)
        ELSIF v_pm25 IS NOT NULL OR v_pm10 IS NOT NULL OR v_no2 IS NOT NULL THEN
            IF v_pm25 < 0 OR v_pm25 > 1000 OR v_pm10 < 0 OR v_pm10 > 1000 OR v_no2 < 0 OR v_no2 > 1000 THEN
                INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                VALUES (
                    r.station_code,
                    r.capteur_code,
                    v_instant,
                    CONCAT('PM2.5:', v_pm25, ' PM10:', v_pm10, ' NO2:', v_no2),
                    'Concentration de polluant aberrante'
                );
                v_nb_rejetes := v_nb_rejetes + 1;
            ELSE
                BEGIN
                    INSERT INTO reseau.mesure_air (capteur_code, instant, valeur)
                    VALUES (r.capteur_code, v_instant, (v_pm25, v_pm10, v_no2)::reseau.type_mesure_air);
                    v_nb_valides := v_nb_valides + 1;
                EXCEPTION WHEN unique_violation THEN
                    INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                    VALUES (
                        r.station_code,
                        r.capteur_code,
                        v_instant,
                    	CONCAT('PM2.5:', v_pm25, ' PM10:', v_pm10, ' NO2:', v_no2),
                        'Mesure de qualité de l''air en doublon'
                    );
                    v_nb_rejetes := v_nb_rejetes + 1;
                END;
            END IF;

        -- Contrôle 3.3 : Sonomètre / Bruit (Variante B)
        ELSIF v_bruit IS NOT NULL THEN
            IF v_bruit < 0.0 OR v_bruit > 150.0 THEN
                INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                VALUES (r.station_code, r.capteur_code, v_instant, v_bruit::text, 'Niveau sonore hors plage (0 à 150 dB)');
                v_nb_rejetes := v_nb_rejetes + 1;
            ELSE
                BEGIN
                    INSERT INTO reseau.mesure_sonometre (capteur_code, instant, bruit)
                    VALUES (r.capteur_code, v_instant, v_bruit);
                    v_nb_valides := v_nb_valides + 1;
                EXCEPTION WHEN unique_violation THEN
                    INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
                    VALUES (r.station_code, r.capteur_code, v_instant, v_bruit::text, 'Mesure de bruit en doublon');
                    v_nb_rejetes := v_nb_rejetes + 1;
                END;
            END IF;

        ELSE
            INSERT INTO reseau.mesure_isolee (station_code, capteur_code, instant, valeur_brute, motif_rejet)
            VALUES (r.station_code, r.capteur_code, v_instant, 'N/A', 'Balise de mesure inconnue ou vide');
            v_nb_rejetes := v_nb_rejetes + 1;
        END IF;
    END LOOP;

    RAISE NOTICE 'Traitement terminé. Mesures intégrées : %, Mesures isolées : %', v_nb_valides, v_nb_rejetes;
END;
$$;

CALL reseau.sp_charger_lot_xml(
    pg_read_file('C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/lots_B.xml')::xml,
    
	'lots_B.xml'
);