# Runbook de mise en préproduction et en production

Ce document clôt l’étape 6 du plan backend. Il ne crée ni ne démarre aucune
infrastructure : il décrit les contrôles à exécuter sur des environnements
provisionnés par l’exploitant.

## 1. Contrôles locaux avant tout déploiement

Depuis `backend/` :

```sh
scripts/release_check.sh
```

Le script vérifie la syntaxe des scripts, compile le code, exécute `pytest`,
lance Ruff si les dépendances de développement sont installées et valide
Docker Compose lorsque `backend/.env` existe. Il doit se terminer sans erreur.

Une fois l’API démarrée sur un environnement de test, un parcours HTTP complet
peut être rejoué (il crée ses propres comptes et boutiques de test) :

```sh
.venv/bin/python scripts/release_smoke.py --base-url https://api-preprod.example.com/api/v1
```

Ne pas lancer ce parcours contre la production : il génère des données de test.

Les scénarios automatisés couvrent l’isolation entre boutiques, les permissions
par rôle, une vente avec stock insuffisant, une vente à crédit, un remboursement
partiel, le rejet d’un remboursement trop élevé, les doublons d’idempotence, les
erreurs partielles de synchronisation et l’absence de secrets dans les journaux.

## 2. Provisionner les environnements

Pour la préproduction et la production, prévoir séparément :

- une base PostgreSQL dédiée, avec un compte à privilèges minimaux, TLS et
  sauvegardes activées ;
- un secret `JWT_SECRET_KEY` aléatoire d’au moins 32 caractères, distinct par
  environnement ;
- un nom de domaine et un certificat TLS (Let’s Encrypt ou équivalent) ;
- un utilisateur système dédié à l’API et aux tâches planifiées ;
- les origines Flutter Web dans `CORS_ORIGINS` si l’application web est utilisée.

Copier `backend/.env.preproduction.example` vers `backend/.env` sur la machine
cible, puis remplacer toutes les valeurs `USER`, `PASSWORD`, `DB_HOST`,
`replace-*` et le secret JWT. Ne jamais réutiliser le `.env` de développement.

## 3. Vérifier les migrations sur une base jetable

Créer une base PostgreSQL vide et jetable, distincte de la préproduction et de
la production. Puis, depuis `backend/` :

```sh
MIGRATION_TEST_DATABASE_URL='postgresql+psycopg://user:password@host:5432/db_jetable' \
MIGRATION_TEST_LOAD_SCHEMA=yes \
CONFIRM_DISPOSABLE_MIGRATION_DB=yes \
scripts/verify_migrations.sh
```

`MIGRATION_TEST_LOAD_SCHEMA=yes` charge `sql/schema.sql` dans la base vide, retire
`audit_logs` pour reproduire une base d’avant l’étape 1, applique
`alembic upgrade head`, puis exige `alembic check` sans différence. Le script
refuse une base dont l’URL correspond à `DATABASE_URL`. Sans
`MIGRATION_TEST_LOAD_SCHEMA=yes`, la base doit déjà contenir le schéma initial.

Appliquer ensuite les migrations à la préproduction uniquement après une
sauvegarde vérifiée :

```sh
DATABASE_URL='postgresql+psycopg://...' alembic upgrade head
```

## 4. Vérifier sauvegarde et restauration

Créer une sauvegarde :

```sh
scripts/backup_postgres.sh
```

Le fichier est écrit dans `backend/backups/` avec le mode `0600`. Le conserver
chiffré hors du serveur selon la politique de rétention. Le script exige un
`pg_dump` de la même version majeure que le serveur, car un client plus récent
peut produire un dump non restaurable par le serveur. Le cas échéant, installer
le paquet client correspondant ; `ALLOW_PG_VERSION_MISMATCH=yes` ne doit servir
qu’après un test de restauration réussi.

Créer une seconde base vide et jetable, distincte de la source, puis vérifier la
restauration :

```sh
BACKUP_FILE=backups/boutik-faso-....dump \
BACKUP_VERIFY_HOST=... BACKUP_VERIFY_DB=... \
BACKUP_VERIFY_USER=... BACKUP_VERIFY_PASSWORD=... \
CONFIRM_EMPTY_DISPOSABLE_DB=yes \
scripts/verify_backup_restore.sh
```

