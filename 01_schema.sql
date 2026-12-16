-- 01 : vérifications, création des trois bases et du schéma du référentiel
-- A lancer depuis la racine du projet, connecté à la base postgres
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
\ir commun/referentiel.sql
\c zone1
\ir commun/referentiel.sql
\c zone2
\ir commun/referentiel.sql
