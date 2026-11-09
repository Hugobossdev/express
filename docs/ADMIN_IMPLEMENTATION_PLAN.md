> Décision du propriétaire du 17 octobre 2026 : Flutter Web dans admin/ est la cible officielle ; Next.js/BFF et admin-web/ sont retirés. Les lots de portage Next.js ci-dessous deviennent historiques. Réutiliser les contrats et scénarios métier avec Flutter, sans relancer la construction Next.js. Voir [ADR 0002](decisions/0002-admin-flutter-web.md) et [Admin Flutter](../admin/README.md).

# Miadounou Admin — plan complet de correction et d’implémentation

Date : 15 octobre 2026. Version : 1.0. Statut : exécution commencée ; suivi des lots ci-dessous.

Référence : [audit du 15 octobre](testing/ADMIN_AUDIT_2026-10-15.md). Périmètre principal ADMIN, avec travaux BACKEND/INFRA et vérification des impacts sur Express et Dely. Ce document ne remplace pas AGENTS.md ni les contrats adoptés.

## 1. Objectif et résultat attendu

Obtenir un Admin capable de gérer une commande réelle depuis sa confirmation jusqu’à la remise, puis de piloter catalogue, stock, approvisionnement, dispatch, livreurs, support, clients, finance, personnel, campagnes et audit avec des données cohérentes.

Le résultat doit conserver un Core API unique, les quatre machines à états existantes, les snapshots commandés, les montants XOF entiers, les autorisations serveur et les écritures financières traçables. Une maquette, un appel mocké ou une réponse prestataire acceptée ne suffisent pas à déclarer une fonctionnalité opérationnelle.

Deux jalons distincts :

- **Pilote opérationnel contrôlé** : commande personnalisée intégralement visible, préparation et livraison pilotables, support accessible, périmètre cuisine fiable et finances sans reprises ambiguës.
- **Admin de production complet** : périmètre métier déployé sur la cible officielle Next.js + TypeScript, permissions fines, exploitation supervisée et parcours transverses vérifiés.

## 2. Stratégie d’architecture et de livraison

### Conserver l’existant et respecter la cible

Le dossier `admin/` reste le prototype Flutter Web. Les corrections des défauts actuels y sont effectuées par petites tranches. La cible de production reste **Next.js + TypeScript** conformément à AGENTS.md.

Le lot L00 consigne l’architecture et le calendrier de transition. Proposition de référence : corriger les défauts critiques du Flutter, conserver ses tests et son rôle de prototype, puis implémenter les nouveaux modules de production dans un projet Next.js dédié consommant les mêmes contrats. Le chemin de ce projet sera fixé après inspection du dépôt, sans déplacer ni écraser `admin/`.

Une poursuite intégrale en Flutter pour la production serait une nouvelle décision explicite du propriétaire ; elle n’est pas présumée ici. À l’inverse, le plan n’impose pas de refaire les trois applications ou le backend.

**Règle anti-duplication :** pour chaque nouvelle fonction, choisir son interface de livraison au démarrage du lot. Éviter une implémentation exhaustive simultanée Flutter/Next.js. Les scénarios, données de test et contrats sont réutilisés ; les règles métier restent au serveur.

### Méthode par lot

1. Vérifier code, contrats, migrations et état du déploiement.
2. Définir parcours, permissions, cas d’erreur et critère d’acceptation.
3. Implémenter une tranche interface → API → règle métier → audit/outbox si nécessaire.
4. Exécuter les tests adaptés et une vérification visuelle du parcours réel.
5. Documenter les effets Express/Dely, le retour arrière et les limites.
6. Actualiser PROJECT_STATE.md avec preuves ; passer au lot suivant seulement après clôture des dépendances.

## 3. Feuille de route et dépendances

Les tailles sont relatives : S = correction ciblée ; M = plusieurs écrans/contrats ; L = tranche transverse. Elles ne constituent pas des délais ni un budget. Une estimation en jours nécessite capacité de l’équipe, disponibilité des environnements et décisions du lot L00.

| Lot | Priorité | Livrable | Dépendances obligatoires | Taille |
|---|---|---|---|---|
| L00 | Fondation | Référence architecture, contrats et recette | Aucune | M |
| L01 | Urgent | Données KDS/commande complètes | L00 inventaire snapshots | M |
| L02 | Urgent | Cuisine, périmètres et filtres partagés | L00 | M |
| L03 | Urgent | Pagination/recherche complètes | L02 | M |
| L04 | Urgent | Dates et indicateurs exacts | L02 | S–M |
| L05 | Urgent | Mutations rejouables et sessions robustes | L00 | M |
| L06 | Urgent | Données réelles, alertes et actualisation | L01–L05 pour clôture | M |
| L07 | Fondation production | IAM, shell Next.js, CI et contrats typés | L00 ; L05 pour session | L |
| L08 | Exécution | Dispatch, livreurs et suivi réels | L02, L03, L05–L07 | L |
| L09 | Exécution/service | Support et demandes du compte | L03, L05, L07 | M–L |
| L10 | Commerce/production | Catalogue et Food Builder administrables | L01–L03, L05, L07 | L |
| L11 | Approvisionnement | Stocks avancés, fournisseurs, achats | L02, L03, L05, L07, L10 contrats recettes | L |
| L12 | Pilotage | Finance complète et règlements | L03–L05, L07, L08 | L |
| L13 | Pilotage | CRM, fidélité, promotions et campagnes | L03, L05, L07, L09, L12 définitions financières | L |
| L14 | Gouvernance | Personnel, audit, rapports, paramètres | L07 ; L08–L13 selon rapport | M–L |
| L15 | Livraison | Parité production, qualification E2E et exploitation | Lots du périmètre livré ; aucun urgent ouvert | L |
| L16 | Avancé | Cake Builder avancé et assistant IA | L10, L14, L15 périmètre stable | L |

