# Miadounou Admin — audit fonctionnel et rapport global

Date : 15 octobre 2026. Périmètre : application Admin existante, contrats NestJS associés et conséquences pour Express/Dely. Audit du code local et tests automatisés ; aucun changement du code applicatif, aucune opération sur des données réelles.

## Verdict

**Miadounou Admin est un prototype Flutter Web partiellement connecté au Core API. Il ne permet pas encore de piloter l’ensemble de l’exploitation réelle.**

Le socle connecté couvre dashboard, commandes, KDS, catalogue, stocks/recettes et finances en lecture. Le reste du menu utilise majoritairement un store local de démonstration, même après une connexion réelle. Le backend dispose déjà de nombreux contrats non consommés par l’interface : le principal travail est donc le raccordement et la fiabilisation, plutôt que la reconstruction.

La priorité est de préserver les informations de personnalisation dans le KDS, rendre fiable le périmètre cuisine, éviter les reprises financières ambiguës et distinguer partout démonstration et exploitation réelle. Aucun verdict « prêt pour la production » n’est justifié par les vérifications effectuées.

## Méthode et limites

- Lecture des deux fichiers applicatifs Admin, du README, des deux fichiers de tests, des contrôleurs/services/règles Admin et des contrats identité, livreurs, dispatch et support concernés.
- Exécution des tests Admin et des tests backend Admin ; analyse statique Flutter.
- Quatre sondes supplémentaires avec réponses HTTP simulées reproduisent des défauts précis. Elles décrivent le comportement constaté, et ne doivent pas devenir des tests exigeant de conserver les défauts.
- Pas de connexion à un compte administratif réel, de parcours navigateur avec serveur actif, de test PostgreSQL réel, de paiement/remboursement prestataire, de GPS ou de WebSocket réel dans cet audit.
- Aucun build Web/Next.js, audit de dépendances, test de charge, vérification de sauvegarde/restauration, ni audit de sécurité exhaustif effectué.
- Les 17 entrées de navigation constituent un inventaire d’écrans, pas 17 fonctionnalités de poids égal. Les 6 entrées marquées « API CORE » ne représentent donc pas un pourcentage de complétude du produit.

## Inventaire des fonctionnalités

« Connecté partiel » signifie que des appels HTTP et parcours existent dans le code ; cela ne certifie pas leur validation en exploitation.

