# Admin — pagination et recherche L03

Date : 15 octobre 2026. Périmètre : prototype Admin Flutter Web et Core API NestJS.

## Contrat de lecture

Les collections utilisent les contrats existants `page` (1 à 10000), `limit` (1 à 100), `items`, `total`, `hasMore`. L'interface lit 25 lignes par page et affiche le nombre présenté, le total filtré et la page courante. Ce sont des pages à offset, pas des curseurs. Chaque lecture serveur conserve son tri secondaire par ID et compte les résultats dans la même transaction que la sélection.

Les neuf listes opérationnelles sont paginées dans l'interface : commandes, KDS, produits, ingrédients, mouvements, recettes, paiements, remboursements et réconciliation. Les catégories et les choix de produits/ingrédients du formulaire recette restent des collections complètes, contrôlées page par page ; les choix recette sont chargés uniquement à l'ouverture du formulaire.

L'appel Dart `fetch*(page: n, limit: 25)` lit une seule page. L'omission de `page` conserve la collecte complète introduite dans la tranche 1, pour compatibilité et choix de formulaires. Une page tronquée ou contenant des doublons est refusée. Une page devenue inexistante après suppression ramène le contrôleur à la dernière page valide, sans perdre ses filtres.

## Champs recherchables et filtres

`search` est une chaîne normalisée, limitée à 100 caractères. Les recherches UI attendent 350 ms après la dernière saisie. Une nouvelle saisie invalide immédiatement la réponse précédente, y compris pendant cette attente.

| Collection | Recherche serveur | Filtre supplémentaire utilisé |
|---|---|---|
| `/admin/orders` | UUID complet de commande ; nom ou téléphone du client et instructions sans distinction de casse ; district par recherche JSON existante, sensible à la casse | `view` décrit ci-dessous ; filtres existants `status`, `productionStatus`, `paymentStatus`, `from`, `to` conservés |
| `/admin/kds/tickets` | UUID complet du ticket ou de la commande ; instructions de commande sans distinction de casse | `status` : `QUEUED`, `PREPARING`, `READY` ; sans filtre, tickets actifs existants |
| `/admin/catalog/products` | Nom sans distinction de casse | Nouveau `categoryId` UUID ou `uncategorized=true` via `ProductsQueryDto` (exclusifs) |
| `/admin/ingredients` | Nom sans distinction de casse, comportement existant | Périmètre cuisine |
| `/admin/stock-movements` | Nom ingrédient, motif ou référence sans distinction de casse | Période de 30 jours fixée entre navigations, recalée par Actualiser ou après mutation |
| `/admin/recipes` | Nom sans distinction de casse, comportement existant | Périmètre cuisine |
| `/admin/payments` et `/admin/finance/reconciliation` | Fragment de référence paiement/commande, prestataire ou statut, sans distinction de casse | Période et cuisine |
| `/admin/refunds` | Fragment de référence remboursement/commande, motif ou statut, sans distinction de casse | Période et cuisine |

Les recherches financières utilisent `strpos` et des paramètres SQL ; `%`, `_`, quotes et autres caractères sont traités comme du texte littéral. Le prédicat est identique pour les lignes et le total. La synthèse financière conserve la totalité de la période et n'est pas réduite par les recherches dans les listes.

`OrdersQueryDto.view` est un groupe de consultation dérivé des enums existants, et ne crée aucun nouveau statut :

- `new` : commande CREATED/CONFIRMED/FULFILLING et production NOT_STARTED/QUEUED.
- `preparing` : production PREPARING, commande non terminale.
- `ready` : production READY, commande non terminale et livraison avant retrait.
- `delivering` : livraison PICKED_UP/TO_DROPOFF/ARRIVED, commande non terminale.
- `closed` : commande COMPLETED ou CANCELED.
- `problems` : paiement FAILED ou livraison FAILED/RETURN_REQUIRED. Aucun incident de poste de production n'est inventé.

Ces groupes sont combinés par AND avec la cuisine, la période, les filtres de statut explicites et la recherche. Les contrôles STAFF continuent de refuser une cuisine différente avant l'accès aux données. Les ressources financières restent réservées à ADMIN.

## Actualisation et limites

Les pages, recherches et filtres restent en mémoire dans chaque contrôleur lors d'une mutation, d'un retry ou d'une actualisation. Les trois listes de stocks et les trois listes financières ont des pages/recherches indépendantes. Le changement de cuisine recrée les contrôleurs conformément à L02 ; les réponses de l'ancien contexte restent rejetées. Les changements de module/cuisine recréent les contrôleurs et réinitialisent leurs recherches/pages ; depuis L04, la sélection de dates finance reste en mémoire de session. Aucun filtre n'est persisté après déconnexion ou rechargement de l'application.

Depuis L04, les bornes financières sont résolues par le serveur dans le fuseau métier, affichées avec ce fuseau et réutilisées sur toutes les pages ; voir [ADMIN_REPORTING_METRICS.md](ADMIN_REPORTING_METRICS.md). Choisir à nouveau 7/30/90 jours recalcule les bornes et revient à la première page. Les définitions d'indicateurs et le fuseau métier restent dans L04.

Les compteurs KDS et stock faible concernent la page affichée. Une réconciliation sans anomalie ne valide que les paiements de cette page ; les autres pages restent à consulter. Une erreur de refresh est explicitement distincte d'une liste vide et désactive la navigation jusqu'au retry.

L'ordre est stable pour un jeu de données stable. Une pagination à offset ne garantit pas un snapshot entre deux requêtes en présence de créations/suppressions concurrentes ; une actualisation reste nécessaire. Les choix exhaustifs des formulaires peuvent encore consommer beaucoup de mémoire sur de très grands catalogues ; une recherche distante dédiée aux sélecteurs pourra remplacer cette collecte sans limiter les choix à la page affichée. Aucune mesure de charge sur PostgreSQL réel n'a été réalisée.

## Déploiement et retour arrière

Déployer l'API avec les DTO/recherches avant l'Admin : une ancienne API peut refuser les nouveaux paramètres `view` et `categoryId`. Les anciens clients qui omettent ces paramètres gardent leur contrat. Les DTO de listes exposent également leurs paramètres et bornes dans OpenAPI via les décorateurs Swagger. Aucun changement de table, migration, événement, état métier, prix ou accès Express/Dely. Retour arrière : restaurer les fichiers Admin et backend du lot ; aucune opération de données n'est nécessaire. Ne pas retirer les paramètres côté serveur avant les clients qui les utilisent.

## Preuves automatisées

`admin/test/paged_lists_test.dart` : navigation de 275 commandes, résultat recherché au-delà de la première page, conservation après mutation, retour après suppression de dernière ligne, recherches obsolètes pendant debounce, indépendance finance/stock, choix complets de recettes et parcours UI commandes/KDS. Les tests HTTP sont simulés.

`backend/src/modules/admin/test/admin.test.cjs` : validation des DTO, combinaison périmètre/recherche/filtres avant pagination et count, recherches KDS/catalogue/stock et liaison des paramètres SQL financiers. Les accès Prisma sont des doubles ; cela ne remplace pas une recette PostgreSQL et navigateur avec vrais comptes.
