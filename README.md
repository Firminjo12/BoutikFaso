# Boutik Faso

Boutik Faso est une application de gestion destinée aux commerçants. Elle permet de gérer les produits et le stock, d’enregistrer les ventes payées immédiatement ou à crédit, de suivre les clients et leurs remboursements, et de consulter les dépenses et les indicateurs de la boutique.

L’application n’est pas une boutique en ligne : elle ne propose ni commande en ligne, ni panier destiné aux acheteurs, ni livraison. Les ventes sont enregistrées par le commerçant depuis la caisse.

L’interface Flutter est conçue pour mobile et ordinateur.

## Fonctionnalités de l’application actuelle

- Tableau de bord avec activité du jour, ventes, dettes et alertes de stock.
- Catalogue des produits, catégories, recherche et photo de produit.
- Suivi du stock : entrées, sorties, pertes et seuils d’alerte.
- Caisse, panier, validation de vente et reçu.
- Ventes payées en espèces ou mobile money, et ventes à crédit rattachées à un client.
- Fiches clients, soldes dus, historique et remboursements partiels.
- Saisie et suivi des dépenses.
- Affichage adapté aux écrans mobiles et desktop.

## Stack technique

| Technologie | Rôle |
|---|---|
| Flutter et Dart | Application mobile, web et ordinateur |
| GetX | Navigation, état d’écran et injection des contrôleurs |
| Dio | Appels à l’API, session et envoi des photos |
| flutter_secure_storage | Session, copie locale des données et file d’attente hors ligne |

Le serveur (Django, PostgreSQL) est dans un autre dépôt, `boutikfaso_serv`.

## État actuel et limites

L’application est reliée au serveur : comptes, dossier boutique, catalogue, stock, ventes, clients, dépenses, notifications et profil. Sans connexion, les opérations sont gardées sur l’appareil puis envoyées au retour du réseau, sans doublon.

- Google et Facebook fonctionnent sur Android et sur le web, une fois configurés (voir plus bas). Ailleurs (Linux, Windows, macOS, iOS), le bouton indique qu’il n’est pas disponible.
- Un compte ouvert avec Google ou Facebook n’a pas de mot de passe, donc pas de connexion hors ligne après une déconnexion.
- Les menus suivent le rôle : caissier, gestionnaire de stock, gérant ou propriétaire. Le serveur reste seul à contrôler les droits.

## Architecture Flutter

L’application suit une organisation **Feature-First**. Chaque domaine regroupe ses écrans, contrôleurs, modèles et bindings.

```text
lib/
├── app.dart
├── main.dart
├── core/
│   ├── api/              # Client HTTP, chargement des données, hors ligne et synchronisation
│   ├── navigation/       # Navigation adaptée à la taille de l’écran
│   ├── routes/           # Routes GetX
│   ├── theme/            # Thème et palette
│   ├── utils/            # Fonctions communes
│   └── widgets/          # Composants communs
└── modules/              # auth, home, shop, products, stock, cashier, sales, clients,
                          # expenses, notifications, sync, menu, welcome, shared
```

Les droits, les prix et le stock définitifs sont toujours vérifiés par le serveur.

## Prérequis

- Flutter et Dart compatibles avec la contrainte du SDK définie dans `pubspec.yaml`.
- Pour lancer sur Linux desktop : outils de compilation Flutter desktop et bibliothèques de développement GTK requis par Flutter.

## Démarrer l’application

Lancer d’abord le serveur, dans le projet `boutikfaso_serv` :

```sh
docker compose up -d db
source .venv/bin/activate
python manage.py runserver
```

Puis, à la racine de ce projet :

```sh
./dev.sh                                 # serveur local, port 8000
./dev.sh -d chrome                       # version web
./dev.sh --local                         # démonstration, sans serveur
./dev.sh --api=http://192.168.1.10:8000  # vrai téléphone, sur le même réseau
```

Pour un vrai téléphone, lancer le serveur avec `python manage.py runserver 0.0.0.0:8000` et ajouter l’adresse de l’ordinateur à `DJANGO_ALLOWED_HOSTS` dans son `.env`.

`flutter run -d chrome` marche aussi : il parle au serveur local.

## Connexion Google et Facebook

Les identifiants publics de Google et Facebook sont dans l’application. `.env` (copié de `.env.example`) sert à les remplacer et à donner le jeton client Facebook, nécessaire sur Android ; `./dev.sh` le lit tout seul. Ne jamais y mettre la clé secrète de Facebook.

**Google, Android** : dans la console Firebase, ajouter une application Android avec le paquet `com.example.boutik_faso` et l’empreinte SHA-1 de la clé de signature :

```sh
keytool -J-Duser.language=en -list -v -keystore ~/.android/debug.keystore -storepass android -alias androiddebugkey
```

La clé de publication, puis celle de Google Play, ont chacune leur empreinte à ajouter.

**Google, web** : l’adresse du site doit figurer dans les « Origines JavaScript autorisées » de l’ID client Web (console Google Cloud, Identifiants). En développement, l’adresse est toujours `http://localhost:5000` (`web_dev_config.yaml`), déjà acceptée.

**Facebook, Android** : ajouter la plateforme Android (paquet `com.example.boutik_faso`, activité `com.example.boutik_faso.MainActivity`) avec l’empreinte de clé ci-dessous, et copier le jeton client (Paramètres avancés) dans `FACEBOOK_CLIENT_TOKEN`.

```sh
keytool -exportcert -keystore ~/.android/debug.keystore -storepass android -alias androiddebugkey | openssl sha1 -binary | base64
```

**Facebook, web** : dans Facebook Login > Paramètres, activer la connexion avec le SDK JavaScript et déclarer le domaine du site. Le site publié doit être en HTTPS.

Tant que l’application Facebook est en mode développement, seuls ses administrateurs et testeurs peuvent se connecter.

## Construire une version publiée

```sh
flutter build web --release --dart-define-from-file=.env --dart-define=API_BASE_URL=https://api.exemple.com
flutter build apk --release --dart-define-from-file=.env --dart-define=API_BASE_URL=https://api.exemple.com
```

Une version publiée parle toujours au serveur ; sur Android, l’adresse doit être en HTTPS. Pour le web, ajouter l’adresse du site à `DJANGO_CORS_ORIGINS` côté serveur.

## Vérification et tests

```sh
flutter analyze
flutter test
```

`test/server_e2e_test.dart` déroule un parcours complet contre un vrai serveur ; il est ignoré par défaut, son en-tête explique comment le lancer.

## Principes métier

- Toutes les données doivent être isolées par boutique côté serveur.
- Une vente à crédit doit être rattachée à un client.
- Une vente validée doit mettre à jour le stock et, si nécessaire, le solde dû dans une seule transaction.
- Un remboursement ne peut pas dépasser le solde restant.
- Les ventes, remboursements et mouvements de stock doivent conserver un historique auditable.
- Les montants sont exprimés en francs CFA (FCFA).
