> Décision du 17 octobre 2026 : l'interface officielle est Flutter Web dans admin/, connectée directement au Core API NestJS. Les descriptions et lots Next.js/BFF ci-dessous sont historiques et ne doivent pas recréer admin-web/. Voir [ADR 0002](../decisions/0002-admin-flutter-web.md) et [le guide Flutter](../../admin/README.md). Les contrats backend restent applicables.

# L09 — Support et demandes du compte

Périmètre : Admin Next.js et Core API partagé. Express et le prototype Flutter
conservent les routes de support existantes. Dely ne change pas.

## Tickets et conversation

`GET /api/v1/admin/support/tickets` : `page` (1–10000), `limit` (1–100),
`kitchenId`, `search` (100 caractères), `status` (`OPEN`, `IN_PROGRESS`,
`RESOLVED`), `kind` (`tickets` : liés à une commande ; `account` : assistance
globale sans commande, y compris les demandes de suppression). Réponse enveloppée dans `data` :
`{items, page, limit, hasMore}`. Une ligne supplémentaire détermine `hasMore` ;
aucun total approximatif n’est affiché. Recherche littérale sur sujet et UUID
ticket/client/commande, avant pagination. Ordre stable `createdAt DESC, id DESC`.

`GET /api/v1/admin/support/tickets/:id` : ticket, client minimal uniquement avec
`customers.read`, commande et ses quatre statuts uniquement avec `orders.read`,
suivi du compte s’il existe. Aucun téléphone, e-mail, secret ou dossier CRM complet.
La commande liée s’ouvre aussi dans la liste Commandes avec son UUID et sa cuisine.
Les informations client sont une projection autorisée dans le détail ; aucun lien
ne prétend ouvrir un module CRM non raccordé.

La conversation réutilise `GET/POST /api/v1/support/tickets/:id/messages`, avec
curseur serveur et `Idempotency-Key` UUID pour l’envoi. Une réponse du personnel
crée la notification client et l’outbox existantes, dans la même transaction.
`PATCH /api/v1/support/tickets/:id/status` conserve son corps `{status}`. Une clé
d’idempotence facultative est désormais acceptée et utilisée par Next.js : le
rejeu n’écrase pas une modification ultérieure. Les anciens clients sans clé
conservent leur contrat. Autorisation du ticket vérifiée avant tout rejeu.

Le BFF autorise uniquement ces routes précises et la revue ci-dessous. Sessions
opaques chiffrées dans Redis, jetons serveur, contrôle Origin et CSRF conservés.
Sur résultat réseau incertain, l’UI fige la requête et sa clé, puis propose la
reprise identique. Ce suivi est local au composant : après fermeture/rechargement,
relire la conversation avant tout nouvel envoi ; aucune reprise persistante
inter-session de messages n’est annoncée. Les textes ne sont pas stockés dans
localStorage et sont rendus comme texte, jamais comme HTML.

## Autorisations

Lectures : `support.read`. Écritures : `support.write` et accès au ticket.
Le personnel STAFF ne voit que les tickets liés aux commandes de sa cuisine.
Il ne peut consulter les demandes globales de compte, même avec le profil support.
Un curseur de message étranger est refusé par le Core existant. Une permission
CRM absente ne donne pas accès au nom du client via la nouvelle projection.

L’assistance générale sans commande et les demandes de compte sont globales pour
ADMIN avec les droits support. Une réponse à un ticket général sans commande est
possible dans cette file ; il ne devient pas une demande officielle de suppression.
L’UI
les identifie explicitement comme indépendantes de la cuisine sélectionnée.
Les tickets liés aux commandes en vue de toutes les cuisines restent en lecture
seule dans Next.js ; l’assistance globale du compte est explicitement distincte.
La portée globale est celle du rôle ADMIN déjà adopté, sans nouvelle permission.

## Demandes du compte : suivi, pas preuve de suppression

La réception vient de `POST /me/deletion-requests`, contrat [PRIVACY.md](PRIVACY.md).
La classification utilise l’audit serveur `privacy.deletion_requested` lié à
l’UUID du ticket. Le sujet seul ne suffit jamais. Le dédoublonnage de la route
client utilise lui aussi ce reçu : un ticket ordinaire de même sujet n’absorbe
plus une demande officielle.
Une demande officielle demeure en attente de traitement effectif même si sa
conversation est résolue : une nouvelle confirmation client retrouve son reçu,
sans créer un second dossier. Aucun mécanisme de retrait ou confirmation finale
n’est inventé ; il devra être spécifié avec la future procédure effective.

