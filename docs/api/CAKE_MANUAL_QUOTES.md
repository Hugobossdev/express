# Devis manuels Cake — E18 / E19

## Portée E19

Demande → offre/refus Admin → acceptation → calcul de livraison → commande
payable via les endpoints commande/paiement existants. L'acceptation seule ne
réserve rien. Le montant approuvé est en XOF hors livraison ; Core calcule le
total à partir de l'adresse du propriétaire. Aucun prix client n'est accepté.

Une proposition représente une création complète, consommant une unité du produit
et de sa recette. Avant OFFERED, l'Admin doit confirmer explicitement
`recipeConfirmed: true` : recette, étapes et allergènes du produit correspondent
à toute la création demandée. Le serveur fige leur snapshot. Une ancienne offre
sans snapshot nécessite une nouvelle demande/proposition ; aucune validation
rétroactive implicite. Une modification de recette ou de politique de production
invalide le passage en commande.

## Contrat Core

Source OpenAPI : décorateurs `cake-quotes.contracts.ts` et
`cake-quotes.controller.ts`, export dans `packages/api-contracts/core.openapi.json`.
Préfixe `/api/v1`, enveloppe habituelle `{data: ...}`.

| Méthode et chemin | Entrée / contrôle |
|---|---|
| GET `/cake-quotes` | Client courant uniquement ; `page` (1–10000), `limit` (1–100), défaut 25 ; `items`, `hasMore` |
| POST `/cake-quotes` | `productId`, `description` (1–2000), `requestedTime` ISO avec fuseau ; gâteau actif, cuisine active, délai catalogue |
| GET `/admin/cake-quotes` | `catalog.read`, pagination et `kitchenId` ; STAFF limité à sa cuisine |
| POST `/admin/cake-quotes/:id/decision` | `catalog.write`, cuisine autorisée, `expectedVersion`, `decision` OFFERED ou REJECTED, `terms` (1–2000) |
| POST `/cake-quotes/:id/accept` | Propriétaire, `expectedVersion`, offre non expirée |

Chaque POST commercial du tableau requiert une `Idempotency-Key` UUID. Toute mutation, son reçu
d'idempotence, l'audit et l'outbox sont validés dans la même transaction
sérialisable. Les changements utilisent aussi une condition sur statut/version.
Les champs inconnus des corps sont refusés.

Pour OFFERED : `recipeConfirmed: true`, recette complète, `amount` entier positif et `expiresAt` obligatoires. Validité
supérieure à une minute, au plus 30 jours, et antérieure à la date souhaitée.
Pour REJECTED : montant et expiration interdits.

Transitions : REQUESTED → OFFERED ou REJECTED ; OFFERED → ACCEPTED.
Pas de modification silencieuse d'une offre déjà émise. Une nouvelle demande
est nécessaire pour une autre proposition. Les listes exposent `expired` pour
une offre dont la validité est dépassée, sans modifier son statut persistant.
Une acceptation après expiration est refusée par le serveur, même avec un écran
obsolète. Même clé et même corps rejouent le reçu ; clé réutilisée avec un autre
corps, version obsolète ou seconde transition : 409.

Événements : `cake.requested`, `cake.offered`, `cake.rejected`, `cake.accepted`.
L'outbox est persistée ; aucun envoi push Cake n'est déclaré intégré.

## Interfaces

Express : Cake Builder → Mes devis. Demande textuelle à partir d'un gâteau du
catalogue, date locale convertie en UTC, consultation paginée, actualisation et
acceptation explicite sans paiement. Une coupure conserve la clé et le corps de
l'opération en mémoire pour une reprise identique. La fermeture de l'application
ne conserve pas cette reprise ; consulter les demandes avant d'en recréer une.
Le changement de compte efface les données affichées et invalide les réponses
tardives. Le mode démonstration ne crée pas de devis.

Admin Flutter : Assistance → Devis gâteau. Visibilité avec `catalog.read`,
actions avec `catalog.write`, contexte cuisine et version de la ligne consultée.
Un résultat réseau incertain invite à relire les données avant une autre action.
Dely conserve son contrat : la commande rejoint le flux habituel après paiement et production.

## Migration et retour arrière

`20261020180000_cake_quotes` ajoute CakeQuote, ses clés étrangères, index et
contraintes de statut/montant. Aucun changement destructif des tables existantes.
Appliquée uniquement à `miadounou_platform_test` pendant ce lot ; les bases
exploitées ne sont pas migrées et les conteneurs ne sont pas redéployés.

