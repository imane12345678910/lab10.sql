-- =====================================================================
-- Lab 104 (MLIAEdu) : Transactions, concurrence et sécurité
-- SGBD visé : PostgreSQL. À exécuter sur une base de test vide,
-- avec un compte administrateur.
-- Les exemples à deux sessions (concurrence) sont en commentaire.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. Préparation (tables ajoutées pour pouvoir tester les exemples)
-- ---------------------------------------------------------------------
CREATE TABLE comptes (
    id    INT PRIMARY KEY,
    solde NUMERIC(10,2) NOT NULL CHECK (solde >= 0)
);

CREATE TABLE clients (
    id            INT PRIMARY KEY,
    nom           VARCHAR(100),
    dernier_achat TIMESTAMP
);

CREATE TABLE commandes (
    id            SERIAL PRIMARY KEY,
    id_client     INT REFERENCES clients(id),
    montant       NUMERIC(10,2),
    date_commande TIMESTAMP DEFAULT NOW()
);

CREATE TABLE stock (
    id_produit INT PRIMARY KEY,
    quantite   INT NOT NULL CHECK (quantite >= 0)
);

CREATE TABLE produits (
    id   INT PRIMARY KEY,
    prix NUMERIC(10,2)
);

INSERT INTO comptes VALUES (1, 500), (2, 300);
INSERT INTO clients (id, nom) VALUES (1, 'Client test');
INSERT INTO stock VALUES (10, 5);
INSERT INTO produits VALUES (1, 100);

-- ---------------------------------------------------------------------
-- 1. Transaction de base : virement bancaire
-- ---------------------------------------------------------------------
BEGIN;
UPDATE comptes SET solde = solde - 100 WHERE id = 1;
UPDATE comptes SET solde = solde + 100 WHERE id = 2;
COMMIT;
-- En cas d'erreur avant le COMMIT : ROLLBACK;

-- ---------------------------------------------------------------------
-- 2. ACID : exemple d'atomicité
-- ---------------------------------------------------------------------
BEGIN;
INSERT INTO commandes (id_client, montant) VALUES (1, 500);
-- Si la ligne suivante échoue, l'insertion est annulée aussi
UPDATE stock SET quantite = quantite - 1 WHERE id_produit = 10;
COMMIT;

-- ---------------------------------------------------------------------
-- 3. Gestion des erreurs
-- IF ... THEN n'est valide qu'en PL/pgSQL : on utilise un bloc DO.
-- RAISE EXCEPTION annule automatiquement les opérations du bloc.
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_count INT;
BEGIN
    SELECT COUNT(*) INTO v_count FROM clients WHERE id = 1;
    IF v_count = 0 THEN
        RAISE EXCEPTION 'Client introuvable';
    END IF;

    INSERT INTO commandes (id_client, date_commande) VALUES (1, NOW());
    UPDATE clients SET dernier_achat = NOW() WHERE id = 1;
END $$;

-- ---------------------------------------------------------------------
-- 4. Niveaux d'isolation
-- READ UNCOMMITTED < READ COMMITTED < REPEATABLE READ < SERIALIZABLE
-- SET TRANSACTION se place à l'intérieur de la transaction.
-- ---------------------------------------------------------------------
BEGIN;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT solde FROM comptes WHERE id = 1;
COMMIT;

-- 4.1 Dirty read (théorique : PostgreSQL traite READ UNCOMMITTED
--     comme READ COMMITTED, l'anomalie n'y apparaît donc pas)
-- A : BEGIN; SELECT solde FROM comptes WHERE id = 1;  -- ancienne valeur
-- B : BEGIN; UPDATE comptes SET solde = 200 WHERE id = 1;
-- A : SELECT solde FROM comptes WHERE id = 1;         -- lirait 200
-- B : ROLLBACK;                                       -- 200 n'a jamais existé

-- 4.2 Non-repeatable read (READ COMMITTED)
-- A : BEGIN; SELECT solde FROM comptes WHERE id = 1;
-- B : UPDATE comptes SET solde = 150 WHERE id = 1;    -- validé
-- A : SELECT solde FROM comptes WHERE id = 1;         -- valeur différente
-- A : COMMIT;

