> Décision du 17 octobre 2026 : l'interface officielle est Flutter Web dans admin/, connectée directement au Core API NestJS. Les descriptions et lots Next.js/BFF ci-dessous sont historiques et ne doivent pas recréer admin-web/. Voir [ADR 0002](../decisions/0002-admin-flutter-web.md) et [le guide Flutter](../../admin/README.md). Les contrats backend restent applicables.

# Admin — reprises de mutations et sessions (L05)

Date : 2026-10-16. Périmètre : prototype Flutter Web Admin et Core API NestJS. Express/Dely conservent leurs contrats et les services métier communs. La cible Next.js de production reste à implémenter en L07.

## Contrat d'intention

Routes authentifiées `/api/v1/admin/mutation-intents` :

| Méthode / suffixe | Usage |
| --- | --- |
| POST collection | `{key UUID, operation, resourceId UUID, kitchenId UUID, payload}` : prépare un contenu validé et figé |
| GET collection | Pagination `page/limit`, filtre cuisine, intentions personnelles non classées |
| GET `/:key` | Vérifie les droits actuels et recherche le reçu métier avant toute reprise |
| POST `/:key/execute` | `{kitchenId}` : exécute ou rejoue avec la même clé |
| POST `/:key/acknowledge` | `{kitchenId}` : classe un résultat terminal ; ne modifie pas l'opération métier |
| POST `/:key/abandon` | `{kitchenId}` : abandonne exclusivement une intention PREPARED jamais démarrée |

Réponse : `key, operation, resourceId, kitchenId, payload, state, result, lastStatus, createdAt, expiresAt, leaseUntil`, dans l'enveloppe API existante. `result` n'est exposé qu'à l'état CONFIRMED. Les empreintes, jetons de verrou et métadonnées internes d'affectation ne sont pas exposés. Les rôles, l'affectation de l'utilisateur et la cuisine réelle de la ressource sont revérifiés à chaque consultation/action. Un changement de rôle ou d'affectation bloque la reprise ; réconciliation par une personne autorisée requise.

Opérations : `order.cancel`, `order.refund` (ADMIN seulement), `kds.start`, `kds.complete`, `ingredient.adjust`, `product.adjust`, `product.archive`, `purchase.receive`, `dispatch.offer`, `dispatch.assign`, `dispatch.reassign`. Les DTO et services métier existants valident encore les soldes, réservations, transitions et disponibilités. Le raccordement des écrans achats/dispatch reste respectivement L11/L08 ; L05 fournit leur contrat et méthodes SDK, sans présenter leurs écrans de démonstration comme intégrés.

États : PREPARED, IN_PROGRESS, UNKNOWN, CONFIRMED, FAILED. Une clé déjà préparée avec un autre contenu est refusée (409). Une contrainte PostgreSQL partielle interdit deux intentions non résolues pour le même utilisateur et la même ressource, y compris entre onglets. Elle n'empêche pas deux utilisateurs d'exprimer deux intentions distinctes ; les invariants métier restent serveur.

Le bail d'exécution dure 120 secondes. Le service natif lie l'empreinte de son reçu à l'intention **dans la même transaction que les effets et la clé d'idempotence**. Le jeton et le bail sont contrôlés dans cette transaction : une ancienne exécution remplacée ne peut pas écrire tardivement. Un reçu déjà committé permet de confirmer l'intention après interruption du processus, sans refaire le remboursement ou l'ajustement. Les 400/403/404/409/422 sans reçu sont des refus ; les erreurs réseau/503 et autres résultats incertains restent UNKNOWN. Une opération démarrée ne peut pas être abandonnée ni classée tant que son résultat est inconnu.

La fenêtre de reprise est de **6 jours**, inférieure à la rétention actuelle de 7 jours des clés métier. Après expiration sans confirmation, l'exécution est bloquée (410) et l'intention reste visible : ne jamais la supprimer pour forcer une nouvelle écriture. Réconcilier les écritures, le reçu, l'audit et le prestataire applicable avant intervention. Aucun nettoyeur automatique de cette nouvelle table n'est ajouté ; définir la rétention opérationnelle et mesurer sa volumétrie avant pilote.

CONFIRMED signifie **écriture métier enregistrée**, pas virement ou remboursement prestataire effectivement réglé. Les machines à états commande/paiement/production/livraison restent distinctes.

## Prototype Admin

Les actions sensibles utilisent par défaut `AdminMutationStore` : UUID stable, copie canonique du payload, verrou par ressource, lecture du reçu avant exécution/reprise, puis classement automatique du résultat confirmé. Le bandeau « Opérations à reprendre » restaure les intentions depuis le serveur après reconnexion/rechargement et présente le motif/montant/variation figés. Changer le contenu d'une intention incertaine est refusé. Une nouvelle action après un résultat terminal constitue une nouvelle intention explicite. Le mode global reste en lecture seule ; choisir la cuisine pour reprendre, abandonner ou classer.

Les surcharges SDK avec `idempotencyKey` explicite conservent les routes métier historiques pour les consommateurs qui gèrent eux-mêmes leur intention. Leur appelant doit conserver clé et contenu ; elles ne fournissent pas à elles seules la restauration L05. Les contrôleurs Admin utilisent la voie durable par défaut.

