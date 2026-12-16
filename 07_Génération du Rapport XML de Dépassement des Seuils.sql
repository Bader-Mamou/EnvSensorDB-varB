
$
/* =================================================================
   SCRIPT 07 : Génération du Rapport XML de Dépassement des Seuils
   Projet : Réseau de capteurs environnementaux
   Variante B - Étape 3.2
   ================================================================= */

CREATE OR REPLACE FUNCTION reseau.fn_generer_rapport_depassements(
    p_date_debut TIMESTAMP,
    p_date_fin TIMESTAMP
) RETURNS XML
LANGUAGE plpgsql
AS $$
DECLARE
    v_xml_result XML;
BEGIN
    SELECT xmlroot(
        xmlelement(name "rapport_depassements",
            xmlattributes(
                to_char(p_date_debut, 'YYYY-MM-DD"T"HH24:MI:SS') AS "date_debut",
                to_char(p_date_fin, 'YYYY-MM-DD"T"HH24:MI:SS') AS "date_fin",
                to_char(CURRENT_TIMESTAMP, 'YYYY-MM-DD"T"HH24:MI:SS') AS "date_generation"
            ),
            xmlagg(
                xmlelement(name "depassement",
                    xmlattributes(capteur_code AS "capteur"),
                    xmlelement(name "grandeur", grandeur),
                    xmlelement(name "seuil_limite", seuil_valeur),
                    xmlelement(name "unite", unite),
                    xmlelement(name "nombre_depassements", nb_depassements),
                    CASE
                        WHEN premier_instant IS NOT NULL THEN
                            xmlelement(name "premier_instant", to_char(premier_instant, 'YYYY-MM-DD"T"HH24:MI:SS'))
                        ELSE NULL
                    END,
                    CASE
                        WHEN dernier_instant IS NOT NULL THEN
                            xmlelement(name "dernier_instant", to_char(dernier_instant, 'YYYY-MM-DD"T"HH24:MI:SS'))
                        ELSE NULL
                    END
                )
                ORDER BY capteur_code, grandeur
            )
        ),
        version '1.0',
        standalone yes
    ) INTO v_xml_result
    FROM (
        /* 1. Température - Seuil Max (35 °C) et Min (0 °C) */
        SELECT
            c.code AS capteur_code,
            'temperature'::text AS grandeur,
            s.valeur AS seuil_valeur,
            s.unite,
            COUNT(mt.instant) AS nb_depassements,
            MIN(mt.instant) AS premier_instant,
            MAX(mt.instant) AS dernier_instant
        FROM reseau.capteur_temperature c
        CROSS JOIN reseau.seuil s
        LEFT JOIN reseau.mesure_temperature mt
            ON mt.capteur_code = c.code
            AND mt.instant BETWEEN p_date_debut AND p_date_fin
            AND (
                (s.borne = 'max' AND mt.valeur > s.valeur)
                OR (s.borne = 'min' AND mt.valeur < s.valeur)
            )
        WHERE s.type_capteur = 'temperature'
        GROUP BY c.code, s.valeur, s.unite, s.borne

        UNION ALL

        /* 2. Qualité de l'Air - PM2.5 (Max 25 µg/m³) */
        SELECT
            c.code AS capteur_code,
            'pm25'::text AS grandeur,
            s.valeur AS seuil_valeur,
            s.unite,
            COUNT(ma.instant) AS nb_depassements,
            MIN(ma.instant) AS premier_instant,
            MAX(ma.instant) AS dernier_instant
        FROM reseau.capteur_air c
        CROSS JOIN reseau.seuil s
        LEFT JOIN reseau.mesure_air ma
            ON ma.capteur_code = c.code
            AND ma.instant BETWEEN p_date_debut AND p_date_fin
            AND (ma.valeur).pm25 > s.valeur
        WHERE s.type_capteur = 'air' AND s.grandeur = 'pm25'
        GROUP BY c.code, s.valeur, s.unite

        UNION ALL

        /* 3. Qualité de l'Air - PM10 (Max 50 µg/m³) */
        SELECT
            c.code AS capteur_code,
            'pm10'::text AS grandeur,
            s.valeur AS seuil_valeur,
            s.unite,
            COUNT(ma.instant) AS nb_depassements,
            MIN(ma.instant) AS premier_instant,
            MAX(ma.instant) AS dernier_instant
        FROM reseau.capteur_air c
        CROSS JOIN reseau.seuil s
        LEFT JOIN reseau.mesure_air ma
            ON ma.capteur_code = c.code
            AND ma.instant BETWEEN p_date_debut AND p_date_fin
            AND (ma.valeur).pm10 > s.valeur
        WHERE s.type_capteur = 'air' AND s.grandeur = 'pm10'
        GROUP BY c.code, s.valeur, s.unite

        UNION ALL

        /* 4. Qualité de l'Air - NO2 (Max 100 µg/m³) */
        SELECT
            c.code AS capteur_code,
            'no2'::text AS grandeur,
            s.valeur AS seuil_valeur,
            s.unite,
            COUNT(ma.instant) AS nb_depassements,
            MIN(ma.instant) AS premier_instant,
            MAX(ma.instant) AS dernier_instant
        FROM reseau.capteur_air c
        CROSS JOIN reseau.seuil s
        LEFT JOIN reseau.mesure_air ma
            ON ma.capteur_code = c.code
            AND ma.instant BETWEEN p_date_debut AND p_date_fin
            AND (ma.valeur).no2 > s.valeur
        WHERE s.type_capteur = 'air' AND s.grandeur = 'no2'
        GROUP BY c.code, s.valeur, s.unite

        UNION ALL

        /* 5. Sonomètre / Bruit - Niveau sonore (Max 70 dB(A)) */
        SELECT
            c.code AS capteur_code,
            'bruit'::text AS grandeur,
            s.valeur AS seuil_valeur,
            s.unite,
            COUNT(ms.instant) AS nb_depassements,
            MIN(ms.instant) AS premier_instant,
            MAX(ms.instant) AS dernier_instant
        FROM reseau.capteur_sonometre c
        CROSS JOIN reseau.seuil s
        LEFT JOIN reseau.mesure_sonometre ms
            ON ms.capteur_code = c.code
            AND ms.instant BETWEEN p_date_debut AND p_date_fin
            AND ms.bruit > s.valeur
        WHERE (s.type_capteur = 'bruit' OR s.type_capteur = 'sonometre')
        GROUP BY c.code, s.valeur, s.unite
    ) stats;

    RETURN v_xml_result;
END;
$$;