-- Supprime les 3 bases. Connecté à la base postgres. Des erreurs « n'existe pas » sont sans gravité.
\set ON_ERROR_STOP off
\c zone1
DROP SUBSCRIPTION IF EXISTS sub_zone1;
\c zone2
DROP SUBSCRIPTION IF EXISTS sub_zone2;
\c postgres
DROP DATABASE IF EXISTS zone1 WITH (FORCE);
DROP DATABASE IF EXISTS zone2 WITH (FORCE);
DROP DATABASE IF EXISTS centre WITH (FORCE);
