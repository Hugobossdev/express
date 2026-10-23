# A4.1–A4.2 — Backend des règlements manuels des livreurs

18 octobre 2026. Mode manuel adopté par le propriétaire. Backend A4.1/A4.2 et interface Flutter A4.3a/A4.3b implémentés ; recette navigateur Finance encore ouverte. **Aucun virement déclenché.** Toute référence/preuve de paiement employée dans les tests est synthétique.

## Contrat et autorisations

Préfixe `/api/v1/admin/finance/payouts`, réponses enveloppées sous `data`, données et liens privés `Cache-Control: no-store`.

| Méthode / chemin relatif | Action | Permission |
|---|---|---|
| GET / | Liste paginée, filtres status/driverId | finance.read |
| GET /:id | Détail et solde du livreur | finance.read |
| POST /:id/actions | Transition avec expectedVersion, motif et Idempotency-Key UUID | finance.payout |
| GET /:id/receipts/:key | Reçu confirmé de l’acteur pour cette clé et ce règlement | finance.payout |
| POST /:id/proofs/upload-url | URL PUT privée, PNG/JPEG/PDF, 1 à 5 Mio | finance.payout |
| POST /:id/proofs/:fileId/complete | Validation et gel du fichier | finance.payout |
| GET /:id/proofs/:fileId/download-url | Lecture privée signée 120 secondes | finance.payout |

Rôle ADMIN obligatoire. Nouvelle permission finance.payout attribuée au profil finance et à super_admin ; contrat historique ADMIN sans profil conservé. Elle est explicitement retirée aux STAFF, y compris finance. Les profils direction/auditeur peuvent consulter les montants selon finance.read mais pas agir ni ouvrir les justificatifs. Les règlements sont globaux par livreur : aucun rattachement artificiel à une cuisine. La liste refuse kitchenId et search, accepte page/limit et filtres documentés ; tri createdAt/id stable, compteur et page dans la même transaction.

## Transitions

| Action | État requis | Résultat | Conditions |
|---|---|---|---|
| approve | REQUESTED | APPROVED | Livreur actif/approuvé, gains suffisants pour l’ensemble réservé/payé |
| process | APPROVED | PROCESSING | Même contrôle ; aucun paiement effectué par l’API |
| reject | REQUESTED ou APPROVED | REJECTED | Motif ; libère la réservation selon le calcul existant |
| confirm_paid | PROCESSING | PAID | Montant exact, date, moyen, référence externe et preuve vérifiée liée au règlement |

Toutes les actions exigent expectedVersion entier et reason de 3 à 500 caractères. La confirmation exige amount égal à la demande, paymentMethod parmi bank_transfer/mobile_money/cash (aucun prestataire inventé), paidAt ISO avec fuseau entre la création et l’instant serveur + 60 secondes, paymentReference normalisée sans espaces et en majuscules (3–120 caractères ASCII autorisés), proofFileId UUID. La référence est unique globalement ; le champ technique reference historique reste intact. Les autres actions refusent les champs de paiement.

Après PROCESSING, aucun rejet ni passage automatique à FAILED n’est proposé : l’incertitude conserve la réservation. La procédure d’échec prouvé après traitement et sa libération restent une extension explicitement ouverte. L’inactivité ultérieure du livreur ne masque pas un paiement déjà effectué : confirm_paid ne dépend pas de son activation actuelle, mais exige toujours preuve/montant/solde/rôle valides.

Le rejet est possible avant PROCESSING uniquement : l’opérateur ne doit engager un paiement externe qu’après l’étape process. Ce protocole organisationnel et l’authenticité de la preuve doivent être recettés ; le code ne prouve pas à lui seul qu’un transfert a eu lieu. Aucune double validation entre personnes distinctes n’est imposée dans cette première version.

## Atomicité, reprise et registre