Délai HTTP : 20 secondes, incluant lecture du corps. Aucun retry automatique d'une mutation sur 429/503/timeout ; le résultat est vérifié puis proposé à la reprise avec la même clé. Un timeout n'annule pas une transaction serveur en cours. Les contrôleurs verrouillent leurs actions pendant la mutation et sa recharge ; les réponses d'une ancienne cuisine/session sont rejetées.

Tokens uniquement en mémoire. Logout efface immédiatement tokens, périmètre, périodes et intentions locales, puis tente la révocation distante sans refresh. Le contrôleur garantit sa sortie locale dans `finally`, même hors ligne. Une révocation distante échouée peut laisser la session serveur valable jusqu'à son expiration : ne pas confondre sortie locale et révocation confirmée.

Les 401 concurrents partagent un renouvellement ; un 401 tardif provenant de l'ancien access token rejoue avec le token déjà renouvelé. Clé et corps figé sont conservés. Un refresh refusé ou incertain impose la reconnexion plutôt que de réutiliser aveuglément un refresh token potentiellement déjà tourné. Les réponses tardives de refresh/logout ne restaurent pas une session fermée et n'effacent pas une nouvelle connexion. Les 403, 429 et 503 ordinaires ne déconnectent pas arbitrairement.

## Stratégie Next.js retenue pour L07 — conception, non implémentée

Un BFF côté serveur détient les secrets de session. Le navigateur reçoit un identifiant opaque en cookie HttpOnly, Secure en production, SameSite adapté au parcours d'authentification, durée bornée et révocable. Aucun access/refresh token dans localStorage/sessionStorage ni dans les props client. Les mutations exigent vérification de session/permissions/périmètre côté Core API ainsi que protection CSRF et vérification Origin côté BFF ; GET n'exécute jamais une action métier.

Le renouvellement est coordonné par session, y compris entre instances BFF, avec rotation atomique et invalidation terminale. Le proxy conserve la même clé/contenu pour une reprise autorisée et distingue échec certain/résultat inconnu. Le rechargement lit les intentions Core API de l'utilisateur courant ; aucune clé de session n'est sauvegardée avec le brouillon. Déconnexion : destruction du cookie local même si la révocation Core API échoue, puis suivi séparé de cette révocation. Les détails de cookie, CSRF, stockage serveur et coordination multi-instance devront être testés dans le vrai shell L07 ; ils ne sont pas déclarés disponibles dans le prototype.

## Migration et retour arrière

Migration : `backend/prisma/migrations/202610160001_admin_mutation_intents/migration.sql` (table, FK, CHECK états, index et contrainte unique partielle). Prisma ne représente pas l'index unique partiel dans le modèle : préserver ce SQL dans toute migration ultérieure. Aucune donnée existante réécrite.

Ordre : sauvegarde et recette PostgreSQL isolée ; `npm run prisma:generate`/build ; appliquer `npm run prisma:deploy` dans l'environnement autorisé ; déployer l'API, vérifier le contrat, puis Admin. Ne pas déployer Admin L05 contre une API sans ces routes/table. Les migrations n'ont pas été appliquées à une base réelle pendant ce lot.

Retour arrière applicatif : désactiver les actions sensibles et conserver la table/les clés pour réconciliation ; le client historique crée de nouvelles clés et ne doit pas exécuter de nouvelles actions sur des intentions encore incertaines. Ne pas supprimer l'index/table pour lever un blocage. Après export sécurisé et résolution de toutes les intentions, une migration de retrait séparée peut exécuter `DROP TABLE "AdminMutationIntent";` puis retirer les relations Prisma. Ne pas exécuter cette suppression sur des opérations non résolues. Cette procédure est documentée, non exécutée.

## Recette avant pilote

Tests locaux avec doubles explicites : contenu figé, clé stable, réponse perdue après commit, rechargement, double clic, droits/cuisines, bail remplacé, erreurs et expiration, sessions concurrentes et logout hors ligne. Ils ne remplacent pas la vérification PostgreSQL de l'index partiel, de l'isolation et des processus concurrents, ni les E2E navigateur/API, le crash réel du serveur, un prestataire de paiement ou la stratégie Next.js en production.


Validation finale locale L05 : 71/71 tests Admin, 4/4 sondes d’audit ; backend 192 tests dont 190 réussis et 2 intégrations PostgreSQL optionnelles ignorées. Analyse Flutter sans problème, lint/build backend et validation Prisma réussis ; build Web réussi et dry-run Wasm réussi. Avertissement CupertinoIcons préexistant. Migration/rollback PostgreSQL, E2E réel et prestataires non testés, conformément aux limites ci-dessus. Bilan détaillé dans ../PROJECT_STATE.md.

## Application locale — 2026-10-16

La migration `202610160001_admin_mutation_intents` a été appliquée par `npm run prisma:deploy` sur PostgreSQL local `127.0.0.1:5434/miadounou`. Prisma confirme les huit migrations à jour. Sauvegarde préalable au format pg_dump personnalisé : `backend/.local-backups/pre-l05-4893e6c723c0478fb43efe44b54ba553.dump` (145888 octets), répertoire exclu de Git.

Le script `backend/scripts/verify-admin-mutations.cjs` a vérifié sur PostgreSQL réel l’index unique partiel, une seule exécution idempotente et le rejet d’un ancien jeton ; toute la transaction de vérification a été annulée. Il ne valide pas un remboursement prestataire, un crash multi-processus ni une restauration de sauvegarde.
