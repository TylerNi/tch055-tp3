-- =============================================================================
-- TP 3 - Equipe 07
--
-- Auteurs : Michedlore Moi-Meme, Tyler Nichols
-- Date : 01-08-2026
-- Version 1
-- =============================================================================

ALTER SESSION SET NLS_DATE_FORMAT = 'DD-MM-YYYY';
ALTER SESSION SET NLS_TIMESTAMP_FORMAT = 'HH24:MI';

SET SERVEROUTPUT ON

-- =============================================================================
-- Question 1
-- a)

CREATE OR REPLACE TRIGGER trg_verifier_horaire_vol
BEFORE INSERT OR UPDATE OF heure_depart, heure_arrivee ON Vol
FOR EACH ROW
DECLARE
    v_diff          INTERVAL DAY TO SECOND;
    v_total_minutes NUMBER;
BEGIN
    IF :NEW.heure_arrivee <= :NEW.heure_depart THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'L''heure d''arrivee doit etre posterieure a l''heure de depart.'
        );
    END IF;

    v_diff := :NEW.heure_arrivee - :NEW.heure_depart;

    v_total_minutes := EXTRACT(DAY FROM v_diff) * 24 * 60
                     + EXTRACT(HOUR FROM v_diff) * 60
                     + EXTRACT(MINUTE FROM v_diff)
                     + EXTRACT(SECOND FROM v_diff) / 60;

    IF v_total_minutes < 45 THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'La duree du vol doit etre d''au moins 45 minutes.'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_verifier_horaire_vol

-- b)
INSERT INTO Vol (
    num_vol,
    ville_depart,
    ville_arrivee,
    heure_depart,
    heure_arrivee,
    cie_code_activite
)
VALUES (
    'ZZ9999',
    'Montreal',
    'Quebec',
    TO_TIMESTAMP('10:00', 'HH24:MI'),
    TO_TIMESTAMP('10:30', 'HH24:MI'),
    'AC3245Y'
);

ROLLBACK;

-- =============================================================================
-- Question 2
-- a)

CREATE OR REPLACE TRIGGER trg_verifier_nbre_passagers
BEFORE INSERT OR UPDATE OF nbre_passager, immatriculation ON Instance_Vol
FOR EACH ROW
DECLARE
    v_nbre_places Aeronef.nbre_places%TYPE;
BEGIN
    IF :NEW.nbre_passager IS NOT NULL
       AND :NEW.immatriculation IS NOT NULL THEN

        SELECT MAX(nbre_places)
        INTO v_nbre_places
        FROM Aeronef
        WHERE immatriculation = :NEW.immatriculation;

        IF v_nbre_places IS NOT NULL
           AND :NEW.nbre_passager > v_nbre_places THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Le nombre de passagers depasse la capacite de l''aeronef ('
                || v_nbre_places || ' places).'
            );
        END IF;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_verifier_nbre_passagers

-- b)
UPDATE Instance_Vol
SET nbre_passager = 131
WHERE num_vol = 'AC1212'
  AND date_vol = TO_DATE('01-05-2026', 'DD-MM-YYYY');

ROLLBACK;

-- =============================================================================
-- Question 3

CREATE OR REPLACE PROCEDURE lister_vols_compagnie (
    p_nom_cie IN Compagnie.nom_cie%TYPE
)
IS
    v_compagnie_existe NUMBER;
    v_total_passagers  NUMBER := 0;
BEGIN
    SELECT COUNT(*)
    INTO v_compagnie_existe
    FROM Compagnie
    WHERE UPPER(nom_cie) = UPPER(p_nom_cie);

    IF v_compagnie_existe = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'La compagnie "' || p_nom_cie || '" n''existe pas.'
        );
        RETURN;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Compagnie : ' || UPPER(p_nom_cie));
    DBMS_OUTPUT.PUT_LINE(
          RPAD('No vol', 10)
        || RPAD('Date', 12)
        || RPAD('Ville de depart', 32)
        || RPAD('Ville d''arrivee', 32)
        || RPAD('Depart', 10)
        || RPAD('Arrivee', 10)
        || RPAD('Passagers', 10)
    );
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 116, '-'));

    FOR r_vol IN (
        SELECT v.num_vol,
               iv.date_vol,
               v.ville_depart,
               v.ville_arrivee,
               iv.heure_depart_reelle,
               iv.heure_arrivee_reelle,
               iv.nbre_passager
        FROM Compagnie c
        JOIN Vol v
          ON v.cie_code_activite = c.code_activite
        JOIN Instance_Vol iv
          ON iv.num_vol = v.num_vol
        WHERE UPPER(c.nom_cie) = UPPER(p_nom_cie)
        ORDER BY iv.date_vol ASC, iv.heure_depart_reelle ASC
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
              RPAD(TRIM(r_vol.num_vol), 10)
            || RPAD(TO_CHAR(r_vol.date_vol, 'DD-MM-YYYY'), 12)
            || RPAD(r_vol.ville_depart, 32)
            || RPAD(r_vol.ville_arrivee, 32)
            || RPAD(TO_CHAR(r_vol.heure_depart_reelle, 'HH24:MI'), 10)
            || RPAD(TO_CHAR(r_vol.heure_arrivee_reelle, 'HH24:MI'), 10)
            || RPAD(TO_CHAR(NVL(r_vol.nbre_passager, 0)), 10)
        );

        v_total_passagers := v_total_passagers
                           + NVL(r_vol.nbre_passager, 0);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 116, '-'));
    DBMS_OUTPUT.PUT_LINE(
        'Nombre total de passagers : ' || v_total_passagers
    );