Version et état sont revalidés dans la transaction sérialisable existante. Un même UUID rejoue le reçu initial sans nouvelle écriture ; changer son contenu avec le même UUID est refusé. Un autre UUID sur une version obsolète échoue. Référence/preuve uniques ; collisions converties en 409. Le reçu est celui de l’opération historique : relire GET /:id pour l’état actuel après reprise.

La confirmation, l’incrément de version, deux écritures de règlement, audit et outbox sont atomiques. Comptes : DRIVER_PAYOUT = -amount et DRIVER_PAYOUT_CLEARING = +amount, références driver-payout:<payoutId>:driver / :clearing. DRIVER_EARNING n’est jamais diminué une seconde fois. Les nouveaux événements driver.payout_approve/process/reject/confirm_paid sont produits dans l’outbox existante, sans lien privé dans leur contenu.

Le calcul commun `driverBalance` sert à Dely et au détail Finance : earned, requested, approved, processing, paid, reserved (les trois états non payés), reservedOrPaid (alias compatible) et available. REJECTED/FAILED ne réservent pas. Les sommes doivent rester dans la précision entière sûre ; un solde incohérent ne peut être confirmé.

Ces opérations financières globales n’entrent pas artificiellement dans les intentions Admin par cuisine. Elles utilisent le mécanisme transactionnel d’idempotence existant et un endpoint de reçu lié à l’acteur/clé/ressource. L’interface A4.3b conserve la même clé et fige le formulaire après résultat incertain ; elle relit le reçu puis le détail, sans inventer une nouvelle tentative. Un reçu absent ne prouve pas un échec : le rejeu conserve strictement clé/contenu/version. Une version serveur supérieure permet de rapprocher l’ancienne demande, dont expectedVersion ne peut plus être exécutée. Le détail est ensuite rechargé. Au-delà de six jours, aucun rejeu automatique : rapprochement requis avant la rétention backend de sept jours.

Le journal Web local est séparé par URL API et identifiant /me authentifié. Il ne contient que les demandes non résolues (clé, ressource, date et corps métier, donc motif/référence et identifiant de preuve éventuels), jamais de jeton, fichier, lien signé ou mot de passe. Écriture obligatoire avant envoi ; journal inaccessible/corrompu bloque les nouvelles validations. Les demandes résolues sont supprimées ; les autres restent pour la reconnexion du même compte, mémoire effacée à la fin de session. Effacer les données du navigateur ou changer de poste supprime cette possibilité de reprise locale : consulter l’état serveur et rapprocher avant toute nouvelle action. Pas de synchronisation de ce journal entre postes ; la version et l’unicité serveur restent obligatoires. Le 19 octobre, rechargement puis reconnexion du même compte et reprise effective de l’approbation ont été vérifiés en navigateur : motif conservé, formulaire figé puis une seule approbation en base. Fermeture physique et reprise multi-postes restent ouvertes.

## Justificatif privé

Type PAYOUT_PROOF distinct des dossiers livreurs/catalogue. Téléversement seulement en PROCESSING, propriétaire = opérateur qui téléverse puis confirme. La finalisation vérifie taille/MIME/signature de fichier ; scan antivirus obligatoire en staging/production selon configuration existante ; gel sous une clé `payouts/<id>/verified/...` jamais exposée au PUT signé. Contrôle de l’ETag pour lecture de signature, scan antivirus et copie afin de traiter la même version de l’objet. Aucune URL privée publique ou persistée dans le règlement.

Un justificatif déjà lié au règlement payé est lisible par finance.payout ; avant confirmation, seul son propriétaire peut le lire tant que PROCESSING. Les routes génériques de document refusent la finalisation et le téléchargement des preuves finance. Après paiement, un fichier alternatif non lié n’est pas exposé. Une pièce vérifiée signifie contrôles techniques, pas authenticité bancaire. La preuve doit avoir été téléversée par l’acteur qui confirme ; partage entre opérateurs/double validation à définir séparément.

