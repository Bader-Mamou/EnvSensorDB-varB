-- 05 : propagation du référentiel
\c centre
CREATE PUBLICATION pub_referentiel
    FOR TABLE station, capteur, capteur_temperature, capteur_air, capteur_bruit, seuil;
-- Publication et abonnés sont sur le même serveur : les slots sont créés à part
SELECT pg_create_logical_replication_slot('sub_zone1', 'pgoutput');
SELECT pg_create_logical_replication_slot('sub_zone2', 'pgoutput');
SELECT format('host=127.0.0.1 port=%s dbname=centre user=%s password=%s', :'port', :'USER', :'mdp') AS conn \gset

\c zone1
\set zone 1
\set sub sub_zone :zone
CREATE SUBSCRIPTION :sub CONNECTION :'conn' PUBLICATION pub_referentiel
    WITH (create_slot = false, slot_name = :'sub');
-- Attendre la copie initiale du référentiel
DO $$
BEGIN
    FOR i IN 1..300 LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_subscription_rel r JOIN pg_subscription s ON s.oid = r.srsubid
                       JOIN pg_database d ON d.oid = s.subdbid
                       WHERE d.datname = current_database() AND r.srsubstate <> 'r') THEN
            RETURN;
        END IF;
        PERFORM pg_sleep(0.2);
    END LOOP;
    RAISE EXCEPTION 'La réplication du référentiel ne démarre pas';
END $$;
\c zone2
\set zone 2
\set sub sub_zone :zone
CREATE SUBSCRIPTION :sub CONNECTION :'conn' PUBLICATION pub_referentiel
    WITH (create_slot = false, slot_name = :'sub');
-- Attendre la copie initiale du référentiel
DO $$
BEGIN
    FOR i IN 1..300 LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_subscription_rel r JOIN pg_subscription s ON s.oid = r.srsubid
                       JOIN pg_database d ON d.oid = s.subdbid
                       WHERE d.datname = current_database() AND r.srsubstate <> 'r') THEN
            RETURN;
        END IF;
        PERFORM pg_sleep(0.2);
    END LOOP;
    RAISE EXCEPTION 'La réplication du référentiel ne démarre pas';
END $$;