Ordre de démarrage recommandé : **L00 → L01 → L02 → L03 → L04 → L05 → L06 → L07**, puis modules dans l’ordre du tableau. Un travail indépendant peut être préparé plus tôt, mais ne contourne pas sa validation de dépendances. Ce plan n’autorise pas à déployer plusieurs lots non testés ensemble.

## 4. Lots détaillés

### L00 — Référence de travail et décisions d’architecture

Actions :

- [ ] Inventorier les fonctionnalités et changements locaux avant toute modification.
- [ ] Relever schémas des snapshots, DTO, routes REST, événements WebSocket et règles de cuisine réellement disponibles.
- [ ] Consigner dans un ADR la place de Flutter, la cible Next.js et les conditions de bascule ; fixer le dossier du futur projet sans migration arbitraire.
- [ ] Préparer un environnement de recette séparé, avec comptes dédiés ADMIN/STAFF et clients/livreurs de test, deux cuisines et jeux de données sans données personnelles réelles.
- [ ] Définir scénarios de recette et registre de décisions : fuseau métier, droits, suppression/conservation, règlements, campagnes et critères de performance.
- [ ] Reprendre la base de validation : 17 tests Admin, 19 tests backend Admin, analyse avec quatre infos. Transformer progressivement les sondes d’audit en vrais tests de non-régression après correction.

Fichiers : audit, `docs/PROJECT_STATE.md`, nouveau ADR dans `docs/decisions/`, `docs/API.md`, documentation recette. Aucun nouveau contrat annoncé comme adopté avant implémentation.

Acceptation : chaque fonction du menu a un état, une interface cible, un contrat existant ou un manque identifié ; aucune ambiguïté Flutter/Next.js ; jeux de recette définis. L’absence d’identifiants prestataires n’empêche pas les corrections locales mais empêche de certifier leurs parcours réels.

### L01 — Snapshot complet dans les commandes et le KDS

Corrige AUD-01.

- [ ] Ajouter des modèles typés d’articles, variantes, options, exclusions, quantités, notes et allergènes à partir du snapshot adopté.
- [ ] Conserver les identifiants et libellés commandés ; ne pas relire le catalogue actuel pour reconstruire une commande passée.
- [ ] Afficher les informations complètes dans détail commande et KDS ; résumé compact autorisé si un détail intégral est accessible.
- [ ] Séparer clairement instructions générales et notes par article ; traiter champs anciens absents sans les inventer.
- [ ] Préparer les critères de contrôle cuisine avant « prête ». La gestion détaillée par poste/élément, si absente du backend, fait l’objet d’un contrat et d’une migration séparés avant son activation.

Fichiers initiaux : `admin/lib/core/admin_api.dart`, widgets RemoteOrders/RemoteKitchen dans `admin/lib/main.dart`, tests Admin. Backend : seulement si le snapshot exposé ne contient pas les données nécessaires ; préserver `commerce/pricing.ts` comme source métier.

Acceptation : commande contenant deux articles différents, plusieurs options, exclusion, note longue et allergènes correctement lisible ; modification ultérieure du catalogue sans effet sur l’historique ; aucun débordement sur tablette ; aucune promesse d’absence de contamination croisée.

### L02 — Cuisine et périmètre partagés

Corrige AUD-02 et prépare les autorisations.

- [ ] Remplacer villes codées en dur par cuisines autorisées identifiées par UUID.
- [ ] Créer un état unique de sélection : cuisine précise, ou vue globale uniquement lorsqu’autorisée.
- [ ] Propager le périmètre à dashboard, commandes, KDS, catalogue, stock, recettes, dispatch et finance.
- [ ] Vider/recharger les données lors d’un changement ; ignorer toute réponse tardive correspondant à l’ancienne cuisine.
- [ ] Empêcher une mutation si le contexte affiché a changé pendant un dialogue.
- [ ] Conserver tous les contrôles serveur STAFF ; le client ne fournit jamais une autorisation.

Fichiers : shell/contrôleurs Admin, méthodes API et tests ; `backend/src/modules/admin/admin.rules.ts`, DTO/service si un filtre manque. Un endpoint de lecture de cuisines autorisées, si nécessaire, doit être spécifié plutôt que simulé.

Acceptation : deux cuisines aux données distinctes ; changement visible dans requêtes et résultats ; STAFF ne consulte/modifie jamais l’autre cuisine ; absence de cuisine donne un état explicite ; aucun enregistrement dans une cuisine autre que celle confirmée.

### L03 — Pagination, recherche et filtres serveur

Corrige AUD-04.