| Module | État observé | Présent | Manques ou limites |
|---|---|---|---|
| Connexion / session | Connecté partiel | Email, mot de passe, TOTP ; profil, dashboard, bearer, renouvellement | Session en mémoire ; déconnexion incohérente sur erreur ; tests d’interface authentifiée manquants |
| Tableau de bord | Connecté partiel | Indicateurs et commandes récentes serveur | Libellés « du jour » sur période 30 jours ; snapshot chargé à la connexion ; alertes globales fictives |
| Commandes | Connecté partiel | Liste, détail, quatre statuts distincts dans le détail, annulation motivée, remboursement ADMIN | Première page seulement ; recherche/filtres locaux ; informations article résumées ; reprise financière à sécuriser |
| Poste cuisine / KDS | Connecté partiel | Tickets, démarrage préparation, marquage prêt ; contrôles serveur | Options/notes/allergènes perdus dans mapping ; actualisation manuelle ; pas de suivi détaillé par poste/élément |
| Catalogue / catégories | Connecté partiel | Consultation, création/édition simple, disponibilité, archivage ; CRUD catégories | Pas d’éditeur réel complet variantes/options/allergènes/images ; première page seulement |
| Food Builder administratif | Démonstration locale | Groupes, choix et prix manipulés dans AdminStore | Aucun raccordement de cet écran aux règles/prix/options du catalogue central |
| Stocks / recettes | Connecté partiel | Ingrédients, ajustements motivés, mouvements, CRUD recettes et lignes | Cuisine imposée par première cuisine ; pagination absente ; achats/fournisseurs hors écran |
| Cuisines / réseau | Démonstration locale | Présentation et actions du store | Aucun pilotage réel des cuisines/zones/capacités ; sélecteur global non raccordé |
| Dispatch | Démonstration locale | Affectation simulée de commandes et livreurs | Aucune offre/affectation/réaffectation réelle ; contrats backend déjà présents |
| Livreurs | Démonstration locale | Liste, disponibilité et validation documentaire simulées | Pas de contrôle documentaire réel, missions/incidents/géolocalisation dans Admin ; contrats backend présents |
| Finances | Connecté, lecture principalement | Synthèse encaissé/remboursé/net, paiements, remboursements, rapprochement ; périodes 7/30/90 jours | Période perdue à l’actualisation ; première page ; pas de règlements livreurs/export réel ; remboursements depuis détail commande |
| Clients / CRM | Démonstration locale | Fiches/listes et indicateurs du store | Pas de consultation CRM réelle malgré endpoint /admin/customers |
| Marketing | Démonstration locale | Campagnes et données de conversion simulées | Endpoints coupons/campagnes non consommés ; aucun envoi campagne réel prouvé |
| Personnel | Démonstration locale | Membres et rôles affichés localement | Pas de création/modification réelle depuis cet écran ; droits fins chef/stock/finance non implémentés comme tels |
| Rapports | Démonstration locale | Tableaux et indicateurs locaux | /admin/analytics non consommé ; exports non validés |
| Audit / sécurité | Démonstration locale | Journal et état d’accès du store | /admin/audit-logs non consommé ; sessions et permissions opérationnelles non pilotables ici |
| Assistant IA | Démonstration explicite | Réponses locales à partir de mots-clés | Aucun modèle ni analyse des données réelles ; priorité avancée |
| Paramètres | Démonstration locale | Bascules notifications/actualisation/animations, simulation réseau | Pas de persistance serveur ; actualisation automatique annoncée sans planificateur ; rôle affiché localement |
| Support / demandes du compte | Interface absente | Contrats support partagés et nouvelle demande de suppression côté backend | Aucun centre support dans le menu Admin ; consultation/réponse/traitement des demandes Express non raccordés |
| Fournisseurs / achats / réceptions | Interface dédiée absente | Contrats backend fournisseurs, bons d’achat et réception | Parcours opérateur absent de l’interface Admin |

## Constats prioritaires et preuves

P1 : à corriger avant un pilote d’exploitation réel. P2 : nécessaire pour fiabilité et complétude. P3 : amélioration ou phase avancée. Aucun P0 d’exploitation de sécurité n’a été démontré ; l’audit n’est pas un test d’intrusion.

### AUD-01 — P1 — Informations de préparation perdues dans le KDS réel

`AdminKdsTicket.fromJson` ne conserve que la chaîne produite par `_formatItems` et les instructions globales. `_formatItems` conserve nom et quantité, alors que les snapshots du backend comportent notamment `modifiers`, `note` et `allergens`.

Une commande « Bowl, sauce à part, sans oignon » devient « Bowl × 1 » si ces demandes sont portées par les champs article, et non répétées dans les instructions globales. Les cartes limitent en outre les textes à quelques lignes. L’information existe au serveur mais n’est pas exploitable depuis ce modèle KDS. Même réduction dans le modèle de liste/détail commande.

**Preuve : sonde AUD-01 réussie**, snapshot injecté avec option, note et allergène ; aucun de ces trois éléments ne subsiste dans les champs affichables du ticket. Le test ne démontre pas un incident réel de préparation.

Correction : modèle d’articles structuré issu du snapshot, options/exclusions/notes/allergènes accessibles intégralement, puis test widget de préparation personnalisée. Sources : `admin/lib/core/admin_api.dart:697`, `:1533` ; `admin/lib/main.dart:3340` ; `backend/src/modules/commerce/pricing.ts:132`.

### AUD-02 — P1 — Cuisine affichée différente du périmètre réellement utilisé

Le sélecteur affiche des villes codées dans l’interface et modifie seulement `selectedKitchen`. `_defaultKitchenId` prend toujours la première cuisine du dashboard. Catalogue, stocks et finances utilisent cet identifiant ; le dashboard et les listes commandes/KDS ne reçoivent pas le choix visible.

