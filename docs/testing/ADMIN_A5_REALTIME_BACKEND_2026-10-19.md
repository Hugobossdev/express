# A5.1 — Collections cuisine : contrat serveur et validation — 19 octobre 2026

Périmètre : backend partagé, Socket.IO déjà en place. Cette tranche prépare A5.2 Flutter et ne prétend pas avoir remplacé le polling dans l’interface.

## Livré

subscribe.kitchen avec kitchenId UUID strict et unsubscribe.kitchen ; état/génération par connexion. Un seul abonnement cuisine courant. AuthService.verifyAccess utilisé pour la session et le profil actuels. orders.read requis pour ADMIN/STAFF ; STAFF limité à sa cuisine ; cuisine active contrôlée. À chaque émission, ordre relu pour déterminer sa cuisine et droits revérifiés. Une réponse d’autorisation ancienne après désabonnement ou changement n’est pas appliquée. Les métadonnées de state.changed restent inchangées ; aucune donnée client/GPS/document diffusée. Anciens abonnements conservés. Aucune dépendance ni migration.

## Preuves

- npm run build : réussi.
- node --test test/realtime-kitchen.test.cjs : 4/4. Forme stricte du DTO, UUID, permissions avant requête DB ; ADMIN/STAFF et cuisine inactive/absente ; découverte depuis commande durable plutôt qu’un kitchenId annoncé ; retrait de permission/réaffectation/désactivation/erreur DB arrêtent la diffusion.
- TEST_ADMIN_REALTIME=true node --test test/live/admin-realtime.test.cjs : 1/1. Vrais serveurs Socket.IO/HTTP et Redis loopback, clients Engine.IO v4 réels ; IAM/base sont des doubles explicites, pas PostgreSQL réel. Trois profils : chef ADMIN, préparateur STAFF, marketing refusé. Découverte d’une commande non abonnée individuellement ; isolation A/B ; changement A vers B ; désabonnement ; souscription retardée puis désabonnement ; retrait de permission ; révocation de session avec socket fermé. Champ privé injecté dans le message de test absent des événements reçus. Transport local observé à 30 ms du publish à réception, mesure unique avec doubles et non référence de charge.
- npm test : 264 cas, 259 réussis, 5 ignorés, aucun échec. npm run lint : réussi.
- Le test réel n’écrit ni données métier ni clés Redis, ne purge rien et ferme sockets, serveur et connexion Redis. Canal de projections adopté utilisé avec identifiants aléatoires uniquement ; aucune notification réelle créée.

## Limites et suite

Pas de nouveau test Flutter requis pour un backend additif seul. Les 139 tests Admin et le build standard 85,3 s proviennent de la correction précédente du sélecteur. Aucune recette UI WebSocket ni test PostgreSQL/IAM réel de bout en bout pour les nouvelles collections dans cette tranche. Les tests unitaires IAM et ceux du transport ont des frontières distinctes. Pas de promesse de production ni de déploiement.

A5.2 : client Flutter Web raccordé avec sessions, changement de cuisine, événements tardifs/doublons et reconnexion, relecture REST des contrôleurs existants et polling de secours. Ne pas publier une donnée d’événement comme snapshot complet. A4.3c explicitement différé par le propriétaire : preuve Web/confirmation toujours ouvertes ; aucun contournement d’envoi.
