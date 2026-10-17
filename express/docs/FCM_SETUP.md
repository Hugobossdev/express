# FCM client — Miadounou Express

Le client ne contient aucun credential Firebase Admin. Le backend reste le seul émetteur et le seul propriétaire des règles de notification.

## Configuration mobile

1. Créer les applications Android/iOS du projet Firebase de l’environnement ciblé.
2. Ajouter les fichiers de configuration natifs fournis par Firebase (`google-services.json` et `GoogleService-Info.plist`) dans les projets de plateforme Flutter ; ne pas les copier dans le dépôt si la politique de secrets du projet les exclut.
3. Activer Firebase Cloud Messaging et les permissions de notification Android 13+/iOS.
4. Pour le Web uniquement, lancer l’application avec `--dart-define=FCM_WEB_VAPID_KEY=...`.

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