END;
/

SHOW ERRORS PROCEDURE lister_vols_compagnie

BEGIN
    lister_vols_compagnie('AIR CANADA');
END;
/

-- =============================================================================
-- Question 4
-- a)

CREATE SEQUENCE seq_num_facture
    START WITH 1000
    INCREMENT BY 1
    NOCYCLE
    NOCACHE;

CREATE OR REPLACE TRIGGER trg_generer_num_facture
BEFORE INSERT ON Facture
FOR EACH ROW
BEGIN
    :NEW.num_facture := seq_num_facture.NEXTVAL;
END;
/

SHOW ERRORS TRIGGER trg_generer_num_facture

-- b)
INSERT INTO Facture (
    date_facturation,
    total_maindoeuvre,
    total_piece,
    taxes,
    id_maintenance
)
VALUES (
    TO_DATE('14-03-2026', 'DD-MM-YYYY'),
    500.00,
    250.00,
    112.31,
    900
);

SELECT num_facture,
       date_facturation,
       total_maindoeuvre,
       total_piece,
       taxes,
       id_maintenance
FROM Facture
WHERE date_facturation = TO_DATE('14-03-2026', 'DD-MM-YYYY')
  AND id_maintenance = 900;

SELECT seq_num_facture.CURRVAL AS num_facture_genere
FROM DUAL;

ROLLBACK;

-- =============================================================================
-- Question 5
-- a)

CREATE OR REPLACE FUNCTION cout_pieces_maintenance (
    p_id_maintenance IN Maintenance.id_maintenance%TYPE
)
RETURN NUMBER
IS
    v_maintenance_existe NUMBER;
    v_cout_pieces        NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_maintenance_existe
    FROM Maintenance
    WHERE id_maintenance = p_id_maintenance;

    IF v_maintenance_existe = 0 THEN
        RETURN NULL;
    END IF;

    SELECT NVL(SUM(p.prix_unitaire), 0)
    INTO v_cout_pieces
    FROM Maintenance_Piece mp
    JOIN Piece p
      ON p.code_piece = mp.code_piece
    WHERE mp.id_maintenance = p_id_maintenance;

    RETURN ROUND(v_cout_pieces, 2);
END;
/

SHOW ERRORS FUNCTION cout_pieces_maintenance

-- b)
SELECT cout_pieces_maintenance(900) AS cout_pieces_900
FROM DUAL;

SELECT cout_pieces_maintenance(999) AS cout_pieces_999
FROM DUAL;

-- =============================================================================
-- Question 6
-- a)

CREATE OR REPLACE FUNCTION cout_maindoeuvre_maintenance (
    p_id_maintenance IN Maintenance.id_maintenance%TYPE
)
RETURN NUMBER
IS
    c_taux_horaire       CONSTANT NUMBER := 89.50;
    v_maintenance_existe NUMBER;
    v_nbre_heures        NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_maintenance_existe
    FROM Maintenance
    WHERE id_maintenance = p_id_maintenance;

    IF v_maintenance_existe = 0 THEN
        RETURN NULL;
    END IF;

    SELECT NVL(SUM(nbre_heures), 0)
    INTO v_nbre_heures
    FROM Intervention
    WHERE id_maintenance = p_id_maintenance;

    RETURN ROUND(v_nbre_heures * c_taux_horaire, 2);
END;
/

SHOW ERRORS FUNCTION cout_maindoeuvre_maintenance

-- b)
SELECT cout_maindoeuvre_maintenance(900) AS cout_maindoeuvre_900
FROM DUAL;

SELECT cout_maindoeuvre_maintenance(999) AS cout_maindoeuvre_999
FROM DUAL;

-- =============================================================================
-- Question 7
-- a)

CREATE OR REPLACE PROCEDURE produire_facture (
    p_id_maintenance IN Maintenance.id_maintenance%TYPE
)
IS
    c_taux_taxes  CONSTANT NUMBER := 0.15;
    v_cout_pieces NUMBER;
    v_cout_mo     NUMBER;
    v_taxes       NUMBER;
    v_total       NUMBER;
    v_num_facture Facture.num_facture%TYPE;