- [x] Généraliser page, limite, total et continuation selon chaque contrat existant ; ne pas confondre pagination page et curseur.
- [x] Ajouter navigation pages ou chargement progressif ; conserver filtres, cuisine et période.
- [x] Envoyer recherche et statuts au serveur ; vérifier précisément les champs recherchables. Étendre les DTO/requêtes si la recherche par référence/client n’est pas encore prise en charge.
- [x] Débouncer les recherches, ignorer réponses obsolètes, afficher « affichés / total » et distinguer liste vide de filtre sans résultat.
- [x] Couvrir commandes, KDS, catalogue, ingrédients, mouvements, recettes, paiements, remboursements et rapprochement ; abstraction disponible pour les nouveaux modules.

Fichiers : méthodes `fetch*`, contrôleurs Admin, composants listes ; DTO/service et index backend seulement si justifiés par les requêtes.

Acceptation : jeux de plus de 250 lignes et résultat recherché au-delà de la première page ; navigation sans doublon/omission sur jeu stable ; filtres maintenus après modification/actualisation ; pas de faux rapprochement complet sur données partielles.

### L04 — Dates, dashboard et finance cohérents

Corrige AUD-03 et AUD-06.

- [x] Définir jour métier selon fuseau configuré ; transmettre des bornes précises au backend et afficher la période.
- [x] Conserver les filtres de dates dans le contrôleur ; utiliser le même objet pour chargement, actualisation, retry et retour navigation.
- [x] Définir chaque indicateur : commandes créées, valeur brute, encaissé, remboursé, net, panier moyen ; n’afficher marge qu’avec coûts effectivement disponibles.
- [x] Choisir explicitement date de commande ou date d’écriture/paiement pour chaque métrique ; documenter les changements contractuels nécessaires.
- [x] Actualiser dashboard et date de dernière synchronisation ; supprimer toute évolution statistique fictive dans le parcours réel.

Fichiers : dashboard/finance Admin, contrôleurs et `_periodQuery`, `admin.rules.ts`, `admin.service.ts`, documentation indicateurs.

Acceptation : bornes testées autour de minuit/fuseau, période 7/90 jours conservée au refresh/retry, cas annulation/remboursement partiel cohérents, totaux identiques aux données serveur pour la même définition.

### L05 — Reprises, erreurs réseau et sessions

Corrige AUD-05 et AUD-07.

- [x] Modéliser une intention de mutation avec clé UUID stable, payload immuable et état inconnu/en cours/confirmé/échoué.
- [x] Réutiliser la clé lors d’une reprise de la même intention ; ne créer une nouvelle clé qu’après nouvelle intention explicite.
- [x] Couvrir remboursements, annulations, ajustements, réception achats, KDS et dispatch ; garder contrôles de solde/état serveur.
- [x] Après réponse perdue, relire le résultat avant d’inviter à une nouvelle opération. Prévoir reprise après fermeture/rechargement sans stocker de secret dans un stockage navigateur non sécurisé.
- [x] Ajouter délais réseau bornés, messages utilisables, verrou des actions concurrentes et traitement des 401/403/409/429/503.
- [x] Déconnecter localement dans `finally`, même si logout distant échoue ; retour connexion après refresh terminalement refusé.
- [x] Définir la stratégie session Next.js et protections adaptées aux mutations ; ne pas persister les tokens dans localStorage par défaut.

Fichiers : client API, contrôleurs/dialogues Admin, tests ; identité/idempotence backend uniquement si une lacune est démontrée. Aucun assouplissement de validation pour faire passer un parcours.

Acceptation : premier appel committé avec réponse perdue puis retry = une seule écriture ; doublé clic = une intention ; payload changé avec même clé refusé ; refund partiel non dupliqué ; logout hors ligne quitte le shell ; refresh concurrent maîtrisé.

### L06 — Démonstrations isolées, actualisation et alertes réelles

Corrige AUD-08 et AUD-09.

- [x] Retirer des parcours réels les résultats de recherche et alertes fixes ; préserver un mode démo explicite séparé.
- [x] Afficher « non raccordé » avec action désactivée lorsqu’un module manque ; aucune fausse confirmation d’affectation/envoi/validation.
- [x] Raccorder les notifications disponibles, lecture/non-lu et navigation ; distinguer boîte de notifications et incidents opérationnels.
- [x] Inventorier les événements et droits WebSocket existants ; repli REST retenu faute de room de collection cuisine.
- [ ] Implémenter ultérieurement abonnement Socket.IO de collection authentifié, reconnexion, reprise d’état et déduplication après adoption du contrat.
- [x] Si le temps réel n’est pas prêt, utiliser temporairement un polling borné annoncé, suspendu en arrière-plan et nettoyé au logout ; prévoir backoff et état « données anciennes ».
- [x] Relier réellement la préférence d’actualisation ; indicateur connexion fondé sur les requêtes et non sur un booléen de maquette.
- [x] Recherche globale : utiliser des recherches métier autorisées ; un agrégateur backend manquant sera proposé et testé séparément.

Contrats existants à réutiliser : notifications, compte non-lu, marquage lu ; identité pour auth. Événements/incidents/recherche globale : couverture à confirmer, aucun nom nouveau n’est considéré comme adopté ici.

Acceptation : commande payée apparaît sans clic manuel dans le délai de recette convenu ; reconnexion récupère les changements ; aucune room d’une autre cuisine ; aucun abonnement actif après logout ; aucune alerte fictive en session réelle.

Implémentation L06 : voir `docs/api/ADMIN_LIVE_SYNC.md`. Validation et limites dans `docs/PROJECT_STATE.md`.

### L07 — Socle production Next.js, IAM et CI

