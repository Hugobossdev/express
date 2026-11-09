> Décision du 17 octobre 2026 : l'interface officielle est Flutter Web dans admin/, connectée directement au Core API NestJS. Les descriptions et lots Next.js/BFF ci-dessous sont historiques et ne doivent pas recréer admin-web/. Voir [ADR 0002](../decisions/0002-admin-flutter-web.md) et [le guide Flutter](../../admin/README.md). Les contrats backend restent applicables.

# Catalogue Admin — L10, première tranche

17 octobre 2026. Cible : `admin-web/` Next.js ; Core API unique conservé.

## Consultation livrée

Le BFF autorise GET `/api/v1/admin/catalog/products` et
`/api/v1/admin/catalog/products/:id`. Les routes et les données métier
existaient déjà ; leurs projections de réponse sont maintenant documentées dans
OpenAPI et générées dans `packages/api-contracts/core.d.ts`.
L'autorisation `catalog.read` et les contrôles ADMIN/STAFF restent au Core.

L'interface envoie `page`, `limit=25`, `search` (nom) et la cuisine UUID choisie.
La vue globale omet le filtre uniquement pour les comptes autorisés par le shell.
Le détail affiche prix XOF, version, préparation, stocks physique/réservé/disponible,
variantes, allergènes et groupes de choix enregistrés. Les données JSON historiques
non lisibles sont signalées sans les convertir silencieusement en règles valides.
Une absence d'allergènes renseignés ne garantit pas une absence de contamination.

Une nouvelle sélection, une recherche et un changement de page effacent le détail.
Changement de cuisine ou de module : démontage du composant et invalidation des
réponses en attente. Une erreur, notamment 403, retire les données ; 401 termine
la session. Actualisation manuelle et cadence existante du shell réutilisées.

## Compatibilité et suite

Aucune migration, dépendance, route mobile, règle de prix, réservation
ni snapshot commandé modifié. Retour arrière : retirer le composant du shell et
les deux lectures de la liste BFF ; les annotations de réponse sont additives.

L10 reste ouvert : création, variantes/catégories/images, publication et archivage
Next, prévisualisation via validation centrale et recettes restent à raccorder.
La deuxième tranche ci-dessous ajoute l'édition ciblée.

Les tests navigateur utilisent un Core HTTP explicitement synthétique, Next/BFF
et Redis réels. Ils couvrent 26 produits, recherche au-delà de la première page,
détail, changement de cuisine pendant une réponse et refus 403. Les tests support
L09 sont rejoués séparément dans la même série. Résultats : `PROJECT_STATE.md`.

## Édition versionnée — deuxième tranche

`PATCH /api/v1/admin/catalog/products/:id/configuration` accepte `CatalogEditDto`
et exige `Idempotency-Key` UUID. Permission `catalog.write` contrôlée par le
guard et le service ; cuisine active et affectée, article non archivé, périmètre
STAFF conservé. L'interface interdit l'édition dans la vue globale.

Champs obligatoires : `expectedVersion`, `reason`, `name`, `basePriceMinor`,
`available`, `prepMinutes`, `configurable`, `allergens`, `modifierGroups`.
Null, champs étrangers et fractions monétaires refusés. Groupes/options réutilisent
les DTO et `validateCatalog` existants : identifiants uniques, choix unique/multiple,
min/max réalisables, suppléments entiers, disponibilités et incompatibilités connues.
Les dépendances conditionnelles ne figurent pas dans ce contrat ; aucune règle
nouvelle n'est inventée. Les configurations historiques contenant des champs
inconnus sont bloquées en édition pour préserver leurs règles.

La transaction sérialisable compare la version consultée et écrit par condition
sur cette version. Deux éditions concurrentes : une seule réussit, l'autre reçoit
409 sans effet. Aucun remplacement automatique de la version du brouillon.
L'interface conserve le brouillon et impose de fermer/relire avant une autre édition.

Clé, contenu, reçu et effets sont atomiques via l'idempotence centrale existante
(conservation de sept jours). Rejeu identique : même résultat sans effet doublé ;
même clé/autre contenu : conflit. Une réponse incertaine fige le formulaire et
permet de reprendre la même clé et le même contenu. Pas de mutation automatique.
Le suivi navigateur reste local au composant : après fermeture/rechargement,
relire le produit. Pas de reprise persistante via le registre L05 pour cette route.
La version protège aussi d'une nouvelle écriture depuis un ancien brouillon après
perte de sa clé. Le formulaire reste monté pendant les actualisations et occupe
la vue du produit, sans permettre de sélectionner un autre produit en parallèle.

Audit `catalog.updated` avec motif et outbox corrélée : cuisine, versions et prix
de base avant/après. Variantes, catégorie, marque, image, métadonnées, stocks et
snapshots historiques conservés. Les nouveaux calculs consomment les groupes
modifiés via `commerce/pricing`, sans moteur de prix Admin concurrent.
Les suppressions laissant une incompatibilité inconnue sont refusées au serveur :
retirer explicitement les références concernées avant de supprimer leurs choix.

Le PUT historique reste compatible et n'acquiert pas implicitement cette
précondition : ne pas déclarer les anciens éditeurs protégés contre les
brouillons obsolètes. Retour arrière : désactiver l'éditeur/BFF avant retrait de
la route serveur ; conserver données, audits et reçus, sans rollback automatique
des prix. Aucune migration à annuler.

Tests supplémentaires : édition/reprise après réponse perdue, reload, conflit et
lecture seule sur ordinateur/tablette ; PostgreSQL isolé pour concurrence,
rejeux, audit/outbox, périmètre, stock/variantes/snapshots conservés et moteur de prix.