L’écran choisit un PDF/PNG/JPEG de 1 octet à 5 Mio, dépose les octets via un client HTTP séparé sans bearer ni suivi de redirection, puis attend la vérification serveur. Une finalisation interrompue reprend le même fileId sans second dépôt. Les octets et URL ne sont pas journalisés. Ouverture privée sur un second clic explicite, suppression du lien à expiration, changement de session, arrière-plan ou fermeture du composant. Confirmation : montant serveur non éditable, référence normalisée, moyen, date locale convertie en UTC, motif et attestation explicite du paiement déjà réalisé hors application. Aucun rejet après PROCESSING.

## Migration et déploiement

Migration additive `20261018020000_manual_driver_payouts` : version (défaut 0), paymentReference, paymentMethod, paidAt, proofFileId (FK StoredFile avec RESTRICT), deux index uniques. Contrainte manuelle `DriverPayout_manual_payment_fields` NOT VALID : nouvelles écritures PAID exigent tous les champs ; aucune preuve historique fabriquée pour d’anciens PAID. Recenser/réconcilier les anciennes lignes avant une validation explicite de la contrainte ; ne pas la valider en masse sans contrôle.

Migration appliquée uniquement à miadounou_platform_test. Avant déploiement : sauvegarde restaurable, audit des statuts historiques, migration puis backend, puis interface A4.3. Retour applicatif en conservant colonnes, pièces et écritures ; ne pas supprimer le registre ou rétrograder un PAID. Un backend ancien peut encore lire le schéma, mais ne doit plus être utilisé pour écrire des transitions de règlement après activation. Pas de script destructif de rollback SQL automatique.

## Preuves et limites

Résultats datés dans PROJECT_STATE.md. Intégration HTTP/PostgreSQL/Redis : scénario payé unique, rejeu/concurrence, preuve absente, montant faux, rejet après traitement refusé, référence réutilisée refusée avec rollback des écritures, rejet avant traitement libérant la réserve, gains insuffisants bloqués, lecture Dely cohérente. Preuve S3 de cette intégration = métadonnées synthétiques préparées ; la signature/gel/expiration/rôles du stockage sont testés avec doubles explicites. Ces preuves du lot backend initial ne comportaient ni prestataire réel, ni transfert bancaire, ni recette navigateur/stockage réel. Le complément A4.3b a depuis vérifié le vrai dépôt, gel, téléchargement et finalisation idempotente sur MinIO local avec PDF synthétique via le client Flutter réel (1/1), puis PAID et deux écritures uniques en base jetable. La recette navigateur Finance reste ouverte ; voir docs/testing/ADMIN_A4_MANUAL_PAYOUT_VALIDATION.md.


### Disponibilité des transactions — 19 octobre 2026

Le filtre commun mappe Prisma P2028 vers HTTP 503 / PROVIDER_UNAVAILABLE (auparavant 409). P2034/P2002 conservent 409. Une réponse 503 à une mutation ne prouve pas son absence : relire le reçu et le règlement, puis reprendre la même demande idempotente si nécessaire. Aucun rejeu automatique avec une nouvelle clé. Le login et le refresh attendent une connexion jusqu’à 10 s, avec transaction bornée à 15 s ; MFA et révocation restent inchangés. Le chargement initial du dashboard hors 401/403 ne ferme plus une session Admin valide ; le périmètre et les permissions restent obligatoires.


### Recette locale du limiteur — 19 octobre 2026

IDENTITY_REDIS_COMMAND_TIMEOUT_MS configure le délai des commandes Redis de l’identité : entier de 100 à 10000 ms, défaut 3000 ms conservé. Une valeur invalide empêche le démarrage. Le lanceur navigateur de QA local utilise 10000 ms pour tolérer une pause locale pendant la recette, sans modifier les quotas, le MFA ni répéter les scripts. Un résultat incertain reste refusé ; augmenter le délai ne justifie pas un rejeu automatique. Configuration partagée Express/Dely/Admin, aucun changement de réponse ni de schéma. Recette auditeur Web validée : voir testing/ADMIN_A4_AUDITEUR_2026-10-19.md.