Traite AUD-11 et AUD-12, avant ouverture des nouveaux modules aux rôles métier.

- [x] Mettre en place le projet Next.js dédié selon ADR, shell responsive clair, navigation et composants communs ; préserver le prototype Flutter.
- [x] Centraliser couleurs, formats XOF et états UI ; partager contrats/types via la source OpenAPI adoptée, pas des interfaces divergentes.
- [x] Étendre l’IAM existant par permissions et périmètres sans supprimer ADMIN/STAFF ou inventer des enums concurrents.
- [x] Définir accès direction, chef, préparateur, stock, achats, dispatch, finance, marketing, support, auditeur ; exposer les capacités nécessaires au frontend.
- [x] Tester les autorisations côté backend pour chaque action et ressource ; masquer/désactiver côté UI uniquement en complément.
- [x] Ajouter CI frontend : analyse/typecheck, tests de parcours réels et build ; maintenir CI backend et migrations.
- [x] Préserver le prototype Flutter et organiser le nouveau socle par contrôleur, vues, BFF et contrats ; découpage Flutter à poursuivre lors des futurs portages L15, sans refactoring arbitraire dans ce lot.

Fichiers : nouveau projet production à emplacement fixé en L00 ; packages contrats/tokens si utiles ; modules identity/iam existants, Prisma et migrations uniquement après conception ; `.github/workflows/` et documentation.

Acceptation : shell Next authentifié, mêmes contrats backend, thème clair et navigation tablette ; matrice permissions testée ; privilèges retirés révoquent l’accès ; dernier administrateur protégé ; CI échoue sur une erreur réelle et passe sur le lot livré.

Réalisé les 16–17 octobre 2026 : `admin-web/`, ADR 0001, profils IAM, sessions BFF et CI. Voir `docs/api/ADMIN_IAM.md` et les preuves dans `docs/PROJECT_STATE.md`. Il s’agit du socle ; parité complète des modules et recette de vrais comptes restent L15/pilote.

### L08 — Dispatch, livreurs et géolocalisation autorisée

- [x] Liste missions serveur, offres, attribution, réattribution motivée et expiration ; distinguer mission proposée et attribuée.
- [x] Vue coursiers : contrôle documentaire, statut approuvé/refusé, disponibilité et historique autorisé.
- [x] Exposer incidents opérationnels, retrait sécurisé et remise confirmée ; afficher l’état réel sans forcer un statut depuis Admin.
- [x] Instantané Mapbox côté serveur, consentement, périmètre, mission active et fraîcheur ; position ancienne/refusée sans point fictif.
- [x] Ne pas exposer de preuves/documents personnels via URL publique ; utiliser stockage temporairement autorisé existant.

Contrats conservés : `/admin/dispatch/jobs`, offres/assign/reassign/expire-offers, code retrait ; `/admin/drivers` et approve/reject. Lectures détail/incidents/GPS/carte, dossier/historique et documents privés ajoutées dans Core ; types OpenAPI générés. Voir `docs/api/ADMIN_DISPATCH.md`. Les mutations de dispatch réutilisent les intentions persistées L05.

Acceptation : concurrence PostgreSQL sur dernière mission = un seul livreur actif ; transfert audité ; coursier inéligible refusé ; position inaccessible hors périmètre/activité ; E2E retrait/remise et échec de preuve via Dely.

Implémentation L08 du 17 octobre 2026 : tranche Next/Core raccordée. Concurrence et preuves vérifiées sur PostgreSQL isolé ; recette terrain Dely, Mapbox et stockage réels à effectuer en staging. Les tests navigateur utilisent un Core HTTP explicitement synthétique.

### L09 — Support et demandes du compte

Traite AUD-10.

- [x] File tickets réelle, recherche/pagination, messages, statuts, navigation commande et projection client autorisée. Aucun module CRM complet annoncé.
- [x] Vue demandes de suppression séparant réception, vérification, traitement et confirmation indisponible ; ticket résolu distinct d’une suppression effective.
- [x] Affectation interne/priorité évaluées : hors tranche, champs et autorisations non adoptés ; aucun contrôle factice ajouté.
- [ ] Définir avec le propriétaire la politique de conservation et le traitement des commandes, remboursements ou contentieux ouverts ; consigner sans inventer de durée légale.
- [ ] Suppression/anonymisation effective : inventaire technique réalisé dans ADMIN_SUPPORT.md ; procédure, reprises, révocation et obligations à définir après adoption de la politique. Aucun effacement effectif implémenté.
- [x] Tickets globaux de compte réservés aux ADMIN autorisés ; périmètre STAFF conservé.

Contrats existants : support/tickets, messages/statuts ; demande compte décrite dans `docs/api/PRIVACY.md`. La suppression effective n’existe pas et nécessite une spécification dédiée, pas un bouton DELETE improvisé.

Acceptation : ticket créé par Express apparaît dans Admin, réponse visible au client, accès inter-client refusé ; demande compte suivie ; traitement effectif testé sur comptes fictifs et toutes les données de la procédure vérifiées.

Tranche L09 du 17 octobre 2026 : support/revue implémentés et vérification locale en cours. Le propriétaire indique ne pas encore avoir prévu de politique de conservation : suppression effective et son critère d’acceptation restent reportés, sans durée inventée. Contrat et inventaire : [ADMIN_SUPPORT.md](api/ADMIN_SUPPORT.md).

### L10 — Catalogue avancé, Food Builder et recettes de production