Risque : l’opérateur croit travailler sur une cuisine tandis que la requête ou la mutation vise une autre cuisine autorisée. Les contrôles backend empêchent le franchissement d’un périmètre interdit ; ils ne corrigent pas une sélection UI incohérente entre plusieurs cuisines autorisées.

Correction : sélecteur fondé sur les UUID autorisés, état partagé, filtre propagé et rechargement explicite de tous les modules concernés. Sources : `admin/lib/main.dart:1377`, `:1414`, `:1624`, `:1693`.

### AUD-03 — P1 — Dashboard « aujourd’hui » affichant 30 jours par défaut

Le client appelle `/admin/dashboard` sans `from/to`. Le service utilise `period(q)`, dont la période par défaut est 30 jours glissants. L’interface annonce pourtant « Commandes du jour », « Chiffre d’affaires du jour » et « aujourd’hui ». Le snapshot est chargé lors de la connexion et n’est pas renouvelé périodiquement.

Correction : période métier et fuseau configurables transmis au serveur, dates visibles et bouton d’actualisation. Distinguer également valeur brute des commandes, encaissé, remboursé et net ; `grossRevenue` n’est pas une marge. Sources : `admin/lib/core/admin_api.dart:802`, `admin/lib/main.dart:1920`, `:1938`, `:1999`, `backend/src/modules/admin/admin.service.ts:53`, `admin.rules.ts:17`.

### AUD-04 — P1 — Données incomplètes au-delà des 100 premiers résultats

Les méthodes listes fixent `page=1, limit=100`. Les contrôleurs et écrans n’offrent pas de page suivante. La recherche commandes et plusieurs filtres s’appliquent à la liste chargée localement. Un total global supérieur à la liste peut donc coexister avec des résultats introuvables.

Conséquences : commande/ticket/produit/ingrédient omis, rapprochement financier visuellement incomplet. Le backend expose pourtant pagination et filtres.

Correction : pagination réelle et recherches serveur, compteurs « affichés / total », filtres conservés. Sources : `admin/lib/core/admin_api.dart:811`, `:883`, `:893`, `:951`, `:1516`, `admin/lib/main.dart:2604`, `:2698`.

### AUD-05 — P1 — Reprises de mutations financières avec de nouvelles clés

`refundOrder`, `cancelOrder`, ajustements et transitions génèrent une nouvelle clé à chaque invocation. Le rejeu interne après refresh conserve la clé, mais une nouvelle tentative utilisateur après erreur réseau en reçoit une autre.

**Preuve : sonde AUD-05 réussie**, deux appels de remboursement identiques après réponse 503 émettent deux clés distinctes. Cela démontre une reprise non liée, pas un double remboursement réellement exécuté. Le backend conserve ses contrôles de solde et d’idempotence ; deux remboursements partiels distincts restent cependant un risque si la première réponse est perdue après commit.

Correction : clé stable par action/payload jusqu’à résultat confirmé, état en cours et reprise explicite, contrôle du résultat serveur avant une nouvelle intention. Source : `admin/lib/core/admin_api.dart:831` et appels `_idempotencyKey()`.

### AUD-06 — P1 — Période financière perdue à l’actualisation

Le choix 7/30/90 jours passe `from/to` une fois. « Actualiser » appelle `controller.load()` sans dates ; le contrôleur ne les conserve pas. Le serveur reprend donc ses 30 jours par défaut alors que le menu peut rester sur 7 ou 90 jours.

**Preuve : sonde AUD-06 réussie**, présence des dates au premier chargement puis absence sur les quatre requêtes de rafraîchissement. Correction : conserver un objet filtre utilisé par chargement, retry et navigation. Sources : `admin/lib/main.dart:5740`, `:5780`, `:5818`, `admin/lib/core/admin_api.dart:1221`.

### AUD-07 — P2 — Déconnexion incohérente en cas d’erreur serveur

