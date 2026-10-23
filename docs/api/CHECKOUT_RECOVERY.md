# Reprise d’une commande après réponse perdue

Date : 17 octobre 2026. Périmètre : Express et Core API commun. Ajout compatible, sans migration.

## Contrat ajouté

`GET /api/v1/orders/by-quote/:quoteId`

- Authentification requise, rôle CUSTOMER. `quoteId` doit être un UUID valide.
- Retourne la commande courante appartenant à cet utilisateur et créée à partir de ce devis, dans l’enveloppe standard `{ data, meta }`.
- `Cache-Control: no-store`. Aucun effet d’écriture, réservation, paiement ou événement.
- 400 : UUID invalide ; 401 : session absente/invalide ; 403 : rôle interdit ; 404 : aucune commande appartenant au client pour ce devis. Ne pas distinguer le devis inconnu de celui d’un tiers.
- Le devis peut avoir expiré après création : la lecture de la commande déjà créée reste possible. Elle ne rend pas la commande à nouveau payable ; les contrôles de `POST /payment-intents` restent applicables.

`POST /orders` reste inchangé : un devis utilisé avec une nouvelle clé conserve son conflit. Cette nouvelle lecture permet de résoudre ce conflit sans changer les règles de création ou d’idempotence.

## Express

Après un conflit 409, une erreur serveur 5xx ou une erreur transport sans statut pendant la création, le repository tente une seule lecture de récupération sur **le même devis**. Il vérifie le devis renvoyé avant d’utiliser l’identifiant de commande pour la demande de paiement existante. Le chemin réel utilise les clés enregistrées avec son contexte ; le mode sans stockage injecté conserve les clés en mémoire.

Si aucune commande n’est trouvée, l’erreur initiale est conservée : aucun nouveau devis et aucun paiement ne sont créés par cette récupération. Les erreurs de validation/authentification ne déclenchent pas cette lecture. Les droits sont appliqués côté serveur, même si un client connaît le devis d’un tiers.

La page paiement n’annonce plus « paiement échoué » sur une simple erreur réseau ou d’ouverture de page. Elle indique que l’étape n’a pas pu être terminée et invite à vérifier les commandes ; seul le serveur confirme l’état du paiement.

## Reprise locale entre lancements

Le chemin réel configuré dans `express/lib/main.dart` utilise désormais `CheckoutRecoveryStore` avec SharedPreferences, dépendance déjà adoptée. Le seul contenu mémorisé est une version de format, `quoteId`, les clés UUID `orderKey`, `paymentKey`, `resolveKey`, puis `orderId` quand il est connu. Aucun prix, article, adresse, lien de paiement, code OTP ou token d’authentification n’est enregistré. Le namespace utilise séparément l’API normalisée et l’identifiant fourni par `/me`, encodés sans ambiguïté ; une autre API ou un autre compte ne charge pas cette reprise. Les URL API avec identifiants, paramètres ou fragment sont refusées.

La réservation locale est attendue avant `POST /orders` ; une panne de stockage ou un enregistrement illisible bloque une nouvelle création. Une seule reprise est réservée par compte/environnement dans le processus. La file d’accès partagée empêche deux instances locales du repository de remplacer leurs reprises et ordonne les purges après les écritures déjà commencées. Les écritures tardives sont aussi refusées après changement de session.

Après arrêt complet, la reconnexion reste nécessaire : les jetons restent en mémoire. Le panneau de reprise est disponible dans **Paiement** et **Mes commandes**. Son affichage ne fait que lire ; l’utilisateur choisit :

- **Reprendre la commande** : relire d’abord le serveur, ou rejouer la création d’origine avec sa clé si aucune commande n’est trouvée. Lire ensuite l’état courant avant toute demande de paiement. Une commande déjà payée ou terminée ne déclenche pas une nouvelle intention. Après vérification, ouvrir son détail pour poursuivre les actions autorisées.
- **Vérifier et clôturer** : demander confirmation, puis résoudre côté serveur. Si une commande existe, ouvrir son détail ; sinon clôturer son devis avant de libérer la reprise locale. Un devis checkout courant peut ensuite être recalculé.

