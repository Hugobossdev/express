# Gestion des cuisines — A6.2 (20 octobre 2026)

Le sélecteur conserve `GET /api/v1/admin/kitchens` : cuisines actives autorisées, projection `id/name`, pagination inchangée. Les nouveaux contrats sont exportés dans `packages/api-contracts/core.openapi.json`.

## Routes de gestion

- `GET /api/v1/admin/kitchen-management` : pagination `page/limit`, recherche `search` sur le nom et filtre `kitchenId`. Inclut les cuisines inactives. Projection : `id`, `name`, `address`, `capacity`, `active`, `updatedAt`. Enveloppe habituelle `data.items/total/page/limit/hasMore`.
- `POST /api/v1/admin/kitchen-management` : `name` (1–120), `address` (1–500), `capacity` (entier 1–10 000), `reason` (3–500). Création **inactive** ; `active`, `schedules`, identifiant et autres champs inconnus refusés.
- `PUT /api/v1/admin/kitchen-management/:id` : mêmes champs, plus `active` booléen et `expectedUpdatedAt` ISO obligatoire provenant de la dernière lecture. Retour de la projection actualisée.

Les deux écritures exigent `Idempotency-Key` UUID. Identité de route, acteur, scope et corps participent à l’empreinte ; même clé/corps rejoue le résultat, une autre requête sur la même clé reçoit 409. Autorisation vérifiée avant replay. Motif enregistré dans AuditLog ; événement `kitchen.saved` dans l’outbox, avec identifiant, capacité, activation et jetons temporels. Pas de suppression de cuisine ni de réaffectation automatique de ses données.

## Autorisations et intégrité

`kitchens.read` : super_admin, direction et auditeur, ainsi qu’ADMIN historique sans profil ; STAFF historique garde la lecture limitée à sa cuisine. Les autres profils conservent le sélecteur actif existant, sans nouvel accès à la gestion. `kitchens.write` : super_admin et ADMIN historique uniquement. STAFF interdit, même historique. La direction et l’auditeur restent en lecture seule.

Transaction Serializable et idempotence communes au backend. Un jeton temporel obsolète reçoit 409 ; `updatedAt` augmente d’au moins une milliseconde à chaque édition. Aucune migration requise. Une capacité inférieure aux commandes ouvertes est refusée lorsque la cuisine reste/est activée. La capacité exprime le nombre de commandes simultanément ouvertes, comme dans le checkout existant ; ce n’est pas un planning de production.

La désactivation refuse les commandes non COMPLETED/CANCELED, les tickets non HANDED_OFF/CANCELED, les livraisons non terminées, les achats DRAFT/ORDERED et les réservations d’ingrédients ni consommées ni libérées. Exception : une livraison UNASSIGNED/OFFERED d’une commande déjà terminée/annulée ne constitue plus une opération ouverte. RETURN_REQUIRED et les autres livraisons engagées restent bloquantes. Aucun état métier n’est modifié pour forcer la désactivation.

L’admission de commande lit la cuisine et écrit une commande dans une transaction Serializable ; la désactivation lit les commandes et modifie la cuisine. PostgreSQL détecte leur conflit et le mécanisme existant reprend la transaction. Les achats utilisent également la vérification de cuisine active existante.

## Flutter et limites

Administration → Cuisines : liste avec nom/adresse/capacité/activation, recherche, création inactive et édition avec motif. Réutilise OperationDialog et son client HTTP : session/cuisine contrôlées, erreurs serveur visibles, double clic bloqué et résultat réseau incertain empêchant une nouvelle soumission dans le formulaire. Pas de nouvelle dépendance.

Après succès, le client invalide le sélecteur puis recharge les cuisines actives ; conserve la sélection précédente si encore autorisée. En cas d’échec du rechargement, les opérations par cuisine restent bloquées et un message demande une reconnexion. La gestion globale reste accessible sans cuisine active pour permettre une réactivation.

Réserves : horaires `schedules` conservés sans édition (format métier non adopté), pas de propagation instantanée du sélecteur aux autres sessions, pas de reprise durable de ces nouvelles mutations via AdminMutationIntent. Après résultat incertain, consulter la liste avant toute nouvelle création ; ne pas assimiler l’absence de réponse à un échec métier. La création inactive ne configure ni zone de livraison, ni stock, ni catalogue. Recette navigateur et checkout complet concurrent restent à vérifier séparément ; les tests PostgreSQL reproduisent le prédicat d’admission, pas le paiement client.
