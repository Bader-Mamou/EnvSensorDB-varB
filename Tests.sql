--Check Table Record Counts
SELECT 'Stations' AS table_name, COUNT(*) AS total_records FROM reseau.station
UNION ALL
SELECT 'Capteurs (Parent Table)', COUNT(*) FROM reseau.capteur
UNION ALL
SELECT 'Seuils', COUNT(*) FROM reseau.seuil;

-- 2. Vérifier l'héritage des tables de capteurs (12 par table fille attendus)
SELECT 'Température' AS type_capteur, COUNT(*) AS total FROM reseau.capteur_temperature
UNION ALL
SELECT 'Qualité Air', COUNT(*) FROM reseau.capteur_air
UNION ALL
SELECT 'Sonomètre (Bruit)', COUNT(*) FROM reseau.capteur_sonometre;

-- 3. Inspecter les données du type composé (position_station)
SELECT
    code,
    nom,
    wilaya,
    zone,
    (position).latitude AS lat,
    (position).longitude AS lon,
    (position).altitude AS alt
FROM reseau.station
LIMIT 5;

-- 4. Vérifier la répartition des états opérationnels des capteurs
SELECT 
    type_capteur, 
    etat, 
    COUNT(*) AS total
FROM reseau.capteur
GROUP BY type_capteur, etat
ORDER BY type_capteur, etat;