`AdminApiClient.logout` efface ses tokens dans `finally`. `AdminSessionController.signOut` change l’état uniquement après succès de cet appel. Sur 503, les tokens sont effacés mais le shell reste déclaré authentifié.

**Preuve : sonde AUD-07 réussie.** Il ne s’agit pas d’un contournement de l’authentification backend : les requêtes suivantes échouent faute de token. Correction : nettoyage UI dans `finally`, erreur distante séparée, redirection sur expiration terminale. Sources : `admin/lib/core/admin_api.dart:1090`, `:1480`.

### AUD-08 — P1 — Exploitation et démonstration mêlées dans une session réelle

Le badge global identifie bien les modules locaux. Cependant la recherche de barre supérieure renvoie toujours la même commande et la même cuisine ; la cloche affiche un texte fixe d’alertes. Des actions de dispatch/personnel/finances locales modifient uniquement `AdminStore`. Le bouton du centre d’alertes du dashboard a un callback vide.

Correction : isoler les démonstrations du parcours opérateur, afficher leur caractère simulé au niveau des actions et remplacer les commandes indisponibles par des états explicites. Raccorder recherche et alertes. Sources : `admin/lib/main.dart:1651`, `:1693`, `:1742`, `:1748`, `:2103`.

### AUD-09 — P1 — KDS sans actualisation réelle automatique

Chargement initial, actualisation manuelle et rechargement après mutation sont présents. Aucun abonnement WebSocket, timer de polling ou rattrapage après reconnexion n’a été trouvé dans les deux fichiers applicatifs Admin. La bascule « toutes les 60 secondes » modifie uniquement un booléen local.

Conséquence : une nouvelle commande payée peut rester invisible jusqu’à action de l’opérateur. Correction : abonnement autorisé avec reprise, ou polling explicite transitoire ; état connexion/fraîcheur visible. Sources : `admin/lib/main.dart:3222`, `:1223`, `:6665` ; `admin/lib/core/admin_api.dart:1271`.

### AUD-10 — P2 — Support et traitement des demandes client absents de l’Admin

Les routes support autorisent ADMIN/STAFF avec règles de périmètre. La demande de suppression ajoutée dans Express produit un ticket global, mais aucune page Admin ne consomme ces contrats. Les demandes ne sont donc pas traitables depuis le back-office actuel.

Correction : file support réelle, détails/messages, affectation et statut ; vue demandes de suppression distinguant réception, traitement et clôture. Ne pas confondre demande et suppression réalisée. Sources : menu `admin/lib/main.dart:1379` ; `backend/src/modules/customers/customers.controller.ts:109` ; `docs/api/PRIVACY.md`.

### AUD-11 — P2 — Permissions métier fines non établies

Les rôles backend ADMIN/STAFF et le périmètre cuisine sont effectifs. Les rôles fonctionnels direction, chef, préparateur, stock, finance, marketing, support et auditeur ne constituent pas actuellement une matrice de permissions granulaire. Le menu n’est pas construit à partir de permissions reçues ; certains accès renvoient seulement le refus serveur. La page Paramètres utilise le rôle local « Administrateur ».

Correction : matrice permissions/actions backend, puis capacités UI cohérentes. Ne pas considérer les tests de permissions du store local comme une preuve IAM réelle. Sources : `backend/src/modules/identity/auth.guard.ts:31`, `backend/src/modules/admin/admin.controller.ts:7`, `admin/lib/main.dart:1061`, `:6693`.

### AUD-12 — P2 — Maintenance, architecture cible et qualité de validation

`main.dart` concentre environ 6 700 lignes de modèles locaux, navigation, état, widgets et dialogues ; `admin_api.dart` concentre plus de 1 500 lignes. Les tests widget couvrent la maquette plutôt que les RemotePages authentifiées. Le workflow découvert vérifie le backend, pas les changements Flutter Admin. L’analyse standard retourne code 1 pour quatre infos, dont deux usages de contexte après attente.

