# Périmètre cuisine Admin — lot L02

Date : 15 octobre 2026. Backend partagé NestJS ; interface existante Flutter Web.

## Contrats

### Lecture des cuisines actives autorisées

`GET /api/v1/admin/kitchens?page=1&limit=100`

Rôles ADMIN/STAFF, bearer obligatoire. Pagination `PageDto` existante : page
1–10000, limite 1–100 (défaut 25). Filtre optionnel `kitchenId` UUID.
Réponse enveloppée : `{items: [{id, name}], total, page, limit, hasMore}`.
Ordre stable nom/id. Aucune donnée privée de cuisine renvoyée.

- ADMIN : cuisines actives, ou cuisine active demandée.
- STAFF : cuisine active attribuée par le serveur uniquement. Un filtre différent
  ou l’absence d’affectation est refusé 403 avant lecture des données.
- Cuisine attribuée inactive : liste vide ; l’interface bloque les modules réels.

Le chargement Admin suit toutes les pages avec `hasMore`, refuse une pagination invalide et ne crée
aucun résultat fictif si la route manque ou échoue.

### Filtre de liste dispatch

`GET /api/v1/admin/dispatch/jobs?limit=50&offset=0&kitchenId=<UUID>`

Extension additive : `DispatchJobsQueryDto` reprend la pagination offset existante
et accepte désormais `kitchenId`. Sans filtre, ADMIN conserve la liste globale ;
STAFF reste limité à son affectation. Une cuisine étrangère est refusée 403.
Les DTO de pagination Dely et les listes d’offres ne changent pas.

L’écran Dispatch reste local/démo jusqu’à L08. Ce filtre prépare son raccordement,
sans déclarer l’attribution réelle opérationnelle depuis l’interface actuelle.

## État partagé dans Admin

`AdminKitchenScope` utilise les UUID réels et une révision de contexte. À la
connexion, l’Admin lit `/me`, charge les cuisines autorisées, choisit la première
cuisine disponible et affiche explicitement son nom. STAFF n’a que sa cuisine.
ADMIN peut ensuite choisir une autre cuisine ou « Toutes les cuisines ».
Le choix dure pendant la session ; aucune persistance navigateur n’a été ajoutée.

La vue globale est en consultation seule dans l’interface. Elle ne constitue
pas une nouvelle permission serveur et ne change pas les droits ADMIN des
autres clients autorisés. Pour une mutation depuis l’interface, sélectionner
une cuisine précise.

Le client transmet `kitchenId` uniquement aux collections dont le DTO le prend
en charge : dashboard, commandes, tickets KDS, produits, ingrédients,
mouvements, recettes, finance/paiements/remboursements/rapprochement,
dispatch/jobs et achats. Catégories et liste des cuisines restent globales
selon leurs autorisations existantes ; aucun filtre inconnu n’est injecté dans
les DTO de détail ou d’offres.

## Changement de contexte et mutations

- La révision augmente au changement, à la reconfiguration et à la fermeture
  de session.
- Les dialogues de l’ancien contexte sont fermés, le dashboard précédent est
  effacé et les pages connectées/contrôleurs sont recréés.
- Les réponses arrivées après changement sont ignorées ; les contrôleurs
  détruits ne notifient plus l’interface. Dans un même contexte, la dernière
  lecture lancée reste prioritaire.
- Un ancien contrôleur ne peut pas démarrer une mutation. Les callbacks de
  commande et de confirmation KDS vérifient aussi le contexte.
- Une requête portant explicitement une autre cuisine est refusée côté client.
  Les vérifications de rôle et de ressource côté serveur restent obligatoires.
- Si la cuisine change pendant le refresh de token, aucune mutation ancienne
  n’est rejouée automatiquement dans le nouveau contexte.
- Une mutation déjà transmise avant le changement peut finir au serveur ; le
  changement de sélection n’est pas un rollback. Son résultat n’alimente pas
  la nouvelle cuisine affichée.

La liste autorisée est chargée à la connexion. Une modification externe des
droits/activations reste contrôlée par le serveur ; aucune mise à jour temps
réel de cette liste n’est prétendue dans ce lot. L’administration des cuisines
inactives et leurs vues historiques reste à définir dans les lots réseau/finance.

## Livraison et compatibilité

Aucune migration de données, aucun enum ou événement modifié. Routes existantes
conservées ; le filtre dispatch est optionnel. Dely/Express ne sont pas modifiés.

Déployer l’API avant ou avec la nouvelle compilation Admin : la connexion réelle
exige désormais `/admin/kitchens`. Une ancienne API sans cette route produit
une erreur visible ; l’interface ne déduit pas silencieusement des droits à
partir d’un nom de ville ou d’un store démo.

Retour arrière : conserver les artefacts précédents ; revenir ensemble à l’API
et à l’Admin précédents si nécessaire. Aucune donnée n’a besoin d’être supprimée.
L’ajout des routes et du filtre étant compatible, un ancien Admin reste utilisable
avec la nouvelle API selon ses limites antérieures.

## Preuves et limites

Tests L02 : deux cuisines, sélection ADMIN/globale, STAFF affecté/non affecté,
pagination, propagation de douze lectures, réponses tardives succès/échec,
blocage de mutation obsolète, refresh de token, changement de formulaire et
sélecteur tablette. Tests backend : projection/pagination/activation des cuisines
et refus de filtre dispatch étranger.

Ces tests utilisent des doubles HTTP/Prisma. Aucun nouveau test PostgreSQL réel,
parcours navigateur avec compte réel ni déploiement n’est effectué dans ce lot.