- [x] Première tranche : consultation Next du catalogue central, recherche par nom, pagination, détail, variantes/allergènes/stocks et lecture des groupes Food Builder ; contrats OpenAPI de lecture générés. Édition et validation serveur de composition restent les étapes suivantes.
- [x] Deuxième tranche : édition ciblée nom/prix/disponibilité/délai/allergènes et groupes/options Food Builder, version attendue obligatoire, motif/audit et reprise idempotente ; PostgreSQL isolé pour concurrence et snapshots. Création, variantes/catégories/images et prévisualisation restent à raccorder.
- [ ] Raccorder l’éditeur Food Builder aux produits/groupes/choix centraux : min/max, suppléments, dépendances, incompatibilités, indisponibilité et prix entiers.
- [ ] Administrer variantes, catégories, allergènes vérifiés, images, délais et disponibilité selon cuisine.
- [ ] Ajouter édition/validation de recettes, unités et besoins de stock sans modifier les snapshots historiques.
- [ ] Prévisualiser une composition via la validation serveur existante, sans duplicata de moteur de prix dans Admin.
- [ ] Prévoir conflits d’édition/version, désactivation contrôlée et audit prix ; distinguer archivage et suppression destructive.
- [ ] Images : réutiliser stockage existant, droits et formats ; ne pas ajouter de fournisseur sans nécessité.

Contrats existants : catalogue/categories/produits, ingrédients/recettes et customizations/validate. Vérifier leurs DTO et les extensions nécessaires pour chaque champ de l’éditeur.

Acceptation : produit créé dans Admin apparaît dans Express ; composition autorisée acceptée et incompatible refusée côté serveur ; allergènes/stock/prix cohérents ; commande antérieure inchangée après édition.

### L11 — Stocks, fournisseurs et achats

- [ ] Liste fournisseurs, création/édition autorisées, achats et réception ; parcours paginé et filtré par cuisine.
- [ ] Afficher physique, réservé, disponible, seuil et coût selon les modèles existants.
- [ ] Réception idempotente avec quantités/coûts snapshotés ; ajustements motivés et distinction pertes/annulations.
- [ ] Définir réception partielle, écarts, retours fournisseur et unités/conversions avant activation si non gérés actuellement.
- [ ] Alertes réapprovisionnement basées sur données réelles ; liens depuis ingrédients vers mouvements et recettes impactées.

Contrats existants : suppliers, purchase-orders, receive, ingredients/adjustments, stock-movements. Aucun calcul frontend ne remplace la transaction stock du backend.

Acceptation : reprise réception sans double entrée ; stock réservé jamais consommé par ajustement ; achat hors cuisine refusé ; coût/mouvements traçables ; perte et annulation produisent leurs effets distincts.

### L12 — Finance et règlements livreurs

- [ ] Finaliser lecture paiements/remboursements/écritures et rapprochement avec pagination, période, cuisine et définitions L04.
- [ ] Piloter remboursements partiels, suivi prestataire et échecs/reprises sans considérer « demandé » comme « reçu ».
- [ ] Ajouter gains livreurs, estimations/dus/payés distincts et rapprochement mission → écriture → règlement.
- [ ] Inventorier les contrats de demandes de paiement existants ; définir validation et adaptateur de transfert réel manquants avant d’activer « régler ».
- [ ] Exports de finance autorisés, totaux sur tout le périmètre, limitation des données personnelles et audit des opérations sensibles.
- [ ] Marge/coûts seulement après définition des coûts réels et périmètre comptable ; aucune assimilation automatique au net encaissé.

Contrats existants : finance/payments/refunds/reconciliation et refunds sur commande ; fonctionnalités livreurs à vérifier avant adoption d’extensions.

Acceptation : registres et synthèses rapprochés sur jeu complet ; prestataire confirmé et webhook authentifié/idempotent ; aucun dépassement remboursable ; mission non clôturée non payable ; un règlement réel ne passe payé qu’avec preuve définie.

### L13 — CRM, fidélité et marketing

- [ ] CRM réel limité aux droits : recherche client, commandes, support et fidélité sans profils globaux accessibles à STAFF par défaut.
- [ ] Récompenses/points liés aux écritures existantes, corrections sensibles motivées et auditées.
- [ ] Coupons/campagnes raccordés : validité, quota, cuisine/segment si contrat adopté et prix serveur.
- [ ] Distinguer brouillon/programmé/envoyé/livré/conversion ; contrat d’envoi réel à définir si absent.
- [ ] Respecter préférences et canaux opérationnels ; OTP e-mail/SMS n’est pas une infrastructure d’envoi campagne.
- [ ] Parrainage : spécifier règle d’éligibilité, récompense, anti-abus et registre avant implémentation ; aucune prime fictive.

Contrats existants : /admin/customers, coupons, campaigns ; fidélité/préférences déjà utilisées par Express. Exécution campagne/segments/parrainage : à vérifier ou spécifier.

Acceptation : coupon Admin recalculé par Express/Core API ; campagne sans canal configuré reste explicitement non envoyée ; désinscription respectée ; fidélité non débitée deux fois ; données clients protégées.

### L14 — Personnel, audit, rapports et paramètres