L’existant est explicitement un prototype Flutter Web autorisé. La cible officielle de production reste Next.js + TypeScript ; aucun projet Next.js n’a été identifié dans le dossier Admin inspecté. Prévoir une décision documentée avant industrialisation, sans réécrire le prototype dans ce lot.

Correction : découpage progressif, tests HTTP/écrans réels et CI Flutter ; traiter les contextes asynchrones. Sources : `admin/lib/main.dart`, `admin/lib/core/admin_api.dart`, `admin/test/widget_test.dart`, `.github/workflows/backend.yml`, `AGENTS.md`.

## Points solides à conserver

- Backend unique, endpoints versionnés, UI claire et séparation explicite du mode démo au démarrage.
- Connexion administrative mot de passe + TOTP, bearer et renouvellement ; credentials non placés dans le frontend.
- Quatre machines d’état distinguées dans le détail réel de commande.
- Motifs d’annulation/remboursement et contrôles backend ; accès remboursement ADMIN.
- KDS serveur : cohérence ticket/commande/paiement, réservation des stocks, consommation transactionnelle et création de livraison à READY testées.
- Contrôles de cuisine, refus des ressources non périmétrées STAFF, audit/outbox et protection du dernier administrateur dans les tests backend ciblés.
- Catalogue, ingrédients et recettes partagent les contrats centraux ; ne pas créer de modèles métier concurrents lors du raccordement des écrans locaux.

## Vérifications exécutées

| Vérification | Résultat réel | Portée |
|---|---|---|
| `flutter test --no-pub` dans admin | 17/17 réussis | 10 tests API mockée, 7 tests widget locaux/démo |
| `flutter analyze --no-pub` dans admin | Code 1, 4 infos, aucune erreur/avertissement | Contextes async : lignes 2723/2730 ; accolades : 3849/4903 |
| `node --test src/modules/admin/test/admin.test.cjs` | 19/19 réussis | Règles/services avec doubles de test ; pas une preuve concurrence PostgreSQL réelle |
| `flutter test --no-pub ../docs/testing/admin_audit_probes_test.dart` | 4/4 sondes réussies | Reproduction des défauts AUD-01, AUD-05, AUD-06, AUD-07 sans requête réelle |

Les tests verts confirment les comportements couverts, y compris les défauts explicitement reproduits par les sondes. Ils ne signifient pas que les modules démonstration sont opérationnels.

## Conséquences pour l’écosystème

- **Express :** personnalisation et notes risquent de ne pas être vues en cuisine ; demandes support/suppression sans interface Admin de traitement ; disponibilité catalogue réelle à préserver.
- **Dely :** dispatch et validation documentaire Admin encore locaux ; le parcours prêt → offre → retrait → remise n’est pas pilotable depuis ces écrans malgré des contrats serveur existants.
- **Finance :** données réelles consultables mais bornées à une page, dates incohérentes après refresh et reprise de remboursement à sécuriser. Aucun transfert de règlement livreur réel validé ici.
- **Exploitation :** nouvelles commandes sans rafraîchissement automatique, sélection cuisine trompeuse, indicateurs temporels incorrects. Ces points empêchent de considérer l’Admin comme poste de supervision fiable.

## Ordre de correction recommandé

1. **Cuisine et commande fiable :** articles KDS structurés, notes/options/allergènes, détails complets et tests ; sélection cuisine par UUID et pagination commandes/KDS.
2. **Supervision et finances fiables :** dates dashboard, période financière conservée, clés de reprise stables, déconnexion robuste, actualisation avec état de fraîcheur.
3. **Exécution réelle :** raccordement dispatch et livreurs, puis E2E Express → paiement → Admin/KDS → Dely → remise et écritures.
4. **Service client :** support réel et demandes compte ; CRM et audit serveur ; définir traitement suppression/conservation avant automatisation.
5. **Approvisionnement et catalogue avancé :** fournisseurs/achats/réceptions, éditeur Food Builder réel, allergènes/variantes/options, multi-cuisine.
6. **Pilotage et industrialisation :** droits granulaires, personnel, marketing/rapports, CI et décision Next.js ; IA en dernier.

