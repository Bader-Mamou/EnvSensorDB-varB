-- 03 : import des CSV dans le centre (répliqués ensuite vers les zones)
\c centre
CREATE TEMP TABLE t_station (code TEXT, nom TEXT, wilaya TEXT, zone INT,
    latitude NUMERIC, longitude NUMERIC, altitude_m NUMERIC);
\copy t_station FROM 'donnees_variante_B/stations_B.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
INSERT INTO station
SELECT code, nom, wilaya, zone, ROW(latitude, longitude, altitude_m)::position_station FROM t_station;

CREATE TEMP TABLE t_capteur (code TEXT, station TEXT, type TEXT,
    mise_en_service DATE, date_retrait DATE, etat TEXT);
\copy t_capteur FROM 'donnees_variante_B/capteurs_B.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
INSERT INTO capteur_temperature SELECT code, station, mise_en_service, date_retrait, etat FROM t_capteur WHERE type = 'temperature';
INSERT INTO capteur_air SELECT code, station, mise_en_service, date_retrait, etat FROM t_capteur WHERE type = 'air';
INSERT INTO capteur_bruit SELECT code, station, mise_en_service, date_retrait, etat FROM t_capteur WHERE type = 'bruit';

\copy seuil FROM 'donnees_variante_B/seuils_B.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
DROP TABLE t_station, t_capteur;

-- Signaler un nom de grandeur que le rapport ne reconnaîtrait pas
DO $$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT type_capteur, grandeur FROM reseau.seuil
             WHERE (type_capteur, grandeur) NOT IN (('temperature','valeur'), ('air','pm25'),
                   ('air','pm10'), ('air','no2'), ('bruit','niveau'))
    LOOP
        RAISE WARNING 'Seuil non reconnu : type %, grandeur %', r.type_capteur, r.grandeur;
    END LOOP;
END $$;