-- 4.3 Phantom read (possible selon le standard en REPEATABLE READ,
--     mais PostgreSQL l'empêche déjà à ce niveau)
-- A : BEGIN; SELECT * FROM commandes WHERE date_commande > '2023-01-01';
-- B : INSERT INTO commandes (date_commande) VALUES ('2023-02-01');
-- A : SELECT * FROM commandes WHERE date_commande > '2023-01-01';
-- A : COMMIT;

-- ---------------------------------------------------------------------
-- 5. Verrous explicites
-- ---------------------------------------------------------------------
BEGIN;
SELECT * FROM comptes WHERE id = 1 FOR SHARE;    -- verrou partagé
SELECT * FROM comptes WHERE id = 1 FOR UPDATE;   -- verrou exclusif
UPDATE comptes SET solde = solde - 50 WHERE id = 1;
COMMIT;                                          -- libère les verrous

-- ---------------------------------------------------------------------
-- 6. Deadlock (à reproduire avec deux sessions)
-- ---------------------------------------------------------------------
-- A : BEGIN; UPDATE comptes SET solde = solde - 10 WHERE id = 1;
-- B : BEGIN; UPDATE comptes SET solde = solde + 10 WHERE id = 2;
-- A : UPDATE comptes SET solde = solde + 10 WHERE id = 2;  -- attend B
-- B : UPDATE comptes SET solde = solde - 10 WHERE id = 1;  -- deadlock

-- Prévention : toujours accéder aux comptes par id croissant
BEGIN;
UPDATE comptes SET solde = solde - 10 WHERE id = 1;
UPDATE comptes SET solde = solde + 10 WHERE id = 2;
COMMIT;

-- ---------------------------------------------------------------------
-- 7. Bonnes pratiques
-- ---------------------------------------------------------------------
-- Transaction courte : les calculs se font hors transaction
SELECT * FROM produits WHERE id = 1;
BEGIN;
UPDATE produits SET prix = 120 WHERE id = 1;   -- 120 = nouveau prix calculé
COMMIT;

-- Savepoint (à la place des transactions imbriquées)
BEGIN;
SAVEPOINT sp1;
UPDATE stock SET quantite = quantite - 1 WHERE id_produit = 10;
ROLLBACK TO SAVEPOINT sp1;   -- annule seulement depuis sp1
COMMIT;

-- ---------------------------------------------------------------------
-- 8. Utilisateurs et rôles
-- Mots de passe d'exemple : ne jamais publier de vrais mots de passe.
-- ---------------------------------------------------------------------
CREATE USER app_user    WITH PASSWORD 'CHANGE_MOI_1';
CREATE USER report_user WITH PASSWORD 'CHANGE_MOI_2';

CREATE ROLE role_lecteur;
CREATE ROLE role_ecrivain;

GRANT role_lecteur  TO report_user;
GRANT role_ecrivain TO app_user;

-- ---------------------------------------------------------------------
-- 9. Privilèges : GRANT et REVOKE
-- ---------------------------------------------------------------------
GRANT SELECT ON clients TO app_user;
GRANT SELECT, INSERT, UPDATE ON commandes TO app_user;
-- À éviter pour un utilisateur applicatif :
-- GRANT DELETE ON commandes TO app_user;
REVOKE INSERT ON commandes FROM app_user;

GRANT USAGE ON SCHEMA public TO app_user;
CREATE SCHEMA app_schema;
GRANT CREATE ON SCHEMA app_schema TO app_user;

-- ---------------------------------------------------------------------
-- 10. Stratégie de sécurité
-- ---------------------------------------------------------------------
CREATE USER app_prod    WITH PASSWORD 'CHANGE_MOI_3';
CREATE USER backup_user WITH PASSWORD 'CHANGE_MOI_4';

-- À activer seulement si la base prod_db existe :
-- GRANT CONNECT ON DATABASE prod_db TO app_prod;
-- GRANT CONNECT ON DATABASE prod_db TO backup_user;

GRANT USAGE ON SCHEMA public TO app_prod;
GRANT SELECT, INSERT, UPDATE ON clients, commandes TO app_prod;
GRANT USAGE ON SEQUENCE commandes_id_seq TO app_prod;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO backup_user;

-- ---------------------------------------------------------------------
-- 11. Vérification des privilèges
-- ---------------------------------------------------------------------
SELECT grantee, privilege_type
FROM information_schema.table_privileges
WHERE table_name = 'comptes';

-- Rôles d'un utilisateur (requête du cours corrigée avec une jointure)
SELECT r.rolname
FROM pg_auth_members m
JOIN pg_roles r ON r.oid = m.roleid
WHERE m.member = 'app_user'::regrole;

-- Équivalent MySQL :
-- SHOW GRANTS FOR 'app_user'@'%';
