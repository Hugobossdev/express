# Admin L06 — données réelles et actualisation

Date initiale : 2026-10-16. Sections L06 ci-dessous conservées comme historique. Mise à jour A5.1 du 19 octobre 2026 en fin de document : le contrat de collection cuisine existe maintenant côté serveur ; le client Flutter est raccordé en A5.2 (section ajoutée ci-dessous), avec polling maintenu.

## Actualisation

La session réelle effectue une lecture REST du dashboard et du compteur personnel de notifications toutes les 60 secondes après la fin de la lecture précédente. Un échec espace les essais à 120, 240 puis 300 secondes maximum. Les requêtes conservent le délai HTTP de 20 secondes de L05. Aucun cycle concurrent ; arrêt en arrière-plan, au démontage du shell et après déconnexion. Le retour au premier plan déclenche une lecture immédiate. Les réponses d'une ancienne cuisine, session ou période ne remplacent pas les données courantes.

Une lecture fraîche déclenche le rechargement des contrôleurs métier actifs qui ne sont pas occupés, avec leurs filtres et pagination. La finance conserve les bornes fixes L04. L'indicateur expose la dernière lecture dashboard et les erreurs ; il ne certifie pas la santé de tous les services. Le réglage d'actualisation agit sur le timer et reste en mémoire de session. Aucune préférence push fictive n'est enregistrée.

## Notifications et recherche

Réutilisation de GET /notifications?limit=25&cursor=…, GET /notifications/unread-count et PATCH /notifications/:id/read. Pagination suivant/précédent, chargement, vide, erreur et reprise. Le compteur exclut désormais les notifications expirées, comme la liste. Ces notifications appartiennent à l'utilisateur connecté et peuvent concerner plusieurs cuisines ; elles ne constituent pas un centre d'incidents opérationnels. Une notification de commande est ouverte seulement après relecture autorisée dans la cuisine sélectionnée. Aucun lien arbitraire contenu dans une notification n'est exécuté.

La recherche interroge GET /admin/orders avec search et le périmètre cuisine courant, limite 25 résultats ; l'utilisateur affine au-delà. Les recherches clients/cuisines et un agrégateur global restent non raccordés. Les résultats et alertes fixes existent uniquement en mode démo explicite.

Les modules sans contrat UI raccordé affichent « non raccordé » et une action désactivée : Food Builder, réseau cuisines, dispatch, livreurs, CRM, campagnes, personnel, rapports, audit et IA. Les modules déjà réels (dashboard, commandes, KDS, catalogue, stocks et finance) restent accessibles selon les droits existants. Les préférences réelles décrivent uniquement les fonctions disponibles.

## Inventaire temps réel et décision

Le serveur Socket.IO existant authentifie le handshake et rejoint user:ID. L'abonnement aux commandes vérifie l'identité, le rôle et la cuisine ou la mission autorisée ; les droits sont revérifiés lors des émissions. L'événement adopté state.changed transporte eventId, type, orderId et occurredAt via Redis miadounou:projections.

Il n'existe pas de room de collection cuisine permettant de découvrir une nouvelle commande inconnue. L06 utilise donc le repli REST annoncé, sans nouveau client Socket.IO, sans abonnement ni nouvelle dépendance. L'abonnement complet, la reconnexion et la déduplication Socket.IO ne sont pas implémentés ici : ils nécessitent un contrat de collection autorisée et des tests dédiés. Aucun événement métier n'est inventé. Le rattrapage REST relit la source de vérité plutôt que rejouer des alertes locales.

## Limites de recette

Les tests Flutter utilisent des doubles HTTP identifiés. Les tests de timer, suspension, reprise, changement de cuisine, recherche et notifications ne constituent pas une recette navigateur avec comptes réels. Le délai nominal de découverte est un cycle de 60 secondes plus les lectures réseau et le rechargement métier ; après échec le backoff s'applique. Aucun déploiement production ni paiement prestataire n'est validé par ce lot.

## Vérification locale des services

Les images locales ont été reconstruites et l'API/worker redémarrés sans modification de volumes. Une incompatibilité BullMQ préexistante empêchait le heartbeat : les IDs notifications/remboursements contenant des deux-points sont désormais encodés avec encodeURIComponent avant ajout. L'encodage reste déterministe et distingue un deux-points d'une séquence %3A littérale ; les clés d'idempotence métier ne changent pas. Test utilisant le validateur BullMQ installé, suite backend finale verte et heartbeat local rétabli. Aucun job existant supprimé. Les confirmations financières restent celles du registre serveur, indépendamment de l'ID technique de queue.


## A5.1 — Collections cuisine autorisées — 19 octobre 2026

Le serveur Socket.IO monté par attachRealtime conserve le handshake auth.token et state.changed. Nouveau contrat additif :

| Événement entrant | Corps | Accusé |
|---|---|---|
| subscribe.kitchen | { kitchenId: UUID } uniquement | { ok: true, kitchenId } ou { ok: false, code: FORBIDDEN } |
| unsubscribe.kitchen | {} | { ok: true } |

ADMIN ou STAFF avec orders.read ; cuisine existante/active ; STAFF limité à son kitchenId actuel. UUID normalisé en minuscules, propriétés supplémentaires refusées. Session/profil relus à la souscription et à chaque message Redis. Une souscription réussie remplace la précédente ; un refus ne remplace pas l’ancienne. Le client doit désabonner l’ancien contexte lors d’un changement de cuisine. Le désabonnement invalide toute souscription antérieure encore en cours. Cent tentatives de souscription maximum par connexion, avec compteur partagé au mécanisme par commande.

