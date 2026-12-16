-- 03 : centre - mesure partitionnée par zone (partitions distantes)
CREATE TABLE mesure (
    zone        SMALLINT    NOT NULL,
    capteur     VARCHAR(20) NOT NULL,
    instant     TIMESTAMP   NOT NULL,
    temperature d_temperature,
    air         qualite_air,
    bruit       d_bruit
) PARTITION BY LIST (zone);

CREATE EXTENSION postgres_fdw;

CREATE SERVER serveur_zone1 FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host '127.0.0.1', port :'port', dbname 'zone1');
CREATE USER MAPPING FOR CURRENT_USER SERVER serveur_zone1 OPTIONS (user :'USER', password :'mdp');
CREATE FOREIGN TABLE mesure_zone1 PARTITION OF mesure FOR VALUES IN (1)
    SERVER serveur_zone1 OPTIONS (schema_name 'reseau', table_name 'mesure');

CREATE SERVER serveur_zone2 FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host '127.0.0.1', port :'port', dbname 'zone2');
CREATE USER MAPPING FOR CURRENT_USER SERVER serveur_zone2 OPTIONS (user :'USER', password :'mdp');
CREATE FOREIGN TABLE mesure_zone2 PARTITION OF mesure FOR VALUES IN (2)
    SERVER serveur_zone2 OPTIONS (schema_name 'reseau', table_name 'mesure');

CREATE TABLE mesure_isolee (
    lot          TEXT,
    capteur      TEXT,
    instant_brut TEXT,     -- texte : l'instant peut être invalide
    brut         TEXT,
    motif        TEXT NOT NULL
);
