# Compte client : export et demande de suppression

Contrat ajouté le 15 octobre 2026. Backend central NestJS ; routes réservées au
rôle CUSTOMER et à l’identité du bearer token. Aucun identifiant utilisateur
entrant n’est accepté. Réponses dans l’enveloppe `data` existante, `Cache-Control:
no-store`. Aucun changement de schéma ni migration.

## Export

`GET /api/v1/me/data-export/:section?limit=100&cursor=<UUID>`

Sections : `addresses`, `orders`, `favorites`, `loyalty`, `tickets`, `messages`,
`schedules`, `subscriptions`. `GET /api/v1/me` fournit le profil.
Réponse : `{items: [...], nextCursor: UUID | null}`. Taille 1–100, défaut 20.
Les favoris utilisent productId comme curseur ; les autres sections utilisent id.
Un curseur non détenu pour les sections par id retourne 404. Les favoris utilisent
un seuil productId toujours filtré par propriétaire. Section inconnue : 404.

Projections explicites : aucune session, clé, hash OTP/mot de passe, MFA, token
FCM, payload de prestataire, identifiant personnel du personnel ou du livreur.
Les messages d’assistance proviennent uniquement des tickets du client connecté.
Les textes libres sont exportés tels qu’ils ont été enregistrés et peuvent donc
contenir des informations que les participants y ont saisies.

Express suit toutes les pages, affiche/copie le JSON seulement après succès de
toutes les sections et échoue sans export partiel en cas de réseau, pagination
invalide ou curseur répété. Limite de protection : 1000 curseurs par section.
Les lectures paginées ne constituent pas un instantané transactionnel global ;
des changements simultanés peuvent modifier le contenu pendant la génération.
Cet export décrit les sections ci-dessus, sans prétendre couvrir tous les journaux
techniques, pièces jointes ou traitements externes.

## Demande de suppression

`POST /api/v1/me/deletion-requests`, `Idempotency-Key: <UUID>`

Corps strict : `{"confirm": true}`. `false`, chaîne, champ utilisateur injecté ou
clé manquante sont rejetés. Réponse : `{ticketId: UUID, status: "REQUESTED"}`.

Une transaction sérialisable verrouille le client actif, retrouve son ticket
officiel déjà enregistré ou crée ticket + premier message + audit
`privacy.deletion_requested` + événement outbox `support.ticket_created.v1`.
Une reprise avec la même clé rejoue la réponse ; une nouvelle clé ne crée pas
de doublon si une demande officielle est déjà enregistrée. Le statut résolu
de sa conversation n’est pas une confirmation de traitement effectif et ne
permet donc plus de recréer une demande identique.
L’administration suit ce ticket via le support central existant ; les employés
limités à une cuisine ne voient pas les tickets globaux conformément aux règles
de support existantes.

L09 : le dédoublonnage repose sur le reçu d’audit `privacy.deletion_requested`,
et non sur le seul titre d’un ticket ordinaire. La revue Admin sépare réception,
vérification et traitement ; sa fermeture ne prouve aucune suppression. Voir
[ADMIN_SUPPORT.md](ADMIN_SUPPORT.md). L’index des reçus est décrit dans ce contrat.

Cette route enregistre une demande. Elle ne désactive pas le compte, ne révoque
pas ses sessions et ne supprime ni n’anonymise de données. Le traitement réel,
les opérations en cours, la conservation et la confirmation doivent être pris
en charge par l’équipe ; aucune durée de traitement n’est inventée dans l’UI.

## Mise en service et compatibilité

Déployer la nouvelle image API pour exposer les routes ; aucun déploiement n’est
effectué automatiquement dans ce lot. Ancienne API : erreur visible dans Express,
aucun succès fictif. Dely/Admin conservent leurs contrats. Retour arrière : ancienne
image API et ancienne compilation Express ; les tickets existants restent lisibles.
