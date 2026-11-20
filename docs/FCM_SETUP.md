# FCM client — Miadounou Express

Le client ne contient aucun credential Firebase Admin. Le backend reste le seul émetteur et le seul propriétaire des règles de notification.

## Configuration mobile

1. Créer les applications Android/iOS du projet Firebase de l’environnement ciblé.
2. Renseigner les paramètres publics `FIREBASE_*` dans `express/.env` selon `.env.example`. Android : générer `google-services.json` avec `python3 scripts/prepare-environment.py --target android`. iOS : conserver le fichier natif local `GoogleService-Info.plist` fourni par Firebase. Ces fichiers sont ignorés par Git.
   **iOS, étape à faire une fois (2026-11-20) :** le fichier manque encore, donc sur iPhone Firebase ne démarre pas et aucune notification push n’arrive (l’app fonctionne sans). Dans la console Firebase, l’app iOS doit utiliser l’identifiant `com.miadounou.express` (celui du projet Xcode, aligné sur Android). Télécharger `GoogleService-Info.plist`, puis l’ajouter **depuis Xcode** (`open ios/Runner.xcworkspace`, glisser le fichier dans le groupe Runner, cocher la cible Runner) : le simple dépôt dans `ios/Runner/` ne l’inclut pas dans l’app. Ne pas le commiter. Enfin, téléverser la clé APNs (.p8) dans Firebase > Paramètres du projet > Cloud Messaging.
3. Activer Firebase Cloud Messaging et les permissions de notification Android 13+/iOS.
4. Pour le Web, renseigner aussi `FCM_WEB_VAPID_KEY` et les URL des SDK dans `.env`, exécuter `python3 scripts/prepare-environment.py --target web`, puis lancer/compiler avec `--dart-define-from-file=.env`. Le service worker charge le fichier public `firebase-config.js` généré depuis le même environnement. Le lanceur racine effectue cette préparation automatiquement. Aucune clé ni aucun projet Firebase de secours n’est embarqué dans les sources.

`NotificationService.initialize()` initialise Firebase, le handler background, `onMessage`, `onMessageOpenedApp` et `getInitialMessage`. L’app ne demande pas la permission au démarrage : l’écran Notifications l’explique puis appelle `enablePushNotifications()`.

## Contrat backend

Après authentification, `NotificationTokenService` envoie :

```http
POST /api/v1/devices/register
```

avec `fcmToken`, `installationId`, `app=CLIENT_APP`, `platform`, `deviceName`, `appVersion` et `locale`. Les changements de token utilisent `PUT /api/v1/devices/token`; la déconnexion appelle `DELETE /api/v1/devices/current` avec l’installation courante.

Les routes sont authentifiées et le `userId` vient du JWT. Un token FCM n’est jamais considéré permanent.

## Routage et sécurité

Les données FCM sont uniquement un signal de navigation. `NotificationRouter` valide la forme UUID de `orderId`, puis ouvre un écran qui recharge la ressource via le Core API. L’API reste responsable de vérifier la propriété de la commande.

Le payload FCM utilise `version`, `event`, `entityType`, `entityId`, `orderId`, `action` et `notificationId`. Il ne doit jamais contenir de JWT, secret, PIN, mot de passe ou donnée bancaire.

Le suivi GPS ne passe pas par FCM. Les positions restent servies par le endpoint de tracking autorisé et le temps réel WebSocket prévu par le backend.

## Activation de l’envoi réel

Les identifiants publics d’Express ne permettent pas au serveur d’envoyer des push.
Dans `backend/.env`, renseigner **un seul jeu cohérent** de paramètres :
`FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY` (clé avec `\n` échappés),
ou `GOOGLE_APPLICATION_CREDENTIALS` pointant vers le JSON local du compte de service.
Le projet Firebase doit correspondre à celui des applications. Ne jamais placer la clé privée dans `express/.env`.

Depuis `backend/`, exécuter `npm run push:check`, puis redémarrer l’API et le worker
(`npm run start:worker`, après `npm run build`). PostgreSQL et Redis doivent être disponibles.
Le diagnostic vérifie uniquement la configuration locale, ne révèle aucune clé et n’envoie aucun message.
Avec Docker, utiliser les variables `FIREBASE_*` déjà transmises par Compose ; un chemin ADC nécessite un montage explicite du fichier dans le conteneur.

Sur iOS, les modes distants et entitlements APNs sont déclarés dans le projet (développement en Debug,
production en Release/Profile). Il reste nécessaire de configurer la signature Apple, le bon bundle ID
et la clé APNs dans Firebase depuis Xcode/Firebase. Cette étape n’est pas réalisable sur cette machine Linux.

## Comportement client

- La permission est demandée uniquement lors de l’activation explicite. La création du canal local ne demande pas de permission iOS au démarrage.
- L’interrupteur n’est activé qu’après permission **et** enregistrement API réussi ; les erreurs sont affichées sans prétendre à une activation réussie.
- Le refus explicite est conservé sur l’installation. Un renouvellement de jeton utilise `PUT /devices/token` ; la déconnexion attend les inscriptions en cours, désactive l’installation et supprime le jeton FCM même si l’API échoue.
- Au premier plan, une bannière « Voir » apparaît et la liste in-app est actualisée. Un même identifiant push n’affiche pas plusieurs bannières dans la session du service.
- En arrière-plan Web, les messages `notification` sont affichés par Firebase, sans second affichage manuel. Les messages `data` seuls sont affichés par le worker.
- Un clic ne suit jamais une URL externe du payload : il ouvre une destination connue, conserve l’intention pendant l’authentification, puis recharge la ressource autorisée via l’API. Un onglet déjà ouvert reçoit un message du service worker via l’adaptateur Web ; un nouvel onglet reçoit les champs autorisés dans le fragment d’URL.

## Recette sur appareil

1. Vérifier `npm run push:check`, démarrer le worker et compiler Express avec son `.env`.
2. Se connecter, ouvrir Notifications puis activer les push. Sur Web utiliser HTTPS, ou localhost pour le développement.
3. Déclencher une transition de commande autorisée sur un compte de test : contrôler notification in-app, livraison `SENT`, affichage au premier plan, arrière-plan et application fermée.
4. Cliquer pour vérifier la bonne commande, puis se déconnecter et vérifier qu’aucune nouvelle livraison n’est adressée à cette installation.
5. Refaire avec refus de permission, mode hors ligne, changement de compte et renouvellement de jeton.

`SENT` signifie accepté par Firebase, pas affiché ni lu par le destinataire.
Références : [réception Flutter](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages),
[réception Web](https://firebase.google.com/docs/cloud-messaging/web/receive-messages),
[gestion des jetons](https://firebase.google.com/docs/cloud-messaging/manage-tokens).