`POST /api/v1/admin/support/tickets/:id/account-review`, clé UUID obligatoire :
`{stage: "VERIFIED" | "PROCESSING", reason: string (3–500)}`.
ADMIN et `support.write` requis. L’accès et le reçu sont contrôlés ; verrou du
ticket et transaction sérialisable. Parcours monotone : `RECEIVED → VERIFIED →
PROCESSING`. Une étape sautée ou un retour en arrière est refusé avec 409.
La vérification est une attestation motivée de l’agent, pas une vérification
d’identité automatique. Les contrôles effectués doivent être consignés sans
copier de secrets ni de justificatifs dans le motif.

Audits append-only `privacy.review_verified`, `privacy.review_processing`,
réutilisant `AuditLog`. Pas de nouvel état commande/paiement/livraison, ni
d’affectation ou priorité implicite. Aucun événement client de « compte supprimé ».
`effectiveDeletion:false` et `confirmationAvailable:false` restent explicites.
Un ticket `RESOLVED` ne change pas ces champs et ne clôture pas la revue.

## Inventaire préalable à la suppression effective

Le modèle actuel référence le client dans les familles suivantes, à examiner
avec leurs copies et snapshots, au-delà du seul export `/me/data-export` :

| Famille | Sources actuelles / traitement à spécifier |
| --- | --- |
| Identité et accès | `users`, `sessions`, OTP, secrets éventuels ; révocation de toutes les sessions et vérification des accès mobiles/temps réel |
| Appareils et notifications | `DeviceRegistration`, jetons FCM, préférences, `Notification`, `NotificationDelivery` ; invalidation et rétention des preuves d’envoi |
| Données de compte | `Address`, `Favorite`, `Cart`, coupons, fidélité, groupes, plannings et abonnements |
| Commandes et exécution | `CheckoutQuote`, `Order`, snapshots d’adresse/articles, événements, tickets cuisine, réservations, livraisons, incidents et tracking ; ne pas casser les missions en cours |
| Finance | `PaymentIntent`, webhooks/payloads, `Refund`, `LedgerEntry`, références chez les prestataires ; conservation et pseudonymisation à valider |
| Assistance et fichiers | `SupportTicket`, `SupportMessage`, textes libres, `StoredFile` et objets S3 ; vérifier pièces, liens temporaires et copies |
| Traçabilité et reprise | `AuditLog`, outbox, clés d’idempotence et réponses JSON, registres de mutations, logs applicatifs, Redis et queues BullMQ |
| Copies et prestataires | Sauvegardes PostgreSQL/S3, environnements, exports, journaux hébergeurs, FCM, prestataires de paiement ; vérifier les intégrations réellement activées |

Cet inventaire technique n’est pas une politique juridique ni une preuve que
toutes les copies externes sont identifiées. Aucune durée légale n’est inventée.
Décisions nécessaires du propriétaire : pays et responsable du traitement,
matrice de conservation par famille/finalité, données à anonymiser ou conserver,
gestion des commandes/remboursements/contentieux ouverts, procédure de contrôle
d’identité, traitement des sauvegardes et des prestataires, preuve de résultat
et information au client.

La future procédure devra disposer d’un registre durable par étape, de reprises
idempotentes, d’un inventaire des objets à traiter, de révocation des sessions
et appareils, de contrôles après traitement et d’une confirmation serveur qui ne
soit émise qu’après leur succès. Elle sera testée sur comptes fictifs, y compris
échec partiel, reprise, opérations ouvertes et obligations financières conservées.
Elle n’est pas implémentée dans cette tranche ; aucun bouton DELETE n’est exposé.
Affectation/priorité interne : hors tranche, champs/permissions non adoptés.

## Décision du propriétaire

Le 17 octobre 2026, le propriétaire a indiqué ne pas encore avoir prévu de
politique de conservation. Cette tranche livre le support et la revue, conserve
la confirmation de suppression indisponible et prépare la procédure séparément.

## Migration et retour arrière

Migration `20261017120000_support_receipt_lookup` : index composite
`AuditLog(resourceId, action, createdAt)`, sans modification de données. Sur de
gros volumes, planifier la création de l’index et ses verrous en environnement
cible. Aucun déploiement de production n’est implicite.

Retour arrière applicatif : anciennes images Core/Admin ; les audits restent
lisibles et sans impact sur les anciens clients. L’index peut rester en place.
Si retrait nécessaire, migration corrective explicite :
`DROP INDEX IF EXISTS "AuditLog_resourceId_action_createdAt_idx";`.
Ne pas effacer la migration déjà appliquée ni supprimer les reçus d’audit.

## Vérifications prévues

Tests backend : validation DTO, droits, parcours client/Admin, pagination,
idempotence et étapes de revue sur PostgreSQL isolé. Tests navigateur : Next et
BFF réels, Core HTTP explicitement synthétique, bureau et tablette. Résultats
effectivement exécutés à consulter dans `docs/PROJECT_STATE.md`.