- [ ] Personnel réel via contrats staff, affectation cuisine, activation/désactivation et permissions L07.
- [ ] Journal audit serveur avec filtres acteur/ressource/période, accès auditeur et liens vers opérations ; journal local de maquette séparé.
- [ ] Rapports via analytics et sources financières validées ; exports complets, période visible, définitions et fraîcheur affichées.
- [ ] Paramètres réellement persistés selon leur portée : appareil, utilisateur, cuisine ou organisation ; retirer les préférences sans effet.
- [ ] Sessions utilisateur consultables/révocables selon autorisations ; TOTP/enrôlement/récupération à spécifier si aucune interface existante.
- [ ] Réseau cuisines/zones/capacités : inventaire des contrats disponibles ; implémenter administration réelle avec validations géographiques et capacité serveur si contrats manquants.

Acceptation : changement de droits appliqué aux sessions ; audit sensible non modifiable depuis l’UI ; exports testés au-delà de 100 lignes ; préférence survive reconnexion selon portée annoncée ; cuisine/zone modifiée répercutée dans la faisabilité Express.

### L15 — Qualification, bascule production et exploitation

- [ ] Porter sur Next.js les modules du prototype nécessaires à la production, sans changement de règle métier ni perte de parcours ; parité vérifiée par scénarios et contrats.
- [ ] E2E transverse : création catalogue → personnalisation Express → devis/commande → paiement → KDS → dispatch → retrait Dely → remise → états et finance concordants.
- [ ] E2E négatifs : paiement tardif/échoué, rupture, annulation, remboursement partiel, livreur en concurrence, refus GPS, incident et réseau interrompu.
- [ ] Tester postes/tablettes et responsive, clavier/contraste, textes longs, données vides, faible réseau et permissions.
- [ ] PostgreSQL réel : migrations, concurrence, réservations, idempotence et rollback/outbox ; Redis indisponible sans état métier fantôme.
- [ ] Configurer staging/production séparés, secrets, accès stockage, CORS/session, logs sans secrets, monitoring, alertes et sauvegardes avec restauration vérifiée.
- [ ] Fixer cibles de latence/charge avec l’équipe, mesurer et documenter résultats ; ne pas inventer un SLA tenu.
- [ ] Préparer build, migrations compatibles, procédure de déploiement et rollback, reprise worker/outbox et recette opérateur.
- [ ] Basculer progressivement ; garder le prototype identifié et non accessible comme faux poste de production.

Acceptation : aucun défaut urgent ouvert sur périmètre livré ; preuves de tests réels et recette opérateur ; pas de perte de données ou transitions fantômes ; rollback et restauration vérifiés. La décision de mise en production intervient sur ces résultats concrets.

### L16 — Fonctionnalités avancées

- [ ] Cake Builder : reprendre les capacités déjà présentes dans commerce/pricing/catalogue ; compléter taille/forme/parfum/décoration/message/image/date/capacité/devis après inventaire, sans créer un second moteur de prix.
- [ ] Raccorder les écrans Admin nécessaires aux demandes de devis et validations de production de gâteaux.
- [ ] Assistant IA en lecture limitée aux permissions, réponses sourcées dans les données réelles, journalisation sans données sensibles inutiles et aucune mutation financière autonome.
- [ ] Prévisions/multi-cuisine avancées uniquement après mesures de qualité des données.

Acceptation : demande gâteau faisable validée côté serveur et délai/capacité contrôlés ; IA indisponible clairement signalée, aucune réponse locale présentée comme analyse réelle ; autorisations identiques aux autres parcours.

## 5. Traçabilité audit → correction

| Constat | Lots | Preuve de clôture exigée |
|---|---|---|
| AUD-01 données KDS | L01, L10 | Test snapshot complet + widget réel + recette cuisine |
| AUD-02 cuisine | L02 | Deux cuisines, réponses tardives, mutation et refus STAFF |
| AUD-03 dashboard | L04 | Bornes de jour/fuseau et période affichée = requête |
| AUD-04 pagination | L03 | Plus de 250 lignes, recherche au-delà de la première page |
| AUD-05 idempotence | L05, L12 | Commit/réponse perdue/retry sans second effet |
| AUD-06 période finance | L04 | Choix 7/90 jours conservé au refresh/retry |
| AUD-07 logout | L05 | Erreur serveur laisse client réellement déconnecté |
| AUD-08 mélange démo/réel | L06 | Aucun résultat/succès fictif en session réelle |
| AUD-09 temps réel | L06 | Nouvelle commande et reconnexion sans clic manuel |
| AUD-10 support | L09 | Ticket Express traité via Admin et réponse reçue |
| AUD-11 droits fins | L07, L14 | Matrice backend testée, menu/capacités concordants |
| AUD-12 architecture/qualité | L00, L07, L15 | ADR, CI, modules découpés, parité production vérifiée |

## 6. Couverture des modules

| Module | Lots principaux |
|---|---|
| Authentification/sessions | L05, L07, L14 |
| Dashboard | L02, L04, L06 |
| Commandes | L01–L06, L15 |
| KDS/postes | L01, L02, L03, L06, L10 |
| Catalogue/Food Builder | L10 |
| Stocks/recettes/achats/fournisseurs | L10, L11 |
| Cuisines/zones/réseau | L02, L14 |
| Dispatch/flotte/livreurs | L08 |
| Finances/remboursements/règlements | L04, L05, L12 |
| Support/demandes compte | L09 |
| Clients/CRM/fidélité/parrainage | L09, L13 |
| Promotions/campagnes | L13 |
| Personnel/permissions | L07, L14 |
| Rapports/audit/paramètres | L14 |
| Notifications/recherche | L03, L06 |
| Cake Builder/IA | L16 |
| Production/CI/exploitation | L07, L15 |

