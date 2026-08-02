-- =============================================================================
-- TP 3
--
-- Auteurs :
-- Date :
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


-- =============================================================================
-- Question 6


-- =============================================================================
-- Question 7


-- =============================================================================
-- Question 8