Déploiement : sauvegarde vérifiée, migration Core avant mise à disposition des
nouveaux écrans. Retour applicatif : revenir aux anciennes versions et conserver
la table pour préserver les demandes. Pas de DROP automatique ; un retrait de
schéma ultérieur nécessite d'archiver les données et de vérifier l'absence
d'utilisation.

## Conversion et paiement E19

POST `/cake-quotes/:id/checkout` avec `Idempotency-Key`, `addressId` et
`expectedVersion` uniquement. Réponse : identifiant de checkout, expiration,
subtotal/deliveryFee/total, allergènes et conditions. Durée maximale dix minutes,
limitée aussi par l'expiration de la proposition.

Le propriétaire confirme ensuite via POST `/orders` avec ce `quoteId`, puis le
flux existant `/payment-intents`. Le serveur contrôle à nouveau recette, étapes,
allergènes, disponibilité produit/ingrédients, cuisine, zone, délai et capacité.
Réservations et lien `CakeQuote.orderId` sont atomiques. Une seule commande est
possible par proposition, même avec plusieurs checkouts concurrents. Après
annulation/expiration de commande, une nouvelle proposition est nécessaire.
La fonction recommander refuse ces créations pour ne pas perdre leur recette.
Le snapshot de recette, les conditions et la date sont conservés dans la commande.
La production attend la confirmation serveur du paiement.

Express affiche le total avant confirmation puis ouvre la commande existante.
La reprise persistée du checkout est accessible depuis Mes devis ; une panne
après création ne justifie pas une nouvelle commande.

**Capacité :** plafond existant des commandes ouvertes CREATED/CONFIRMED/FULFILLING,
contrôlé transactionnellement. Pas de calendrier de capacité par créneau futur.
La livraison conserve le prix figé pendant la validité du checkout.

## Images privées E19

Client propriétaire, demande REQUESTED uniquement :
- POST `/cake-quotes/:id/images/upload-url` : `mimeType` PNG/JPEG et `size`, 5 MiB maximum.
- PUT binaire vers l'URL retournée sans jeton Core.
- POST `/cake-quotes/:id/images/:fileId/complete` : vérification, copie immuable et rattachement.
- GET `/cake-quotes/:id/images/:fileId/download-url` : accès propriétaire.
- GET `/admin/cake-quotes/:id/images/:fileId/download-url` : catalog.read et cuisine autorisée.

Trois images attachées au maximum. Le rattachement incrémente la version du devis,
obligeant l'Admin à relire la demande avant décision. La complétion est rejouable
par identifiant de fichier, sans clé d'idempotence distincte. Les liens de lecture
expirent après 120 secondes, avec cache privé/no-store. Les routes génériques et
publiques refusent ce type de fichier. Les octets validés sont copiés avec condition
ETag pour empêcher leur remplacement via l'ancienne URL PUT. Le scanner antivirus
existant est obligatoire en staging/production ; indisponibilité ou rejet bloque
la validation. En développement local, son absence n'est pas une preuve de scan.

Express utilise [image_picker Flutter](https://pub.dev/packages/image_picker),
[licences Apache-2.0/BSD-3-Clause](https://pub.dev/packages/image_picker/license).
Le minimum du projet Android 24 / iOS 15.1 est compatible avec les plateformes
déclarées par le paquet ; permission photothèque iOS ajoutée. Les formats autres
que PNG/JPEG sont refusés. Après arrêt du processus Android pendant le sélecteur,
l'utilisateur doit resélectionner l'image ; aucune pièce n'est automatiquement
rattachée à un autre compte.

## Migration complémentaire et validation

`20261020200000_cake_checkout_images` ajoute productionSnapshot, orderId unique
(FK Order RESTRICT) et CakeReferenceImage (FK devis/fichier RESTRICT). Appliquée
seulement à la base de test. Déployer schéma puis Core et interfaces compatibles :
l'ancien Admin ne transmet pas recipeConfirmed. Un retour applicatif conserve les
tables et pièces ; aucun DROP ni réouverture automatique des devis déjà commandés.

Voir le journal E19 pour les résultats. Paiement des tests explicitement mock ;
stockage local S3 réel. Recette interactive complète, appareils Android/iOS,
CinetPay réel et scanner de production non validés dans ce lot.
