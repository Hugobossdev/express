# Suivi Express — invalidation temps réel

Le suivi d'une commande utilise le serveur Socket.IO Core existant, sur l'origine de `API_BASE_URL`, chemin `/socket.io/` (hors préfixe REST). Aucun endpoint, événement ou schéma de données n'est ajouté.

## Contrat utilisé

- Authentification de connexion : `auth: {token: accessToken}`, jamais un paramètre d'URL.
- Abonnement : `subscribe`, charge `{orderId}`, accusé attendu `{ok: true}`. Core contrôle l'accès à la commande.
- Notification : `state.changed`, avec `orderId` et `eventId`. Le client ignore les autres commandes et les doublons.
- Chaque accusé d'abonnement déclenche une relecture REST pour rattraper les changements intervenus pendant une coupure. Les événements rapprochés sont regroupés sur 150 ms, puis déclenchent la même relecture autorisée de la commande et de son suivi.
- Aucun statut, paiement ou point GPS reçu par socket n'est appliqué directement au modèle métier.

## Cycle de vie et secours

Le transport est limité à l'écran de suivi réel. Il est fermé à la sortie, en arrière-plan et au changement de compte. Une génération de connexion et l'identité de session empêchent les accusés ou événements tardifs de relancer une lecture pour l'ancien compte. La reprise et la rotation du jeton recréent une connexion avec les identifiants courants.

Le délai de connexion/abonnement est de dix secondes. Les nouvelles tentatives sont espacées de 2, 4, 8, 16 puis 30 secondes au maximum. Chaque tentative réémet l'abonnement. Le rafraîchissement REST toutes les dix secondes reste actif au premier plan, y compris après une première lecture infructueuse ou pour une commande terminée susceptible d'être remboursée. Les rafraîchissements concurrents sont regroupés avec une relecture différée.

Le mode démonstration conserve sa progression locale et n'ouvre aucune connexion réelle. La liste des commandes n'est pas abonnée par ce lot. Il ne s'agit pas de notifications push en arrière-plan.

## Dépendance et compatibilité

Express utilise `socket_io_client` 3.1.6, licence MIT, pour Web, Android et iOS. La [documentation du paquet](https://pub.dev/packages/socket_io_client) indique la compatibilité de la branche 3 avec Socket.IO serveur 4.7 et ultérieur dans la branche 4, correspondant au serveur Core. Connexion manuelle, transport WebSocket, reconnexion gérée par le coordinateur, `forceNew` et multiplexage désactivé pour éviter la réutilisation d'une ancienne authentification. Aucun assouplissement TLS.

Le client Web spécialisé Admin reste inchangé. Aucun changement pour Dely, aucune migration, aucune activation de fournisseur. Le proxy déployé doit déjà acheminer `/socket.io/` avec prise en charge WebSocket ; en cas d'indisponibilité, REST reste le secours.

Le diagnostic WebAssembly de Flutter signale une incompatibilité dans `socket_io_common` 3.1.1 (`invalid_runtime_check_with_js_interop_types`). Ce lot cible la compilation Web JavaScript habituelle ; une compilation `--wasm` n'est pas validée.

## Validation

Les tests du coordinateur utilisent un transport simulé explicite : accusé, filtrage, déduplication, regroupement, reconnexion/rattrapage, expiration, refus, pause, rotation de jeton et remise à zéro du compte. Ils ne constituent pas une validation de livraison réelle depuis Redis/Core ou sur appareil. Les résultats de suite, analyse et compilation sont consignés dans `docs/PROJECT_STATE.md`.

### Validation Core locale du 20 octobre 2026

Commande reproductible depuis `backend/` : `npm run test:express-realtime`.
Elle réutilise le parcours plateforme avec PostgreSQL local :5434, base
`miadounou_platform_test`, Redis :6380/15 et API NestJS sur port loopback éphémère.
La base de développement n'est pas réinitialisée ; les lignes synthétiques sont
nettoyées par le parcours existant. Aucun jeton n'est écrit dans un fichier.

Résultat observé : 19 tests Node réussis, aucun échec/ignoré, et un test Flutter
live réussi. Le transport de production `SocketIoOrderSocket` et les repositories
Express réels vérifient l'accusé d'abonnement, la réception d'un événement,
la relecture REST, la reconnexion après fermeture du transport, la pause/reprise
du coordinateur et l'arrêt des lectures après remise à zéro du compte.
Un second compte est refusé à l'abonnement et ne peut lire la commande ;
un jeton invalide est refusé à la connexion.

Limites précises : les événements persistés par le parcours commercial sont
rejoués par le banc via la fonction de projection de production et Redis.
Le déclenchement automatique par outbox/BullMQ n'est pas testé ici.
OTP de développement et paiement mock explicitement activés dans l'environnement
de test ; aucun SMS ou paiement fournisseur réel. Test Flutter VM, sans interface
ni appareil mobile, sans proxy déployé. La pause testée appelle le coordinateur ;
le cycle de vie du système d'exploitation reste à vérifier sur téléphone.

### E16 — worker automatique et reprise après panne de file

Commande depuis `backend/` : `npm run test:express-worker`.
Ce scénario complète la limite du test précédent : le vrai worker compilé
démarre après l'abonnement Express, balaie l'outbox, alimente BullMQ, crée les
notifications et publie dans Redis. Le banc ne publie pas lui-même dans Redis
dans ce mode. Il attend l'état `completed` du travail d'événement.

Une erreur de mise en file est injectée une fois, après la transaction de
notification d'un événement réel du parcours commercial. Le test vérifie
ensuite que la notification persistée a un travail BullMQ terminé et reste
unique. Cette panne est simulée au point d'appel de la file ; PostgreSQL,
BullMQ, Redis, Core et le transport Express sont réels.

Correction : à chaque tentative d'événement, le worker recharge les
notifications persistées pour cet événement au lieu de dépendre des seuls
identifiants créés pendant la tentative courante. Sans cette reprise, une
transaction validée suivie d'un échec d'envoi pouvait laisser une notification
sans travail de distribution. Les identifiants déterministes BullMQ existants
restent utilisés.

Le worker peut maintenant être démarré et fermé par le banc sans lancer de
processus persistant. La fermeture attend aussi le balayage en cours avant de
fermer les connexions. Un second événement explicitement synthétique est
inséré dans l'outbox après remise à zéro du compte ; le test attend sa prise en
charge avant de vérifier l'absence de nouvelle lecture Express. Un fichier de
synchronisation temporaire, sans jeton, est supprimé en fin d'essai.

Le mode worker refuse une base de test contenant des utilisateurs extérieurs
au parcours en cours. Le banc nettoie uniquement les travaux associés à ses
événements, notifications et remboursements. Les tests doivent être exécutés
sans autre parcours concurrent sur cette même base.

Résultat final du 20 octobre 2026 : 19 tests d'intégration réussis, un test
Flutter connecté réussi ; suite Core 279 réussis, zéro échec et cinq tests
ignorés. Aucun appareil, paiement fournisseur ou envoi FCM réel validé.
Le conteneur Docker local a retrouvé un état sain après un redémarrage ciblé,
mais conserve son ancienne image : ce correctif source n'y est pas déployé.