## 7. Règles de contrat et de migration

- Réutiliser les routes contrôlées dans le dépôt ; route disponible dans le code ne signifie pas déjà déployée ou complète.
- Tout contrat manquant doit recevoir DTO, autorisation, réponses/erreurs, pagination, tests et documentation/OpenAPI avant raccordement.
- Préférer changements additifs compatibles Express/Dely. Ne pas changer enums/identifiants existants en silence.
- Migrations uniquement lorsqu’un lot introduit réellement des données : permissions, détail production, paramètres, demandes de traitement, etc. Leurs schémas sont des travaux de conception, pas des tables présumées déjà présentes.
- Documenter déploiement et rollback par lot ; aucune suppression de données historiques pour faciliter une migration.
- Les événements nouveaux et leur outbox seront définis dans les contrats adoptés ; les exemples du plan ne constituent pas de nouveaux noms d’événements.

## 8. Recette et définition de terminé

Pour chaque lot : parcours clair, permissions testées, validations/erreurs/vide/chargement/réseau traités, preuves de tests, impacts Express/Dely vérifiés, documentation et PROJECT_STATE actualisés.

Commandes de base à adapter à la tranche :

```powershell
# Dans admin (prototype)
flutter analyze --no-pub
flutter test --no-pub
flutter build web --no-pub

# Dans backend
npm run lint
npm test
npm run test:integration

# Dans le futur Admin Next.js
# Utiliser les scripts lint/typecheck/test/build effectivement créés en L07.
```

Ne pas annoncer les commandes ci-dessus comme exécutées dans ce lot de planification. Une suite mockée ne remplace pas PostgreSQL, appareil, navigateur ou prestataire réel. Les sondes de l’audit, qui attestent des défauts, doivent être remplacées par des attentes de comportement correct au fil des corrections.

## 9. Décisions et dépendances externes à consigner

| Sujet | Moment nécessaire | Conséquence si non résolu |
|---|---|---|
| ADR transition Flutter/Next.js | L00 avant nouveaux modules de production | Définir les contrats/tests, reporter l’interface nouvelle plutôt que dupliquer |
| Fuseau et journée métier | L04 | Périodes explicites possibles, libellé « aujourd’hui » non certifié |
| Matrice rôles/actions | L07 | Conserver ADMIN/STAFF et périmètres actuels ; aucun nouveau privilège présumé |
| Conservation/suppression effective | L09 | Demande suivie seulement ; suppression automatisée non activée |
| Prestataire paiement/remboursement et recettes | L12/L15 | Tests simulés possibles ; flux réel non déclaré validé |
| Canal/adaptateur de règlements livreurs | L12 | Afficher dus/demandés, jamais payé sans preuve |
| Envoi campagnes/consentements | L13 | Gestion de brouillons possible ; envoi non activé |
| Accès staging, GPS, FCM, Mapbox | L08/L15 | Parcours de contrats testables ; vérification réelle différée et documentée |
| Seuils de performance et opérations | L15 | Mesures possibles ; engagement de service non certifié |

Ces sujets ne bloquent pas la rédaction du plan ou les corrections indépendantes. Ils sont traités au moment où une décision devient nécessaire, sans demander de nouveau une autorisation déjà donnée.

## 10. Premier lot concret à exécuter

**L01 — Corriger l’information de préparation KDS et détail commande**, après la vérification minimale L00 du snapshot.