Une nouvelle commande inconnue peut maintenant invalider une collection : kitchenId est résolu depuis orderId en PostgreSQL, et non pris dans le message Redis. state.changed conserve eventId/type/orderId/occurredAt, sans champs métier privés. Le client relit ensuite les snapshots autorisés. La cuisine active, l’affectation et orders.read sont revérifiés à l’émission ; toute autorisation de collection devenue obsolète pendant la lecture est écartée. Session expirée/révoquée : déconnexion lors d’une nouvelle vérification ; il n’y a pas de minuterie de révocation sans trafic.

Les rooms user et order existantes gardent leur contrat. Adaptateur Socket.IO en mémoire adopté ; pas de room Redis distribuée ajoutée. Une room n’est pas une source de vérité. Une émission doublonnée reste possible avec le bus : la déduplication client par eventId, le rejet de génération et la relecture après reconnexion restent A5.2. Une panne de Redis ou une perte de socket exige le repli REST existant ; aucune garantie de livraison durable par le WebSocket.

Validation : backend 259 réussis/5 ignorés ; transport Socket.IO/Redis local 1/1 avec IAM/DB doubles explicites, découverte/isolation/changement/désabonnement/course/retrait de permission/révocation. Mesure observée 30 ms, pas un engagement de service. Flutter non raccordé à ces nouveaux événements à cette étape ; bandeau « sans abonnement WebSocket » toujours exact. Rapport testing/ADMIN_A5_REALTIME_BACKEND_2026-10-19.md.


## A5.2 — Client Flutter et repli REST — 19 octobre 2026

Flutter Web utilise le WebSocket natif du navigateur sur /socket.io/?EIO=4&transport=websocket, Engine.IO v4 et namespace Socket.IO par défaut. URI dérivée de l’origine Core API, ws pour HTTP/wss pour HTTPS ; ni jeton, ni identifiant utilisateur, ni query API dans l’URL. Le jeton est envoyé uniquement dans le paquet de handshake auth ; aucun stockage supplémentaire, journal ou dépendance ajouté. Le transport VM par défaut est désactivé ; un adaptateur dart:io réservé à la recette teste le même coordinateur.

La connexion n’est déclarée active qu’après accusé subscribe.kitchen positif pour la cuisine courante. orders.read obligatoire côté client en plus du contrôle serveur. Vue toutes cuisines, cuisine absente, profil refusé : REST seulement. Session, jeton d’accès ou cuisine modifiés ferment l’ancienne connexion ; pause/arrière-plan/déconnexion/démontage annulent connexion et timers. La rotation normale du jeton réauthentifie sans recréer la session métier.

Les paquets Engine.IO de heartbeat sont traités ; délai de handshake 10 secondes et watchdog selon pingInterval + pingTimeout, borné à 120 secondes. Perte/erreur/refus : nouvelle tentative à 2/4/8/16/30 secondes maximum. REST garde son propre cycle, même lorsque le socket est connecté. Le protocole et le namespace pris en charge sont volontairement limités au contrat adopté, sans client Socket.IO universel ni transport HTTP long-polling.

Chaque reconnexion/accusé de cuisine déclenche une relecture REST. state.changed est validé et seulement utilisé comme invalidation ; jamais comme snapshot métier. Doublons eventId filtrés dans une fenêtre mémoire de 512 IDs ; événements rapprochés regroupés sur 150 ms. Une invalidation pendant un GET en cours programme un rattrapage unique. Ancienne connexion/génération et callbacks après arrêt ignorés. Les révisions existantes de cuisine/session et les vérifications de période continuent de protéger les réponses REST. Les contrôleurs métier actifs sont rechargés via le chemin liveVersion existant après lecture vérifiée.

Le polling reste à 60 secondes, puis 120/240/300 secondes en erreur REST, sans cycle concurrent. Le bandeau distingue temps réel connecté et secours périodique ; la dernière lecture affichée reste issue du REST, pas du handshake. Le polling continue pour les notifications et les mutations non couvertes par un événement de commande.

Vérification automatique A5.2 : suite Admin 146/146 ; analyse sans erreur/avertissement, une information de style préexistante. Sept nouveaux tests couvrent URL sans credentials, handshake/heartbeat, invalidation en lecture active, profil refusé, déduplication, reconnexion, jeton, générations, arrière-plan, global et polling. Les paquets sont simulés dans ces tests ; ils ne prouvent pas seuls le transport du navigateur. Résultats d’intégration et de compilation consignés dans PROJECT_STATE.md.


Intégration A5.2 exécutée : node scripts/verify-flutter-admin.cjs --realtime, test Flutter réel 1/1 contre API NestJS + PostgreSQL + Redis jetables. Même coordinateur Dart avec adaptateur réseau dart:io de recette : abonnement authentifié, reconnexion/relecture, polling pendant panne du transport, pause et logout. Base de cette exécution annoncée puis supprimée. Premier essai interrompu avant le test par PostgreSQL local indisponible ; seconde exécution réussie une fois la charge locale retombée. Build Flutter Web standard réussi en 66,5 s. La recette du transport natif du navigateur est une preuve distincte, à consigner au journal.


Recette Web A5.2 confirmée : chef/MFA, transport natif connecté, invalidation synthétique suivie d’une relecture avant le cycle de polling, suspension/réactivation avec capture connectée, logout. Suite finale 146/146 ; build standard final 125,4 s, QA 110,8 s ; bases éphémères supprimées. Dossier complet : testing/ADMIN_A5_FLUTTER_REALTIME_2026-10-19.md. Les tests prolongés multi-opérateurs et la charge restent réservés à la recette globale, pas une garantie de production.
