-----------------------------------------------------------------
/* =================================================================
   SCRIPT 04 : Fonctions et Opérations Métier en Base (Étape 3.1)
   Variante B : Distance, Conversion d'unités et Contrôle de seuils
   ================================================================= */



/* 1. Calcul de la distance en km entre deux positions (Formule d'Haversine) */
CREATE OR REPLACE FUNCTION reseau.fn_distance_km(
    pos1 reseau.type_position,
    pos2 reseau.type_position
) RETURNS NUMERIC AS $$
DECLARE
    lat1 NUMERIC;
    lon1 NUMERIC;
    lat2 NUMERIC;
    lon2 NUMERIC;
    dlat NUMERIC;
    dlon NUMERIC;
    a NUMERIC;
    c NUMERIC;
    r CONSTANT NUMERIC := 6371.0; /* Rayon moyen de la Terre en km */
BEGIN
    IF pos1 IS NULL OR pos2 IS NULL THEN
        RETURN NULL;
    END IF;

    /* Conversion des degrés en radians */
    lat1 := radians((pos1).latitude);
    lon1 := radians((pos1).longitude);
    lat2 := radians((pos2).latitude);
    lon2 := radians((pos2).longitude);

    dlat := lat2 - lat1;
    dlon := lon2 - lon1;

    a := sin(dlat / 2.0)^2 + cos(lat1) * cos(lat2) * sin(dlon / 2.0)^2;
    c := 2.0 * atan2(sqrt(a), sqrt(1.0 - a));

    RETURN ROUND((r * c)::numeric, 3);
END;
$$ LANGUAGE plpgsql IMMUTABLE;


/* 2. Conversion de température (°C vers Fahrenheit 'F' ou Kelvin 'K') */
CREATE OR REPLACE FUNCTION reseau.fn_convertir_temperature(
    valeur_celsius NUMERIC,
    unite_cible VARCHAR
) RETURNS NUMERIC AS $$
BEGIN
    IF valeur_celsius IS NULL THEN
        RETURN NULL;
    END IF;

    IF UPPER(unite_cible) IN ('F', 'FAHRENHEIT') THEN
        RETURN ROUND(((valeur_celsius * 9.0 / 5.0) + 32.0)::numeric, 2);
    ELSIF UPPER(unite_cible) IN ('K', 'KELVIN') THEN
        RETURN ROUND((valeur_celsius + 273.15)::numeric, 2);
    ELSIF UPPER(unite_cible) IN ('C', 'CELSIUS') THEN
        RETURN valeur_celsius;
    ELSE
        RAISE EXCEPTION 'Unité cible inconnue : %. Utiliser C, F ou K.', unite_cible;
    END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;


/* 3. Test de dépassement d'un seuil (Borne min ou max) */
CREATE OR REPLACE FUNCTION reseau.fn_tester_depassement_seuil(
    valeur_mesure NUMERIC,
    valeur_seuil NUMERIC,
    type_borne VARCHAR
) RETURNS BOOLEAN AS $$
BEGIN
    IF valeur_mesure IS NULL OR valeur_seuil IS NULL THEN
        RETURN FALSE;
    END IF;

    IF LOWER(type_borne) IN ('max', 'maximum', 'sup') THEN
        RETURN valeur_mesure > valeur_seuil;
    ELSIF LOWER(type_borne) IN ('min', 'minimum', 'inf') THEN
        RETURN valeur_mesure < valeur_seuil;
    ELSE
        RAISE EXCEPTION 'Type de borne invalide : %. Utiliser max ou min.', type_borne;
    END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;