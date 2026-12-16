-- Depuis la racine du projet, avec psql, connecté à la base postgres :
--   \set mdp 'votre_mot_de_passe'
--   \i installer.sql
\set ON_ERROR_STOP on
\encoding UTF8
\if :{?mdp}
\else
  \prompt 'Mot de passe PostgreSQL : ' mdp
\endif
\if :{?xml}
\else
  \set xml 'C:/Users/bader/Desktop/Cabdd/projet/donnees_variante_B/lots_B.xml'
\endif
SELECT current_setting('port') AS port,
       current_setting('wal_level') = 'logical' AS logique \gset
\if :logique
\else
  DO $$ BEGIN RAISE EXCEPTION 'wal_level doit valoir logical (voir README), puis redémarrer PostgreSQL'; END $$;
\endif

CREATE DATABASE centre ENCODING 'UTF8' TEMPLATE template0;
CREATE DATABASE zone1  ENCODING 'UTF8' TEMPLATE template0;
CREATE DATABASE zone2  ENCODING 'UTF8' TEMPLATE template0;

\c centre
\encoding UTF8
\i 01_referentiel.sql
\i 04_fonctions.sql
\i 05_import_csv.sql
CREATE PUBLICATION pub_referentiel
    FOR TABLE station, capteur, capteur_temperature, capteur_air, capteur_bruit, seuil;
-- Publication et abonnés sont sur le même serveur : les slots sont créés à part
SELECT pg_create_logical_replication_slot('sub_zone1', 'pgoutput');
SELECT pg_create_logical_replication_slot('sub_zone2', 'pgoutput');
SELECT format('host=127.0.0.1 port=%s dbname=centre user=%s password=%s', :'port', :'USER', :'mdp') AS conn \gset

\c zone1
\encoding UTF8
\set zone 1
\i zone.sql
\c zone2
\encoding UTF8
\set zone 2
\i zone.sql

\c centre
\encoding UTF8
\i 03_centre.sql
\i 06_ingestion_xml.sql
\i 07_rapport_xml.sql
CALL sp_charger_lot_xml(pg_read_file(:'xml')::xml, 'lots_B.xml');
ANALYZE;
SELECT (SELECT count(*) FROM mesure) AS integrees, (SELECT count(*) FROM mesure_isolee) AS isolees;
