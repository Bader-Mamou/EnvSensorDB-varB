# Réseau de capteurs - variante B

## Préparation (une seule fois)
Dans psql : `ALTER SYSTEM SET wal_level = logical;`
Puis redémarrer le service PostgreSQL (Windows : services.msc, service postgresql, Redémarrer).

## Installation
Mettre les CSV et `lots_B.xml` dans `donnees_variante_B/`. Connecté à la base `postgres` :

    \cd 'C:/Users/bader/Desktop/Cabdd/projet'
    \set mdp 'votre_mot_de_passe'
    \i installer.sql

`installer.sql` exécute les scripts 01 à 08 dans l'ordre (ils peuvent aussi être lancés un par un
dans la même session psql). Le dossier `commun/` contient le code partagé entre les bases.

Autre emplacement du XML : `\set xml 'C:/.../lots_B.xml'` avant `\i installer.sql`.
Les bases `centre`, `zone1`, `zone2` ne doivent pas exister : `\i supprimer.sql` les supprime.

## Architecture
- centre : référentiel (publié), `mesure` partitionnée par zone (partitions distantes), `mesure_isolee`
- zone1, zone2 : référentiel complet (abonnement), `mesure` partitionnée par semaine

## Résultats
33 257 mesures intégrées, 717 isolées (total 33 974).
Une mesure d'air incomplète (valeur manquante) ou un nombre à virgule (format invalide) est isolé.

## Démonstration
`\i 09_requetes_rapport.sql`. Les deux insertions invalides doivent échouer. Les suivantes ajoutent des données
(dont une insertion sans zone, redirigée par la partition `mesure_routage` du centre) :
réinstaller avant la soutenance pour retrouver les comptes ci-dessus.
