# Admin L06 — données réelles et actualisation

Date : 2026-10-16. Périmètre : prototype Admin Flutter Web et notifications Core API.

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