Fichiers de départ : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/test/widget_test.dart`, sondes de l’audit et PROJECT_STATE.md.

Livrable : composition complète d’une commande personnalisée visible en cuisine et dans le détail, avec tests positifs et limites réseau/affichage. Aucun changement de dispatch, finance, rôles ou branding dans ce premier lot.

**Lors de la création de ce document, aucun lot n’avait été exécuté. Les mises à jour suivantes tracent son exécution.**

## 11. Suivi d’exécution

| Lot | État | Preuves / limites |
|---|---|---|
| L00 | Vérification minimale des snapshots réalisée | Champs commerce/pricing et endpoints commandes/KDS vérifiés ; ADR de transition établi en L07 ; environnement de recette métier complet restant à qualifier |
| L01 | Implémenté ; tests automatisés réussis | Mapping immuable, composant partagé complet, confirmation opérateur avant prête ; 22 tests Admin réussis ; build et analyse finale consignés dans PROJECT_STATE |
| L02 | Implémenté ; validation automatisée | Cuisines autorisées actives par UUID, vue globale ADMIN en lecture, propagation filtres, réponses tardives et dialogues obsolètes ; détails/tests/limites dans PROJECT_STATE et ADMIN_KITCHEN_SCOPE.md |
| L03 | Implémenté ; qualification automatisée | Pages de 25 lignes sur neuf collections, recherches/filtres serveur, debounce et génération de requêtes, compteurs et réconciliation limités à la page ; recette réelle/charge encore à faire, détails dans ADMIN_PAGINATION_SEARCH.md et PROJECT_STATE |
| L04 | Implémenté ; qualification automatisée | Fuseau configurable, dates civiles calculées serveur, périodes finance mémorisées, valeur commandes distincte des flux confirmés, panier entier, stock disponible, snapshot/synchronisation et erreurs explicites ; limites dans ADMIN_REPORTING_METRICS.md et PROJECT_STATE |
| L05 | Implémenté et vérifié localement | Intentions serveur, reprises, sessions et panneau Flutter ; migration appliquée localement et invariants PostgreSQL vérifiés en transaction annulée ; E2E métier réel restant. Voir [contrat L05](api/ADMIN_MUTATION_RECOVERY.md). |
| L06 | Implémenté et vérifié localement | Notifications/recherche réelles, modules démo isolés, polling 60 s borné ; 77 tests Flutter et build Web réussis, limites dans ADMIN_LIVE_SYNC.md |
| L07 | Socle implémenté et validé localement | Next.js, BFF, 11 profils/24 permissions, protection du dernier gestionnaire, migration locale, contrats générés et CI ; preuves dans PROJECT_STATE.md, parité complète L15 |
| L08 | Implémenté et vérifié localement | 218 tests backend réussis / 2 ignorés, PostgreSQL isolé, 9 BFF, 18 parcours navigateur ; recette terrain staging distincte |
| L09 | Support et revue implémentés ; recette navigateur locale réussie | 8 parcours support ordinateur/tablette rejoués le 17 octobre ; suppression effective reportée, politique non prévue par le propriétaire |
| L10 | En cours : consultation et édition ciblée Food Builder | Version attendue, motif, audit et clé de reprise ; concurrence/snapshots PostgreSQL vérifiés. Création, variantes/catégories/images, devis et recettes restent à faire ; détails dans ADMIN_CATALOG.md et PROJECT_STATE.md |
| L11–L16 | À faire | Dépendances et critères des sections précédentes conservés |

Prochaine tranche indépendante : L10, prévisualisation centrale de composition puis recettes ; compléter la création et l'édition des variantes/catégories/images. Consultation et édition ciblée Food Builder sont raccordées. La suppression effective L09 dépend de la politique à définir. Les tests automatisés ne remplacent pas une recette métier avec vrais comptes, appareils et prestataires.

### Suivi L03 — 2026-10-15
Tranche 1 : collecte complète contrôlée, 37 tests Admin réussis. Tranche 2 : écrans convertis à des pages bornées, navigation, recherche/filtres serveur, debounce, réponses tardives ignorées, conservation après mutation/refresh, choix exhaustifs des recettes chargés à la demande. Implémentation et tests automatisés réalisés ; recette PostgreSQL/navigateur avec vrais comptes et mesure de performance restent nécessaires. Résultats finaux dans PROJECT_STATE.md.

### Suivi L04 — 2026-10-16

58 tests Admin réussis ; suite backend complète 183 réussites / 2 tests optionnels ignorés, puis suite Admin ciblée 29/29 sur les derniers ajustements de précision temporelle. Analyse Flutter sans problème et build Web réussi. Jour métier configurable, presets calendaires, sélection finance retenue au retour navigation et métriques corrigées/documentées. Fuseau du lancement à configurer ; recette PostgreSQL/navigateur et déploiement non réalisés. Détails et vérifications finales dans PROJECT_STATE.md.


### Suivi L05 — 2026-10-16

71/71 tests Admin réussis, dont 13 nouveaux tests L05 (11 tests API/session et 2 parcours du panneau de récupération) ; 4/4 sondes historiques corrigées. Backend complet : 190 réussis / 2 intégrations PostgreSQL optionnelles ignorées ; 7 nouveaux tests d’intention durable, lint/build et validation Prisma réussis. Analyse Flutter sans problème. Build Web final réussi, dry-run Wasm réussi ; avertissement CupertinoIcons préexistant. Migration écrite, non appliquée ; recette PostgreSQL et E2E navigateur/API non exécutées. Stratégie Next.js documentée pour L07 ; L06 constitue la prochaine tranche. Voir [contrat L05](api/ADMIN_MUTATION_RECOVERY.md) et PROJECT_STATE.md.

### Suivi L07 — 2026-10-17

Socle Next.js et IAM achevé localement, prototype Flutter conservé. Migration 202610160002_admin_permissions appliquée après sauvegarde ; concurrence PostgreSQL sur base isolée confirme un gestionnaire restant, une modification auditée et une session révoquée. 211 tests backend réussis/2 ignorés, 77 Flutter, 8 BFF et 12 parcours navigateur ordinateur/tablette. Build Next.js, TypeScript et lint réussis. CI définie, exécution GitHub non lancée ; recette avec vrais comptes/MFA/prestataires et parité complète non déclarées terminées. Détails : ADR 0001, ADMIN_IAM.md et PROJECT_STATE.md.

### Suivi L08 — 2026-10-17

Dispatch et dossiers livreurs raccordés dans Next/Core ; reprises L05, contrôle des permissions/cuisines, incidents, preuves existantes et suivi GPS autorisé. Instantané Mapbox côté serveur et documents privés signés temporairement. Suite backend : 218 réussis/2 ignorés ; concurrence et preuves sur PostgreSQL isolé réussies ; BFF 9/9 ; navigateur ordinateur/tablette 18/18 ; TypeScript, lint et builds réussis. Filtre serveur du registre dispatch validé après changement de profil. Aucune migration L08 ni modification de fichier mobile ; recette terrain et prestataires réels restent à effectuer en staging. Détails : ADMIN_DISPATCH.md et PROJECT_STATE.md.
