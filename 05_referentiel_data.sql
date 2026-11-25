/* =================================================================
   SCRIPT 05 : Insertion du Référentiel (Stations, Capteurs, Seuils)
   Variante B : Alger, Blida, Tizi Ouzou, Bouira
   ================================================================= */

/* 1. Table des Seuils d'Alerte */

CREATE TABLE reseau.seuil (
    id SERIAL PRIMARY KEY,
    type_capteur VARCHAR(20) NOT NULL,
    grandeur VARCHAR(20) NOT NULL,
    borne VARCHAR(10) NOT NULL CHECK (borne IN ('min', 'max')),
    valeur NUMERIC(8,2) NOT NULL,
    unite VARCHAR(20) NOT NULL
);

/* 2. Insertion des 12 Stations */
INSERT INTO reseau.station (code, nom, wilaya, zone, position) VALUES
    ('AL-01', 'Alger Zone industrielle', 'Alger', 1, (36.7798, 3.0357, 60)::reseau.position_station),
    ('AL-02', 'Alger Gare', 'Alger', 1, (36.7819, 3.0461, 40)::reseau.position_station),
    ('AL-03', 'Alger Aéroport', 'Alger', 1, (36.7481, 3.0541, 14)::reseau.position_station),
    ('BL-01', 'Blida Zone industrielle', 'Blida', 1, (36.5044, 2.8042, 300)::reseau.position_station),
    ('BL-02', 'Blida Université', 'Blida', 1, (36.447, 2.8061, 265)::reseau.position_station),
    ('BL-03', 'Blida Centre', 'Blida', 1, (36.5016, 2.8181, 258)::reseau.position_station),
    ('TO-01', 'Tizi Ouzou Centre', 'Tizi Ouzou', 2, (36.7334, 4.0413, 233)::reseau.position_station),
    ('TO-02', 'Tizi Ouzou Aéroport', 'Tizi Ouzou', 2, (36.7403, 4.0809, 174)::reseau.position_station),
    ('TO-03', 'Tizi Ouzou Port', 'Tizi Ouzou', 2, (36.7476, 4.0412, 200)::reseau.position_station),
    ('BO-01', 'Bouira Université', 'Bouira', 2, (36.3831, 3.8973, 541)::reseau.position_station),
    ('BO-02', 'Bouira Port', 'Bouira', 2, (36.3898, 3.8709, 548)::reseau.position_station),
    ('BO-03', 'Bouira Aéroport', 'Bouira', 2, (36.3944, 3.929, 496)::reseau.position_station)
ON CONFLICT (code) DO NOTHING;

/* 3. Insertion des 36 Capteurs dans les sous-tables héritantes */

/* Capteurs Température */
INSERT INTO reseau.capteur_temperature (code, station_code, type_capteur, date_mise_service, date_retrait, etat) VALUES
    ('AL-01-T1', 'AL-01', 'temperature', '2025-03-14', NULL, 'actif'),
    ('AL-02-T1', 'AL-02', 'temperature', '2025-10-21', NULL, 'actif'),
    ('AL-03-T1', 'AL-03', 'temperature', '2025-11-08', NULL, 'actif'),
    ('BL-01-T1', 'BL-01', 'temperature', '2025-04-02', NULL, 'actif'),
    ('BL-02-T1', 'BL-02', 'temperature', '2025-05-08', NULL, 'actif'),
    ('BL-03-T1', 'BL-03', 'temperature', '2025-07-11', NULL, 'actif'),
    ('TO-01-T1', 'TO-01', 'temperature', '2025-08-12', NULL, 'actif'),
    ('TO-02-T1', 'TO-02', 'temperature', '2025-06-19', NULL, 'actif'),
    ('TO-03-T1', 'TO-03', 'temperature', '2025-04-10', NULL, 'actif'),
    ('BO-01-T1', 'BO-01', 'temperature', '2025-03-01', NULL, 'actif'),
    ('BO-02-T1', 'BO-02', 'temperature', '2025-04-07', NULL, 'actif'),
    ('BO-03-T1', 'BO-03', 'temperature', '2025-10-13', NULL, 'actif')
