\c centre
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
\c zone2
SELECT tableoid::regclass, capteur, instant, temperature FROM mesure WHERE capteur='BO-01-T1' AND instant='2026-04-15 10:30';
\c zone1
-- la réplication prend une seconde ou deux
SELECT pg_sleep(2);
\dRs
SELECT tableoid::regclass, code, station FROM capteur WHERE code LIKE '%-X9';
\d+ mesure
