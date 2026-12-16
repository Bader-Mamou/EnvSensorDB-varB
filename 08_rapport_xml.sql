-- 08 : rapport XML des dépassements (capteurs sans dépassement inclus)
-- Seuls les capteurs en service pendant la période apparaissent, et seules leurs
-- mesures prises entre la mise en service et le retrait (jour inclus) comptent.
\c centre
CREATE FUNCTION fn_generer_rapport_depassements(p_debut TIMESTAMP, p_fin TIMESTAMP)
RETURNS XML LANGUAGE sql STABLE SET search_path = reseau AS $$
    WITH grandeurs AS (
        SELECT c.code, s.grandeur, s.borne, s.valeur AS seuil, s.unite
        FROM capteur c
        JOIN pg_class p ON p.oid = c.tableoid
        JOIN seuil s ON 'capteur_' || s.type_capteur = p.relname
        WHERE c.mise_en_service <= p_fin::date
          AND (c.date_retrait IS NULL OR c.date_retrait >= p_debut::date)
    ),
    valeurs AS (
        SELECT m.capteur, v.grandeur, v.valeur, m.instant
        FROM mesure m
        JOIN capteur c ON c.code = m.capteur
             AND m.instant >= c.mise_en_service
             AND (c.date_retrait IS NULL OR m.instant < c.date_retrait + 1)
        CROSS JOIN LATERAL (VALUES
            ('valeur', m.temperature::numeric), ('pm25', (m.air).pm25::numeric),
            ('pm10', (m.air).pm10::numeric),    ('no2', (m.air).no2::numeric),
            ('niveau', m.bruit::numeric)) v(grandeur, valeur)
        WHERE m.instant BETWEEN p_debut AND p_fin AND v.valeur IS NOT NULL
    ),
    stats AS (
        SELECT g.code, g.grandeur, g.borne, g.seuil, g.unite,
               count(v.instant) AS nb, min(v.instant) AS premier, max(v.instant) AS dernier
        FROM grandeurs g
        LEFT JOIN valeurs v ON v.capteur = g.code AND v.grandeur = g.grandeur
             AND CASE g.borne WHEN 'max' THEN v.valeur > g.seuil ELSE v.valeur < g.seuil END
        GROUP BY g.code, g.grandeur, g.borne, g.seuil, g.unite
    )
    SELECT xmlelement(name rapport_depassements,
        xmlattributes(p_debut AS date_debut, p_fin AS date_fin),
        xmlagg(xmlelement(name depassement,
            xmlattributes(code AS capteur, grandeur AS grandeur, borne AS borne),
            xmlforest(seuil AS seuil_limite, unite AS unite, nb AS nombre_depassements,
                      premier AS premier_instant, dernier AS dernier_instant))
            ORDER BY code, grandeur, borne))
    FROM stats
$$;
