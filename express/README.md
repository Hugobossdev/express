# Miadounou — express

express/ : application Flutter. Ouvrir ce sous-dossier pour Flutter ou Dreamflow.

Un seul ecosysteme Express + Dely + Admin utilisant Miadounou Core API. Les sous-dossiers sont conserves pour maintenir les chemins relatifs existants. Voir docs/PROJECT_STATE.md pour les validations et limites. Les fichiers locaux secrets, caches, builds et sauvegardes sont exclus.

Depots : https://github.com/Hugobossdev/express — https://github.com/Hugobossdev/dely — https://github.com/Hugobossdev/admin — https://github.com/Hugobossdev/backend

Les copies de packages/ dans admin et backend proviennent du meme export Core API ; regenerer depuis le backend et synchroniser les deux depots lors des evolutions contractuelles.

## Connexion à Core API

Express utilise les repositories HTTP par défaut (`USE_DEMO_DATA=false`).
Depuis la racine de l’espace de travail, lancer l’aperçu connecté :

```bash
bash scripts/project.sh express
```

Ouvrir http://127.0.0.1:8080. Le lanceur charge `express/.env` avec
`--dart-define-from-file` après préparation des fichiers publics Firebase. Python 3 est requis. Renseigner
`API_BASE_URL=http://localhost:3000/api/v1` dans ce fichier pour le développement
local ; l’API doit être démarrée selon le README racine. Le fichier ne doit
contenir que des paramètres publics du frontend, jamais les secrets backend.
Une variable du terminal peut remplacer l’URL du fichier :

```bash
API_BASE_URL=https://api.example.com/api/v1 bash scripts/project.sh express
```

Copier `.env.example` vers `.env` seulement si ce fichier n’existe pas.
Les variables sont transmises à la compilation Flutter : après un changement,
relancer l’aperçu. Avec Flutter directement, depuis `express/` :

```bash
python3 scripts/prepare-environment.py --target web
flutter run -d web-server --web-port=8080 --dart-define-from-file=.env
# Pour produire les fichiers à héberger :
python3 scripts/prepare-environment.py --target web
flutter build web --dart-define-from-file=.env
```

`API_BASE_URL` est obligatoire en mode réel : aucune adresse n’est codée en dur
ni utilisée comme valeur de secours. Le lanceur refuse une configuration
absente/invalide ; un lancement Flutter sans configuration affiche une erreur.
Les URL Mapbox, ses attributions, le lien vers Maps, les identifiants Firebase
et la clé publique VAPID sont également fournis par `.env`.

Le générateur prépare `web/firebase-config.js` pour le service worker et, avec
`--target android`, `android/app/google-services.json`. Ces fichiers et `.env`
sont ignorés par Git. Ils contiennent uniquement la configuration publique
nécessaire au client ; déplacer une valeur dans `.env` ne la rend pas secrète
une fois compilée pour le navigateur. Les identifiants Firebase Admin restent
exclusivement côté backend. Les tokens de session utilisateur restent reçus
à l’exécution après authentification.

Pour Android, exécuter `python3 scripts/prepare-environment.py --target android`
avant `flutter run --dart-define-from-file=.env`. Le lanceur PowerShell
`./scripts/run-express.ps1 -Target web|android|ios` utilise le même `.env`.
Firebase iOS continue à utiliser son fichier natif local fourni par Firebase.
Sur émulateur Android, utiliser `http://10.0.2.2:3000/api/v1` ; sur appareil
physique, une URL accessible depuis l’appareil. Les builds mobiles doivent
utiliser HTTPS ou une configuration HTTP de développement adaptée.

Le catalogue et les zones sont accessibles sans connexion. Le panier,
les commandes et le profil nécessitent une session client valide ; les SMS,
cartes et paiements réels dépendent de la configuration des prestataires.

Vérification en lecture seule contre un backend démarré et son catalogue rempli :

```bash
cd express
flutter test --no-pub --dart-define-from-file=.env --dart-define=LIVE_API_TESTS=true test/core_api_live_test.dart
```

Ce test utilise les repositories HTTP d’Express pour charger le catalogue et
les fiches produits réels. Il est désactivé dans la suite ordinaire.

### Notifications push Express

La configuration et la recette sont décrites dans [docs/FCM_SETUP.md](docs/FCM_SETUP.md).
L’activation dans l’application exige une permission accordée et un enregistrement API réussi.
Le backend doit disposer d’un compte de service Firebase et d’un worker actif ; vérifier avec
`cd ../backend && npm run push:check`. Les clés publiques du frontend ne suffisent pas pour envoyer.

### Authentification et création de compte

Express utilise le même parcours OTP pour s’inscrire et se reconnecter : email ou téléphone,
validation du code par le Core API, chargement de `/me`, puis saisie du nom pour un nouveau profil.
Le backend crée le compte uniquement après vérification réussie. Le profil ne permet pas de changer
un email/téléphone vérifié ni un rôle ; le nom est limité à 100 caractères.

Une connexion dont le profil ne peut pas être chargé est annulée et demande un nouveau code.
Les renouvellements de session sont sérialisés ; les réponses tardives après déconnexion ou changement
de compte ne peuvent pas réinstaller les anciens identifiants. Une expiration confirmée renvoie à la
connexion, tandis qu’une panne temporaire du serveur de renouvellement conserve la session pour réessayer.
Les jetons restent en mémoire : fermer/recharger l’application nécessite actuellement de se reconnecter.

Pour recevoir de vrais codes, configurer le fournisseur dans `backend/.env`, vérifier son expéditeur,
puis désactiver `AUTH_DEV_OTP` et redémarrer l’API. Le frontend refuse volontairement les réponses `devOtp`
qui ne correspondent pas à un message envoyé. Ne pas mettre de clé Brevo dans le `.env` frontend.
