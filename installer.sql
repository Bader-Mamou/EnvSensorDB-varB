-- Installation complète : exécute les scripts 01 à 08 dans l'ordre
-- \set mdp 'votre_mot_de_passe'
-- \i installer.sql
\ir 01_schema.sql
\ir 02_fonctions.sql
\ir 03_referentiel.sql
\ir 04_zones.sql
\ir 05_replication.sql
\ir 06_distribution.sql
\ir 07_ingestion_xml.sql
\ir 08_rapport_xml.sql