Chaque lot doit être vérifié indépendamment avec erreurs, refus de permission, réseau lent et rejouage, puis consigné dans PROJECT_STATE.md. Ne pas reconstruire trois plateformes séparées ni remplacer silencieusement les contrats existants.

## Critères pour requalifier l’Admin comme exploitable en pilote

- Aucun faux résultat ou succès de mutation dans un parcours réel.
- Commandes personnalisées intégralement lisibles ; informations cuisine et états cohérents.
- Toutes les pages utiles atteignables ; recherche complète ; périmètre cuisine réellement appliqué.
- Actualisation et reconnexion testées, avec date de dernière synchronisation.
- Reprises de mutations sans effets dupliqués, et finances sur période visible correcte.
- Dispatch/livreur/support réels au minimum pour le périmètre du pilote.
- Tests d’intégration avec PostgreSQL et E2E sur un environnement dédié, prestataires configurés et traces de vérification.

**État final de cet audit : rapport et preuves établis ; corrections applicatives non effectuées.**

### Suivi après audit — lot L01

Le défaut AUD-01 a été corrigé dans le code Admin après cet audit : modèles
structurés immuables, détail/KDS complet, notes et allergènes conservés, anciens
snapshots traités explicitement. Une confirmation opérateur précède désormais
« prête » ; elle ne constitue pas une validation serveur détaillée par article.
La sonde AUD-01 attend maintenant la conservation du snapshot ; cinq nouveaux
tests vérifient mapping, compatibilité historique et écrans RemoteKitchen/
RemoteOrders sur données HTTP simulées. Suite Admin : 22/22 réussis.
Le rapport ci-dessus reste la photographie avant correction. Les autres constats
restent ouverts ; compilation, analyse et limites finales sont consignées dans
PROJECT_STATE.md.

### Suivi après audit — lot L02

AUD-02 corrigé dans le code : choix des cuisines actives autorisées par UUID,
périmètre partagé des modules connectés, vue globale ADMIN en consultation,
restriction STAFF, rejet des réponses tardives et fermeture des dialogues
obsolètes. L’écran dispatch reste démo ; le contrat serveur jobs accepte
désormais le filtre cuisine optionnel pour son futur raccordement.
Les comptes rendus de validation et limites de déploiement figurent dans
PROJECT_STATE.md et docs/api/ADMIN_KITCHEN_SCOPE.md.


### Suivi après audit — lot L03

AUD-04 corrigé dans les neuf listes opérationnelles : pages bornées de 25 lignes,
navigation visible, recherche/filtres serveur, réponses obsolètes ignorées et
filtres conservés lors des refresh/mutations. Suppression des troncatures locales
à dix mouvements/paiements/remboursements. Réconciliation et compteurs par page
explicitement identifiés ; choix exhaustifs des recettes chargés à la demande.
49 tests Admin réussis, compilation Web réussie et qualification backend
consignées dans PROJECT_STATE.md. Recette PostgreSQL/navigateur réel et charge
restent à effectuer ; voir docs/api/ADMIN_PAGINATION_SEARCH.md.


### Suivi après audit — lot L04 — 2026-10-16

AUD-03/AUD-06 corrigés dans le périmètre dates et indicateurs : jour métier
configurable, bornes et fuseau fournis par le serveur, périodes finance
conservées au refresh/retry/retour navigation, panier moyen entier sur la même
cohorte, valeur des commandes distincte des encaissements, flux confirmés datés
au registre et net pouvant être négatif. Dashboard actualisable avec snapshot
vérifié et date de calcul conservés lors d'une erreur. Courbe fictive absente
du parcours réel sans API. Stock faible fondé sur stock moins réservé.
58 tests Admin réussis ; suite backend et limites dans PROJECT_STATE.md.
Les définitions financières changent la date de référence : lire
ADMIN_REPORTING_METRICS.md avant comparaison d'exports ou déploiement.
Configuration réelle du fuseau, recette PostgreSQL/terrain et déploiement
restent à réaliser. Le rapport initial reste une photographie avant corrections.