BEGIN
    v_cout_pieces := cout_pieces_maintenance(p_id_maintenance);
    v_cout_mo     := cout_maindoeuvre_maintenance(p_id_maintenance);

    IF v_cout_pieces IS NULL OR v_cout_mo IS NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'La maintenance no ' || p_id_maintenance
            || ' n''existe pas. Aucune facture n''a ete produite.'
        );
        RETURN;
    END IF;

    v_taxes := ROUND((v_cout_pieces + v_cout_mo) * c_taux_taxes, 2);
    v_total := ROUND(v_cout_pieces + v_cout_mo + v_taxes, 2);

    INSERT INTO Facture (
        date_facturation,
        total_maindoeuvre,
        total_piece,
        taxes,
        id_maintenance
    )
    VALUES (
        TRUNC(SYSDATE),
        v_cout_mo,
        v_cout_pieces,
        v_taxes,
        p_id_maintenance
    )
    RETURNING num_facture INTO v_num_facture;

    DBMS_OUTPUT.PUT_LINE(
        'Facture no ' || v_num_facture || ' produite pour la maintenance no '
        || p_id_maintenance || '.'
    );
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Date de facturation', 25) || ': '
        || TO_CHAR(TRUNC(SYSDATE), 'DD-MM-YYYY')
    );
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Cout des pieces', 25) || ': '
        || TO_CHAR(v_cout_pieces, 'FM999990.00') || ' $'
    );
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Cout de la main d''oeuvre', 25) || ': '
        || TO_CHAR(v_cout_mo, 'FM999990.00') || ' $'
    );
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Taxes (15%)', 25) || ': '
        || TO_CHAR(v_taxes, 'FM999990.00') || ' $'
    );
    DBMS_OUTPUT.PUT_LINE(
        RPAD('Total de la facture', 25) || ': '
        || TO_CHAR(v_total, 'FM999990.00') || ' $'
    );
END;
/

SHOW ERRORS PROCEDURE produire_facture

-- b)
BEGIN
    produire_facture(900);
END;
/

SELECT num_facture,
       date_facturation,
       total_maindoeuvre,
       total_piece,
       taxes,
       id_maintenance
FROM Facture
WHERE id_maintenance = 900;

-- Cas d'une maintenance inexistante
BEGIN
    produire_facture(999);
END;
/

ROLLBACK;

-- =============================================================================
-- Question 8

CREATE OR REPLACE PROCEDURE lister_horaires_vol (
    p_num_vol IN Vol.num_vol%TYPE
)
IS
    v_ville_depart        Vol.ville_depart%TYPE;
    v_ville_arrivee       Vol.ville_arrivee%TYPE;
    v_arrivee_planifiee   Vol.heure_arrivee%TYPE;
    v_minutes_planifiees  NUMBER;
    v_retard              NUMBER;
    v_nbre_vols           NUMBER := 0;
BEGIN
    SELECT ville_depart,
           ville_arrivee,
           heure_arrivee
    INTO v_ville_depart,
         v_ville_arrivee,
         v_arrivee_planifiee
    FROM Vol
    WHERE num_vol = p_num_vol;

    v_minutes_planifiees := EXTRACT(HOUR FROM v_arrivee_planifiee) * 60
                          + EXTRACT(MINUTE FROM v_arrivee_planifiee);

    DBMS_OUTPUT.PUT_LINE('La liste des vol : ' || TRIM(p_num_vol));
    DBMS_OUTPUT.PUT_LINE(
        'Ville de depart : ' || v_ville_depart
        || '  -  Ville d''arrivee : ' || v_ville_arrivee
    );
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(
          RPAD('Date du Vol', 12)
       || RPAD('H. Depart Reel', 20)
       || RPAD('H. Arrivee Reel', 20)
       || RPAD('H. Arrivee Planifie', 20)
       || 'Retard(en minutes)'
    );

    FOR r_instance IN (
        SELECT date_vol,
               heure_depart_reelle,
               heure_arrivee_reelle
        FROM Instance_Vol
        WHERE num_vol = p_num_vol
        ORDER BY date_vol ASC
    )
    LOOP
        v_retard := EXTRACT(HOUR FROM r_instance.heure_arrivee_reelle) * 60
                  + EXTRACT(MINUTE FROM r_instance.heure_arrivee_reelle)
                  - v_minutes_planifiees;

        DBMS_OUTPUT.PUT_LINE(
              RPAD(TO_CHAR(r_instance.date_vol, 'DD-MM-YYYY'), 12)
           || RPAD(TO_CHAR(r_instance.heure_depart_reelle, 'HH24:MI'), 20)
           || RPAD(TO_CHAR(r_instance.heure_arrivee_reelle, 'HH24:MI'), 20)
           || RPAD(TO_CHAR(v_arrivee_planifiee, 'HH24:MI'), 20)
           || TO_CHAR(v_retard)
        );

        v_nbre_vols := v_nbre_vols + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Nombre total des vols : ' || v_nbre_vols);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'Le vol "' || TRIM(p_num_vol) || '" n''existe pas.'
        );
END;
/

SHOW ERRORS PROCEDURE lister_horaires_vol

BEGIN
    lister_horaires_vol('AC1212');
END;
/

-- Cas d'un numero de vol inexistant
BEGIN
    lister_horaires_vol('ZZ0000');
END;
/
