-- 09 : requêtes du rapport. Les insertions invalides DOIVENT échouer.
\set ON_ERROR_STOP off
\c centre
-- Opérations définies dans la base
SELECT a.code, b.code, fn_distance_km(a.coordonnees, b.coordonnees) AS km
FROM station a JOIN station b ON a.code < b.code ORDER BY km LIMIT 5;
SELECT capteur, instant, temperature AS celsius,
       fn_convertir_temperature(temperature, 'F') AS fahrenheit
FROM mesure WHERE temperature IS NOT NULL ORDER BY instant, capteur LIMIT 5;
SELECT m.capteur, m.instant, s.grandeur, s.borne, s.valeur AS seuil
FROM mesure m JOIN seuil s ON fn_depasse_seuil(m, s)
ORDER BY m.instant, m.capteur LIMIT 5;
-- Lots bruts : lots contenant un capteur donné
SELECT station, envoi FROM v_lot
WHERE 'AL-01-S1' = ANY (xpath('/rs:lot/rs:mesure/rs:capteur/text()', contenu,
      ARRAY[ARRAY['rs','urn:reseau-capteurs:mesures']])::text[])
ORDER BY envoi;
-- Lots bruts : nombre de mesures de chaque lot
SELECT station, envoi, cardinality(xpath('/rs:lot/rs:mesure', contenu,
       ARRAY[ARRAY['rs','urn:reseau-capteurs:mesures']])) AS mesures
FROM v_lot ORDER BY envoi, station;
-- Extrait du rapport XML pour un capteur, en février
SELECT unnest(xpath('//depassement[@capteur="AL-01-S1"]',
       fn_generer_rapport_depassements('2026-02-01', '2026-02-28 23:59:59')));
-- Plan sur une zone et un mois, depuis le centre
EXPLAIN (ANALYZE, VERBOSE) SELECT * FROM mesure
WHERE zone = 2 AND instant >= '2026-02-01' AND instant < '2026-03-01';
\dT
\dD
\d+ capteur
\d capteur_bruit
\d+ mesure
\dRp+
SELECT count(*) FROM mesure;
SELECT count(*) FROM mesure_isolee;
SELECT motif, count(*) FROM mesure_isolee GROUP BY motif ORDER BY 2 DESC;
SELECT capteur, instant, bruit FROM mesure WHERE capteur='TO-02-S1' AND instant='2026-03-10 09:00';
SELECT capteur, instant_brut, motif FROM mesure_isolee WHERE capteur='AL-01-S1' AND instant_brut='2026-03-10T09:00:00';
INSERT INTO mesure (zone,capteur,instant,temperature) VALUES (2,'TO-04-T1','2026-04-15 10:30',12.0);
INSERT INTO mesure (zone,capteur,instant,bruit) VALUES (1,'AL-01-S1','2026-04-15 10:30',-5);
INSERT INTO mesure (zone,capteur,instant,temperature) VALUES (2,'BO-01-T1','2026-04-15 10:30',15.3);
INSERT INTO capteur_bruit (code,station,mise_en_service,etat) VALUES ('BO-01-X9','BO-01','2026-12-09','actif');
SELECT count(*), min(instant), max(instant) FROM mesure WHERE capteur='AL-01-S1' AND bruit>70 AND instant>='2026-02-01' AND instant<'2026-03-01';
EXPLAIN SELECT * FROM mesure WHERE zone=2;
SELECT xml_is_well_formed_document(r::text), (xpath('count(//depassement)',r))[1] FROM (SELECT fn_generer_rapport_depassements('2026-01-01','2026-12-31') r) x;
-- Insertion sans préciser la zone (psql affiche INSERT 0 0 : la ligne est redirigée)
INSERT INTO mesure (capteur, instant, temperature) VALUES ('TO-01-T1', '2026-04-16 10:30', 14.0);
SELECT zone, tableoid::regclass, capteur FROM mesure WHERE capteur='TO-01-T1' AND instant='2026-04-16 10:30';
\c zone2
EXPLAIN (ANALYZE, VERBOSE) SELECT * FROM mesure
WHERE zone = 2 AND instant >= '2026-02-01' AND instant < '2026-03-01';
SELECT tableoid::regclass, capteur, instant, temperature FROM mesure WHERE capteur='BO-01-T1' AND instant='2026-04-15 10:30';
\c zone1
-- la réplication prend une seconde ou deux
SELECT pg_sleep(2);
\dRs
SELECT tableoid::regclass, code, station FROM capteur WHERE code LIKE '%-X9';
\d+ mesure
