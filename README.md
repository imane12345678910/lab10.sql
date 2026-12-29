# Lab 104 : Transactions, concurrence et sécurité SQL

Lab réalisé sur la plateforme MLIAEdu. Le code est dans `lab104_transactions.sql` (PostgreSQL).

## Étapes

0. **Préparation** : création des tables de test (`comptes`, `clients`, `commandes`, `stock`, `produits`).
1. **Transactions** : virement bancaire avec `BEGIN`, `COMMIT`, `ROLLBACK`.
2. **ACID** : Atomicité, Cohérence, Isolation, Durabilité.
3. **Gestion des erreurs** : vérification préalable et `RAISE EXCEPTION` dans un bloc PL/pgSQL.
4. **Niveaux d'isolation** : Read Uncommitted, Read Committed, Repeatable Read, Serializable, et les anomalies (dirty read, non-repeatable read, phantom read).
5. **Verrous** : partagé (`FOR SHARE`), exclusif (`FOR UPDATE`), intentionnel ; niveaux table, page et ligne.
6. **Deadlocks** : exemple et prévention (ordre d'accès, transactions courtes, timeouts).
7. **Bonnes pratiques** : transactions courtes, `SAVEPOINT`, minimum de verrous.
8. **Utilisateurs et rôles** : `CREATE USER`, `CREATE ROLE`, principe du moindre privilège.
9. **Privilèges** : `GRANT`, `REVOKE`, droits sur les schémas.
10. **Stratégie de sécurité** : comptes applicatif et backup, mots de passe forts, SSL/TLS, audit.
11. **Audit** : consultation des privilèges et des rôles.

## Exécution

```bash
psql -d ma_base_test -f lab104_transactions.sql
```

- Utiliser une base vide et un compte administrateur.
- Les utilisateurs et rôles existent au niveau du serveur : les supprimer avant de relancer le script.
- Les exemples de concurrence sont en commentaire : les lancer dans deux sessions séparées.
- Remplacer les mots de passe `CHANGE_MOI_*` sans publier les vrais.

## Remarques

- PostgreSQL n'autorise pas les dirty reads, même en `READ UNCOMMITTED`.
- En `REPEATABLE READ`, PostgreSQL empêche aussi les phantom reads.
- Le niveau par défaut de MySQL (InnoDB) est `REPEATABLE READ`, celui de PostgreSQL est `READ COMMITTED`.