Le script refuse le nom de la base source, restaure en une transaction et
contrôle la présence des tables `users`, `merchants`, `products` et `sales`.
Il vérifie aussi que `pg_restore` partage la version majeure du serveur cible.
Détruire ensuite la base jetable.

## 5. Déployer l’API

1. Construire et démarrer les services avec le `.env` de l’environnement cible.
2. Vérifier `GET /api/v1/health/live` puis `GET /api/v1/health/ready`.
3. Vérifier que `/docs` et `/redoc` sont désactivés lorsque `APP_ENV` vaut
   `preproduction` ou `production`.
4. Installer le modèle Nginx après avoir remplacé le domaine et les chemins TLS ;
   vérifier la redirection HTTP vers HTTPS et les en-têtes de sécurité.
5. Installer les unités systemd après avoir remplacé l’utilisateur et le chemin :
   sauvegarde quotidienne, contrôle de santé chaque minute et alerte locale.
6. Vérifier que les journaux JSON ne contiennent ni corps, ni en-têtes, ni jeton,
   ni paramètre de requête.

## 6. Pilote en préproduction

Exécuter d’abord le parcours automatisé sur l’API de préproduction :

```sh
.venv/bin/python scripts/release_smoke.py --base-url https://api-preprod.example.com/api/v1
```

Il couvre l’inscription, la boutique, le catalogue, une vente espèces,
une vente à crédit, un remboursement partiel, le refus d’un remboursement trop
élevé, l’idempotence d’une vente, le tableau de bord, le reçu, l’isolation entre
boutiques et une synchronisation hors ligne rejouée.

Avec un compte pilote, valider ensuite au minimum :

- création de compte, connexion, renouvellement et révocation de session ;
- création d’une boutique et bascule entre deux boutiques ;
- impossibilité de lire ou modifier les données d’une autre boutique ;
- permissions propriétaire, gestionnaire, caissier et gestionnaire de stock ;
- création de produit, import CSV, photo privée et mouvement de stock ;
- vente espèces, vente mobile money, vente à crédit et reçu ;
- refus d’une vente qui rendrait le stock négatif ;
- remboursement partiel, remboursement trop élevé refusé et solde recalculé ;
- reprise d’une vente et d’un remboursement avec la même clé d’idempotence ;
- synchronisation après coupure réseau, conflit de fiche et erreur partielle ;
- tableau de bord, rapports et export CSV cohérents avec les opérations saisies.

Consigner les résultats et corriger tout écart avant de promouvoir en production.

## 7. Supervision et assistance

En cas d’incident, relever :

- l’heure et le fuseau ;
- `X-Request-ID` renvoyé par l’API ;
- le statut de `GET /api/v1/health/ready` ;
- les journaux JSON récents via journald, sans copier de secret ni de donnée
  personnelle ;
- l’état de PostgreSQL et la dernière sauvegarde disponible.

Escalader à l’exploitant si la base est indisponible, si les migrations ont
échoué, si une sauvegarde est absente ou si l’intégrité des ventes, du stock ou
des crédits est douteuse. Ne jamais manipuler directement les tables métier sans
sauvegarde préalable.

## 8. Retour arrière

1. Arrêter l’API et les tâches planifiées.
2. Conserver les journaux et l’identifiant de la version déployée.
3. Restaurer la dernière sauvegarde vérifiée ou redéployer la version précédente
   de l’image si le schéma est compatible.
4. Ne pas exécuter de `downgrade` sur la production sans validation explicite :
   préférer la restauration de sauvegarde.
5. Redémarrer, vérifier `/health/ready`, puis surveiller les journaux et les
   indicateurs métier.

## 9. Critères de passage en production

- `scripts/release_check.sh` sans erreur ;
- migration et `alembic check` validés sur base jetable ;
- sauvegarde et restauration validées sur base jetable ;
- pilote de préproduction terminé sans anomalie bloquante ;
- TLS, redirection HTTPS, journaux et supervision actifs ;
- dernier dump vérifié et conservé hors du serveur ;
- fenêtre de déploiement et responsable d’astreinte identifiés.