ON CONFLICT (code) DO NOTHING;

/* Capteurs Qualité de l'Air */
INSERT INTO reseau.capteur_air (code, station_code, type_capteur, date_mise_service, date_retrait, etat) VALUES
    ('AL-01-A1', 'AL-01', 'air', '2025-10-28', NULL, 'actif'),
    ('AL-02-A1', 'AL-02', 'air', '2025-11-07', NULL, 'actif'),
    ('AL-03-A1', 'AL-03', 'air', '2025-07-15', NULL, 'actif'),
    ('BL-01-A1', 'BL-01', 'air', '2025-09-09', NULL, 'actif'),
    ('BL-02-A1', 'BL-02', 'air', '2025-06-14', NULL, 'actif'),
    ('BL-03-A1', 'BL-03', 'air', '2025-10-25', NULL, 'actif'),
    ('TO-01-A1', 'TO-01', 'air', '2025-09-06', NULL, 'actif'),
    ('TO-02-A1', 'TO-02', 'air', '2025-08-01', NULL, 'actif'),
    ('TO-03-A1', 'TO-03', 'air', '2025-05-09', NULL, 'actif'),
    ('BO-01-A1', 'BO-01', 'air', '2025-05-12', NULL, 'actif'),
    ('BO-02-A1', 'BO-02', 'air', '2026-02-02', NULL, 'actif'),
    ('BO-03-A1', 'BO-03', 'air', '2025-03-12', NULL, 'actif')
ON CONFLICT (code) DO NOTHING;

/* Capteurs Sonomètre (Variante B) */
INSERT INTO reseau.capteur_sonometre (code, station_code, type_capteur, date_mise_service, date_retrait, etat) VALUES
    ('AL-01-S1', 'AL-01', 'sonometre', '2025-10-02', NULL, 'actif'),
    ('AL-02-S1', 'AL-02', 'sonometre', '2025-09-11', NULL, 'actif'),
    ('AL-03-S1', 'AL-03', 'sonometre', '2025-10-28', NULL, 'actif'),
    ('BL-01-S1', 'BL-01', 'sonometre', '2025-03-06', NULL, 'actif'),
    ('BL-02-S1', 'BL-02', 'sonometre', '2025-06-10', NULL, 'actif'),
    ('BL-03-S1', 'BL-03', 'sonometre', '2025-06-12', NULL, 'actif'),
    ('TO-01-S1', 'TO-01', 'sonometre', '2025-06-18', NULL, 'actif'),
    ('TO-02-S1', 'TO-02', 'sonometre', '2025-04-22', NULL, 'actif'),
    ('TO-03-S1', 'TO-03', 'sonometre', '2025-10-23', NULL, 'actif'),
    ('BO-01-S1', 'BO-01', 'sonometre', '2025-10-15', NULL, 'actif'),
    ('BO-02-S1', 'BO-02', 'sonometre', '2025-03-02', '2026-03-17', 'hors_service'),
    ('BO-03-S1', 'BO-03', 'sonometre', '2025-06-17', NULL, 'actif')
ON CONFLICT (code) DO NOTHING;

/* 4. Insertion des Seuils réglementaires */
INSERT INTO reseau.seuil (type_capteur, grandeur, borne, valeur, unite) VALUES
    ('temperature', 'valeur', 'min', 0.0, '°C'),
    ('temperature', 'valeur', 'max', 35.0, '°C'),
    ('air', 'pm25', 'max', 25.0, 'µg/m3'),
    ('air', 'pm10', 'max', 50.0, 'µg/m3'),
    ('air', 'no2', 'max', 100.0, 'µg/m3'),
    ('bruit', 'niveau', 'max', 70.0, 'dB(A)');