Une reprise ne remplace pas silencieusement le nouveau panier. Le panier modifié n’est pas effacé lors d’une récupération ; l’interface invite à le vérifier avant une nouvelle commande. Sur le checkout normal, le contexte n’est acquitté qu’après traitement du panier et relecture de la commande. Si une requête ou une vérification échoue, la reprise reste disponible. La déconnexion purge uniquement la reprise du compte identifié sur l’API courante, même si la déconnexion distante échoue ; elle conserve celles des autres comptes/environnements. Une réponse tardive d’une ancienne déconnexion ne purge pas les identifiants et le contexte de la session de remplacement. La déconnexion n’annule pas une commande envoyée : son état reste consultable dans l’historique après reconnexion.

### Limites

Les préférences sont une **aide à la reprise**, pas un registre financier ni une garantie de synchronisation disque après une coupure brutale. Leur effacement, un navigateur différent ou un autre appareil nécessitent de retrouver la commande dans l’historique serveur. La file locale n’est pas un verrou distribué entre onglets/processus ; le backend garantit toujours l’unicité par devis et l’idempotence des effets. La recette d’une fermeture physique de l’application sur Android/iOS reste distincte des tests automatisés qui recréent les objets avec un stockage simulé conservé. Aucun paiement n’est automatiquement confirmé au redémarrage.

## Résolution atomique d’un devis interrompu

`POST /api/v1/checkout/quotes/:quoteId/resolve`, corps vide, `Idempotency-Key` UUID obligatoire, CUSTOMER authentifié. Réponse 200, enveloppe standard et `Cache-Control: no-store` :

```json
{"data":{"outcome":"ORDER_FOUND","orderId":"UUID"},"meta":{"requestId":"..."}}
```

ou `data: { "outcome": "QUOTE_CLOSED" }`.

La transaction sérialisable verrouille/met à expiration le devis appartenant au client, puis recherche sa commande. Elle concurrence la même ligne que la prise de devis dans `POST /orders` : une création a déjà gagné et sa commande est retournée, ou le devis est clôturé et une création tardive échoue. Une résolution sans commande est auditée (`checkout.quote_closed`). Les réservations d’une commande existante, son paiement, sa livraison et ses remboursements ne sont pas modifiés. Les résultats sont rejouables avec la clé d’origine ; le client relit les données courantes d’une commande retrouvée.

400 : UUID ou clé invalide ; 401 : session requise ; 403 : rôle interdit ; 404 : devis absent/non possédé ; 409 : clé réutilisée pour une autre action. Aucune migration ou nouvelle machine à états. Déployer cette route avant le frontend persistant ; une erreur/route absente conserve la reprise locale et ne déclenche pas une autre commande.

## Vérification

Tests commerce : lecture après expiration du devis, absence d’écriture, propriétaire, devis inconnu, UUID invalide, rôle interdit, résolution sans effet financier et rejeu. Intégration HTTP/PostgreSQL/Redis : récupération de la commande unique, `no-store`, isolation, absence de nouvelle réservation et trois courses création/clôture. Tests Express : contexte conservé entre instances, reprise explicite avec la clé d’origine, paiement déjà confirmé, isolation des comptes/API, purge même en cas d’échec distant, réponses/refresh/déconnexion tardifs, stockage indisponible ou corrompu, réservation concurrente, panneau 320×480 et confirmation. Résultats du lot : 52/52 pour la suite Express, 67/67 identité/commerce et 15/15 en intégration ; analyse Express sans erreur/avertissement, 51 informations, et TypeScript réussi. Ces tests ne sont pas une recette physique sur téléphone.

Déployer le backend avant le frontend pour bénéficier de la reprise. Avec un ancien backend, la lecture 404 conserve l’erreur de création ; aucun contournement des contrôles de commande. Aucun prestataire réel sollicité par ces tests.

## Correction transversale rencontrée pendant la recette

La recette a reproduit des expirations Prisma P2028 lors de sept vérifications OTP concurrentes sur un même challenge. `verifyOtp` conserve sa transaction et son incrément conditionnel à cinq tentatives ; elle utilise désormais une attente d’acquisition maximale de 10 secondes et un délai de transaction de 15 secondes, au lieu des délais Prisma par défaut. L’attente reste bornée, sans rejeu automatique d’une vérification et sans modification du code OTP, de son expiration ou du rate limiting. Ce changement tolère davantage de contention ; il ne constitue pas une mesure de performance de production. Après correction : 66 tests identité/commerce et 14 tests d’intégration réussis, sans relâcher les assertions de sécurité ; les échecs précédents restent consignés au journal.
