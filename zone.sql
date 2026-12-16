-- Noeud régional (variables :zone et :conn définies par installer.sql)
\i 01_referentiel.sql
\i 02_zone.sql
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
