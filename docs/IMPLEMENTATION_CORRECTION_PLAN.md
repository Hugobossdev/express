# Plan d’implémentation et de correction

## Exécution Admin issue de l’audit du 18 octobre 2026

Demande du propriétaire : préparer puis exécuter progressivement les corrections Admin. Cette section est le suivi opérationnel du périmètre ADMIN ; les lots transverses ci-dessous restent applicables. Référence : [audit Admin](testing/ADMIN_FUNCTIONAL_AUDIT_2026-10-18.md). Pas de nouvelle architecture, de backend parallèle ni de remise à zéro.

### Méthode d’exécution

Instruction du propriétaire du 18 octobre : à chaque clôture d’un lot ou sous-lot, actualiser immédiatement son état dans le tableau, ses preuves et la prochaine étape, ainsi que PROJECT_STATE.md. Ne pas laisser un tableau « à faire » pour un lot implémenté ; conserver explicitement les recettes ouvertes.

Un sous-lot à la fois : relire le code et les contrats, reproduire le défaut, implémenter la tranche interface/API nécessaire, vérifier, puis consigner le résultat réel ici et dans PROJECT_STATE.md. Une implémentation sans recette requise reste « implémentée, validation ouverte ». Les tests historiques ne valent pas une nouvelle exécution. Aucun déploiement ni paiement réel inclus dans ce plan.

### Ordre et critères de sortie

| Ordre | Sous-lot et rattachement | Travail concret / fichiers principaux | Validation attendue | État |
|---|---|---|---|---|
| A0 | Référence et réconciliation (lot 0) | Revalider les écarts de l’audit, SDK Flutter, analyse/tests, build backend frais avant tests ; conserver les changements existants | Résultats datés et limites, sans annoncer un défaut déjà corrigé | Contrôles statiques et pagination vérifiés ; recette globale ouverte |
| A1 | Justificatifs livreurs (lot 5) | Réutiliser GET /admin/drivers/:driverId/documents/:fileId/download-url ; composant dossier dédié dans features/shell ; API typée et ouverture privée à durée limitée, sans persister ni journaliser l’URL | Document lié au bon dossier ; rôle refusé ; fichier absent/non vérifié ; expiration puis renouvellement ; erreur réseau ; changement de session ; recette navigateur du téléchargement | Implémenté, tests automatiques réussis ; recette navigateur/stockage ouverte |
| A2 | Recette opérations (lots 2/3) | Parcours connecté commande → étapes/postes KDS → contrôle final → dispatch → retrait/remise dans le backend commun ; profils chef, préparateur, dispatcher, finance et auditeur ; corriger les défauts reproduits | Deux opérateurs concurrents, READY prématuré refusé, autre cuisine interdite, perte réseau et réponse perdue, états identiques Express/Admin/Dely ; build Web et recette visuelle | Intégration commune vérifiée ; démarrage Web vérifié ; recette écrans/profils ouverte |
| A3 | Achats autonomes (lot 5) | Formulaire fournisseur/cuisine/lignes/quantités/coûts XOF, POST existant, intention de mutation existante, détail puis réception totale ; operations_page/action/form et API partagée | Création → lecture → réception → mouvement stock ; droits achats/cuisine ; fournisseur invalide ; double soumission/réception et reprise sans doublon | Validé sur création/lecture/réception totale : navigateur achats/auditeur, 112 tests Admin et client réel ; limites documentées |
| A4 | Règlements livreurs (lot 4) | Conserver solde et réservation existants ; définir mode initial, preuve/référence, responsable ; compléter transitions, audit, écritures et rapprochement backend, Admin et lecture Dely | Solde insuffisant, concurrence, preuve absente, double validation, échec et libération du réservé, réponse perdue ; PAID seulement après preuve conforme | A4.3c partiellement recetté en navigateur : approbation/rechargement/reconnexion/reprise/traitement vérifiés ; garde CORS 6 tests réussis. Session auditeur corrigée et testée automatiquement (dashboard non bloquant ; 401/403 bloquants), contention login/refresh vérifiée. Auditeur Web validé : MFA/dashboard/finances/liste/détail/actualisation, sans action ni preuve accessible. Délai Redis borné, QA locale 10 s/défaut 3 s ; test Redis réel 1/1. Backend 255 réussis/5 ignorés, Admin 133/133 historiques inchangés. Dépôt Web de nouveau refusé par le contrôle navigateur le 19 octobre malgré autorisation explicite ; aucun fichier transféré, confirmation ouverte. Attente infinie du sélecteur corrigée (DOM, focus/cancel, limite 2 min, nettoyage/résultats tardifs) ; Admin 139/139. Différé explicitement par le propriétaire : sélection manuelle et confirmation Web restent ouvertes ; recette temporaire arrêtée/nettoyée. Preuves A4.1–b et correctif sélecteur conservés |
| A5 | Temps réel Admin (lot 6) | Réutiliser événements/rooms autorisés ; raccordement progressif commandes/KDS/dispatch, relecture après reconnexion et polling de secours ; core/live_sync et contrôleurs existants | Session expirée, room interdite, doublons, événements tardifs, rupture/reconnexion et changement cuisine ; mesurer délai réel | A5.1 + A5.2 implémentés et vérifiés : client Flutter Web, reconnexion/relecture REST, déduplication/générations et polling indépendant. Admin 146/146 ; intégration Flutter/API/PG/Redis réelle 1/1 ; Web natif connecté, invalidation puis suspension/reprise vérifiées. Recette croisée prolongée/charge encore ouverte ; A4 et autres réserves restent différés |
| A6 | Carte dispatch et cuisines (lot 5) | Carte issue du contrat GPS existant avec fraîcheur/consentement et indisponibilité ; gestion cuisines selon contrats adoptés, protection des commandes ouvertes | GPS absent/ancien/refusé ; aucune fuite entre périmètres ; désactivation sans casser opérations en cours | A6.1 raccordé au détail des missions : suivi autorisé, carte statique sur clic, expiration/cache/session/cuisine protégés. Admin 154/154 ; backend ciblé 51 réussis/1 ignoré ; build Web réussi. Fournisseur réel : essai unique 502, réserve conservée. A6.2 gestion cuisines implémentée : création inactive, édition/activation/désactivation protégée, permissions et idempotence ; 270 tests backend réussis/5 ignorés, 158 tests Admin réussis et PostgreSQL isolé validé. Build Web réussi ; recette navigateur et horaires différés |
| A7 | Finance, rapports et exports (lot 7) | Distinguer flux confirmés et cohortes ; rapprochement externe ; exports réellement téléchargeables avec droits, filtres et traçabilité | Totaux comparés au registre sur mêmes bornes/cuisine, remboursements partiels et anciennes captures ; export sans données hors périmètre | À faire après A4 pour les règlements |
| A8 | Support et confidentialité (lots 5/7) | Améliorer parcours dédié ; définir affectation/priorité ; procédure effective des demandes de compte avec conservation des écritures | Historique, permissions et compte tiers ; aucune résolution assimilée à une suppression ; procédure documentée et testée avant clôture effective | À concevoir par tranche |
| A9 | CRM, fidélité et campagnes (lot 9) | Définir actions CRM et écritures fidélité ; campagnes avec audience, consentement, file, déduplication et résultats ; conserver brouillons actuels | Changements traçables et cohérents côté client ; campagne envoyée seulement après envoi réel confirmé, échecs visibles | Différé après stabilisation opérations |
| A10 | Qualité interface et maintenance (continu) | Extraire progressivement main.dart lors des lots concernés ; harmoniser Inter/Manrope après vérification des ressources/licences ; nettoyer les mentions historiques contradictoires sans supprimer les ADR | Navigation/régressions, responsive tablette/bureau, clavier/contraste, chargement/vide/erreur ; aucun module supprimé | Progressif, pas de refonte globale |
| A11 | Recette de clôture (lot 8) | Matrice rôles/cuisines, migrations test, prestataires de test, sauvegarde/restauration, sécurité et charge sur périmètre choisi | Dossier de preuves avec blocages explicites ; publication seulement sur demande correspondante | À faire ; aucune disponibilité production annoncée |

### Décisions à préparer au fil des lots

Pour A4, préparer une proposition concrète de règlement manuel tracé et comparer au mode prestataire avant de demander le choix du propriétaire ; ne pas inventer un prestataire ni certifier un paiement. Pour A6, documenter les champs et effets d’une désactivation de cuisine. Pour A8/A9, préciser les actions métier et règles de conservation/consentement avant mutation. Continuer les travaux indépendants tant qu’une décision manque.

### Premier passage — 18 octobre 2026

- Audit relu et comparé au plan transverse et au code courant.
- Correction de constat : fetchCategories utilise déjà _collectPages ; aucune correction applicative de pagination à appliquer à l’aveugle. Ajouter/vérifier une régression dédiée au-delà de 100 catégories dans A0.
- Contrat existant de téléchargement privé livreur identifié dans storage.module.ts ; A1 réutilisera cette route, sans exposition publique des documents.
- Analyse Flutter relancée ; aucun résultat final au moment de cette rédaction. Les tests et la recette restent ouverts. Le présent passage livre le plan et sa réconciliation, pas les fonctions A1–A11.

---

Date : 17 octobre 2026. Statut : lots 0/1A avancés et reprise persistante du lot 1B implémentée et vérifiée localement. La recette des appareils et des trois interfaces reste ouverte ; les lots métier suivants ne sont pas déclarés terminés.

Mise à jour du 18 octobre : première tranche KDS 3A vérifiée localement — Admin 87/87, backend ciblé 40/40, intégration isolée 15/15 ; contrôle final obligatoire et avancement par ligne au poste initial Préparation. Migration appliquée seulement en base de test. Le lot 3 complet et la recette visuelle/appareil du lot 2 restent ouverts.

Tranche 3B du 18 octobre vérifiée localement : postes/étapes ordonnés de recette, snapshot au devis/commande, contrôle des prérequis et conversion de l’historique. Admin 89/89, backend ciblé 87/87, intégration 16/16 ; contrôles statiques et contrats générés réussis. Correction de la comparaison des ingrédients JSONB incluse. Migration de recette appliquée uniquement à la base isolée ; pilotage global par poste et recette sur appareils encore ouverts.

Avancée lot 2 : `npm run test:flutter-order` vérifie désormais les trois clients HTTP Flutter sur la même commande issue du parcours isolé. Exécution locale réussie : plateforme 16/16 et trois tests Flutter 1/1 chacun ; mêmes identifiants, montant, livraison terminée, gain unique et sortie des missions actives. Voir [procédure et limites](testing/SHARED_ORDER_FLUTTER.md). Cette preuve des repositories ne clôture pas la recette des écrans/appareils ; aucune intégration de prestataire réel n’est déduite.

Suivi : [référence de recette](testing/PLATFORM_BASELINE.md). Les avis réels restent explicitement indisponibles et leur publication persistante reste à implémenter. Le lot 1B conserve désormais les identifiants et clés de reprise par compte/API, avec reprise explicite, clôture atomique du devis et purge limitée au compte lors de la déconnexion. Dernières vérifications : suite Express complète 52/52 ; backend identité/commerce 67/67 ; intégration HTTP/PostgreSQL/Redis 15/15 ; TypeScript réussi ; analyse Express globale sans erreur/avertissement (51 informations). Les échecs antérieurs restent au journal. La fermeture physique sur appareil et la recette des trois interfaces restent à terminer ; le lot 2 n’est pas déclaré achevé.

Périmètre : TRANSVERSE — Express, Dely, Admin Flutter Web et Miadounou Core API NestJS. Source : [audit fonctionnel](testing/FUNCTIONAL_AUDIT_2026-10-17.md). Les priorités ci-dessous sont celles de ce plan ; elles ne remplacent pas les catégories produit P0–P4 d’AGENTS.md.

## Résultat visé

Livrer d’abord un parcours fiable : catalogue et personnalisation → commande et paiement confirmé serveur → préparation contrôlée → affectation unique → retrait et remise prouvés → suivi et écritures financières cohérents. Compléter ensuite les fonctions d’exploitation puis les fonctions avancées.

Conserver l’existant : Express et Dely Flutter mobile, Admin Flutter Web dans `admin/`, backend central NestJS, contrats REST `/api/v1/` et événements partagés. Ne pas recréer `admin-web/`, introduire de BFF Next.js ou déplacer les règles métier dans Flutter.

## Ordre des lots et dépendances

| Ordre | Lot | Priorité | Dépendances | Preuve attendue |
|---|---|---|---|---|
| 0 | Référence de recette et environnement isolé | Immédiate | Aucune | Commandes reproductibles, données fictives isolées |
| 1 | Faux succès et reprise des actions | Immédiate | 0 | Aucune confirmation sans persistance ; aucun doublon après reprise |
| 2 | Parcours critique commun automatisé | Immédiate | 0, 1 | Même commande suivie dans Express, Admin et Dely |
| 3 | KDS par article et poste | Avant exploitation cuisine complète | 2 | READY impossible si un élément requis manque |
| 4 | Règlements livreurs traçables | Avant promesse de paiement opérationnelle | 2 | Paiement prouvé, rapprochement et anti-doublon |
| 5 | Compléter les outils Admin | Avant exploitation autonome | 2 ; 3/4 selon module | Actions disponibles aux seuls profils autorisés |
| 6 | Temps réel, GPS et push sur appareils | Avant lancement public | 2 | Reconnexion, rattrapage et arrêt du tracking validés |
| 7 | Confidentialité et pilotage financier | Avant lancement public | 2, 4 | Procédure effective et conservation des écritures |
| 8 | Recette prestataires et préparation du lancement | Avant lancement public | 1–7 pertinents au périmètre lancé | Parcours réel contrôlé et restauration vérifiée |
| 9 | Fonctions avancées | Après stabilisation du socle | Contrats métier spécifiques | Chaque fonction a son propre critère de sortie |

L’ordre est séquentiel par défaut. Les incertitudes découvertes au lot 2 doivent être corrigées avant d’ajouter des fonctions avancées. Les lots 3 et 4 peuvent être découpés sans imposer une refonte globale.

## Lot 0 — Préparer une référence vérifiable

**Actions :** figer la liste des parcours à recetter ; créer/réutiliser un jeu de données synthétiques avec client, cuisine, profils Admin et deux livreurs ; isoler PostgreSQL, Redis, stockage et prestataires de test. Réutiliser les scripts existants de vérification plutôt que créer un second dispositif concurrent. Clarifier les divergences des README historiques.

**Fichiers concernés :** `backend/scripts/`, `backend/test/`, `.github/workflows/`, `docs/testing/`, les README et scripts de lancement des applications.

**Validation :** reproduire les tests disponibles depuis les commandes documentées ; identifier les suites ignorées et les prérequis ; prouver qu’aucune base de développement/production n’est réinitialisée. Enregistrer versions, résultats et limites dans `docs/PROJECT_STATE.md`.

**Sortie :** une procédure de recette commune reproductible. Les résultats actuels restent une référence datée : Express 34/34 et Dely 4/4 relancés lors de l’audit ; preuves Admin/backend antérieures décrites dans le rapport.

## Lot 1 — Corriger les faux succès et sécuriser la reprise

Avancement : lot 1A correctif réalisé ; contrôle démo réussi. Lot 1B implémenté localement avec SharedPreferences pour les seuls identifiants et clés, une résolution serveur protégée et des actions explicites. Aucun token, prix ou snapshot n’est enregistré. `POST /orders` garde son comportement ; la clôture utilise la même ligne de devis pour interdire une création tardive. Voir [CHECKOUT_RECOVERY.md](api/CHECKOUT_RECOVERY.md) pour les garanties et les limites du stockage local.

### 1A. Publication d’avis Express

**Correction immédiate :** en mode réel, retirer le message « Avis enregistré » tant qu’aucun enregistrement serveur n’existe. Afficher clairement l’indisponibilité ; conserver la démonstration explicitement identifiée. Ne pas ajouter une liste d’avis fictifs présentée comme vérifiée.

**Implémentation complète suivante :** examiner les modèles et contrats existants ; définir le lien à une commande livrée, les droits, les doublons et la visibilité/modération. Ajouter uniquement le contrat et la persistance manquants, puis raccorder repository, état et écran. Les règles d’évaluation/modération proposées doivent être documentées avant de les considérer adoptées.

**Fichiers :** `express/lib/features/support/support_pages.dart`, repositories/contrôleurs Express concernés ; module backend et schéma uniquement après examen de l’existant ; contrats OpenAPI.

**Tests :** échec réseau ne vide pas le formulaire ; refus d’accès explicite ; aucun succès sans réponse persistée ; avis relu après recharge pour la version complète ; double soumission contrôlée.

### 1B. Reprise des écritures sensibles

**Actions :** vérifier la reprise d’une commande/paiement après arrêt de l’application ; réutiliser d’abord les identifiants et intentions serveur. Si une persistance locale est nécessaire, limiter les données au contexte de reprise, la lier au compte et la purger à la déconnexion. Ne jamais persister une nouvelle intention en remplacement d’une opération incertaine sans relecture serveur. Étendre la même vérification aux offres, réceptions et règlements.

**Tests :** double clic, réponse perdue après commit, refresh de session, redémarrage, changement de compte ; une seule commande, intention ou écriture finale. Conserver le mécanisme Admin de récupération des mutations existant.

**Sortie :** absence de faux succès et récupération explicite des opérations ambiguës.

## Lot 2 — Valider une tranche verticale des trois applications

**Parcours :** publier un produit/configuration Admin ; le lire dans Express ; sélectionner une adresse éligible ; obtenir le devis serveur ; commander ; confirmer un paiement de test côté serveur ; préparer ; proposer une mission ; l’accepter dans Dely ; confirmer retrait puis remise ; relire états et écritures dans les trois applications.

**Variantes obligatoires :** paiement refusé/dupliqué, rupture ou changement de recette entre devis et commande, acceptations concurrentes, code de preuve incorrect, livraison avant retrait, annulation selon état, accès d’une autre cuisine et d’un autre utilisateur, perte de réponse après commit.

**Fichiers :** tests d’intégration commerce/drivers/Admin, scripts plateforme existants ; tests Flutter de parcours aux frontières HTTP. Séparer tests contractuels, intégration HTTP/DB et recette des interfaces : aucun ne remplace les autres.

**Sortie :** rapport portant les mêmes identifiants métier, transitions attendues et absence de doublons ; liste exacte des étapes encore simulées. Le paiement mock est une étape de test, pas une preuve CinetPay réel. Corriger les échecs avant de poursuivre le parcours concerné.

## Lot 3 — Terminer le KDS métier

Tranche 3B : étapes ordonnées de recette et postes configurables, figés au devis/commande ; checklist de schéma 2, action complete_step et conversion explicite du schéma 1 conservant le travail. Voir [contrat des étapes](api/KDS_PRODUCTION_STEPS.md) et PROJECT_STATE.md pour les vérifications. Le pilotage global filtré par poste, les responsabilités par poste et les traitements partiels restent à définir.

Tranche 3A : checklist persistante par ligne commandée au poste initial `PREPARATION`, avancement versionné et contrôle final enregistré ; les deux routes READY exigent ces prérequis. Historique repris explicitement, aucune auto-certification des tickets déjà prêts. Voir [contrat initial, migration et limites](api/KDS_CHECKLIST.md). Les extensions 3B ci-dessus conservent ces garde-fous ; le lot 3 complet n’est pas déclaré terminé.

**Conception ciblée :** compléter le ticket global avec les éléments de production et leurs postes/étapes requis, sans fusionner états commande, paiement, production et livraison. Réutiliser le snapshot commandé. Définir explicitement le contrôle requis avant remise.

**Implémentation :** migration additive et stratégie de reprise pour tickets ouverts ; opérations serveur autorisées par cuisine/profil ; verrouillage ou version attendue ; audit et outbox ; contrat unique ; interface Flutter affichant les éléments, blocages et actions autorisées.

**Fichiers :** `backend/prisma/`, module Admin/production existant, contrats, pages KDS Admin et tests associés.

**Tests :** commande multi-articles, élément non prêt, préparations concurrentes, rejeu, élément annulé, accès autre cuisine, reprise après panne. READY et code de retrait doivent respecter les prérequis réellement adoptés.

**Sortie :** aucune commande prête si un élément requis ou son contrôle manque ; états cohérents dans Express et Dely. Avant migration : documenter sauvegarde, retour arrière applicatif et traitement des tickets historiques.

## Lot 4 — Achever les règlements des livreurs

**Décision à formaliser :** moyen de règlement initial et responsable de validation. Pour une première version manuelle, exiger preuve et référence de paiement ; ne pas transformer une approbation administrative en paiement effectif. Pour un prestataire, n’ajouter l’adaptateur qu’après vérification de ses conditions et de son contrat.

**Implémentation :** conserver demande/réservation de solde ; compléter validation, traitement, succès, échec et rapprochement avec les états existants. Autorisations finance, justification, idempotence, piste d’audit et règles de libération de la réservation. Relier chaque règlement aux écritures sans recalculer les gains depuis le frontend.

**Fichiers :** services drivers/finance existants, worker si nécessaire, schéma/migrations ciblées, Admin finance et Dely gains/règlements.

**Tests :** demande supérieure au solde, demandes simultanées, double validation, preuve absente, paiement échoué, réponse perdue, confirmation dupliquée. Afficher distinctement acquis, réservé, en traitement et payé.

**Sortie :** PAID seulement après preuve acceptée selon le mode retenu ; aucun double paiement ; rapprochement consultable par finance et statut exact dans Dely.

## Lot 5 — Compléter l’exploitation Admin

Traiter chaque sous-lot comme une tranche vérifiable :

| Sous-lot | Travail | Critère de sortie |
|---|---|---|
| Achats | Création de bon, lignes et fournisseur via API existante ; réception complète actuelle conservée | Création → lecture → réception → mouvement de stock audité, sans double réception |
| Dossiers livreurs | Consultation privée des documents via droits et URL temporaires existants | Utilisateur autorisé seulement ; URL expirée et refus traités ; aucun fichier privé public |
| Dispatch | Carte opérationnelle à partir du contrat existant, fraîcheur GPS, états indisponibles | Localisation affichée seulement si autorisée et suffisamment récente |
| Cuisines | Définir les champs/actions nécessaires puis compléter le CRUD manquant | Périmètres maintenus ; désactivation sans casser les commandes ouvertes |
| Rôles | Recette super admin, chef, stock, achats, dispatcher, finance, support, auditeur | Droits contrôlés côté serveur ; lecture/action interdite sans permission ; pas d’élargissement global pour débloquer un écran |
| Support | Affectation et priorité si retenues, suivi des incidents | Historique et restrictions cuisine/rôle cohérents |

**Fichiers :** `admin/lib/features/shell/`, `admin/lib/core/operations_api.dart`, modules Admin/drivers/storage/maps/customers et contrats existants.

Ne pas modifier simultanément tous les formulaires. Valider un sous-lot avant le suivant. Les réceptions partielles, pertes et achats avancés nécessitent leurs propres règles avant extension.

## Lot 6 — Temps réel, GPS et notifications

**Actions :** raccorder progressivement les abonnements authentifiés déjà prévus côté backend ; conserver le polling Admin comme secours pendant la migration. Au reconnect, relire l’état serveur ; dédupliquer les événements et rétablir les abonnements autorisés. Ne pas inventer de nouveaux noms d’événements concurrents.

**Terrain :** vérifier consentement, permission refusée, GPS désactivé, mission terminée, déconnexion et passage arrière-plan. Mesurer la fréquence utile sans imposer une collecte permanente. Valider la navigation et la procédure de preuve sur téléphone. Tester FCM avec un compte de test et lien vers une commande autorisée.

**Tests :** expiration de session, room interdite, perte réseau/reconnexion, événement en double ou retardé ; arrêt du flux GPS ; absence de données privées en notifications.

**Sortie :** mises à jour et rattrapage vérifiés ; délais mesurés et documentés ; Android/iOS recettés sur le périmètre réellement lancé. Une impossibilité locale de tester iOS reste un manque de preuve à lever sur un environnement adapté.

## Lot 7 — Confidentialité, finances et rapports

**Confidentialité :** transformer la revue de demande en procédure effective documentée : identification, données concernées, anonymisation/suppression selon règles applicables, conservation nécessaire, révocation des accès et preuve de traitement. Préserver les écritures et obligations de conservation ; aucune suppression en cascade improvisée. Les règles légales locales seront vérifiées au moment de définir cette procédure.

**Finance :** compléter le rapprochement des transactions prestataire avec les écritures internes, remboursements et règlements. Définir chaque indicateur : chiffre d’affaires, encaissé, remboursé, dû, payé et marge. N’afficher une marge que si les coûts nécessaires existent. Ajouter les exports requis avec droits et traçabilité.

**Tests :** données appartenant à un tiers, demande répétée, révocation de session, conservation des écritures, remboursement partiel et doublons de rapprochement.

**Sortie :** statut de confidentialité fidèle à l’action réalisée ; montants réconciliables jusqu’aux références externes, aucune estimation présentée comme paiement.

## Lot 8 — Vérifier avant ouverture au public

**Prestataires :** configurer l’environnement de test puis une recette réelle limitée et explicitement encadrée : OTP, paiement/remboursement, stockage privé, Mapbox, FCM. Ne pas faire de dépense ou d’envoi réel depuis une suite automatique par défaut.

**CI et exploitation :** fournir les dépendances réellement nécessaires aux tests d’intégration, dont Redis lorsque requis ; exécuter migrations sur base vierge et upgrade de test ; vérifier HTTPS/CORS, configuration production, secrets, santé API/worker, alertes et reprise de l’outbox. Tester sauvegarde et restauration. Documenter retour arrière applicatif et traitement des migrations sans promettre un rollback SQL universel.

**Recette :** navigateur Admin avec rôles/cuisines ; installation et permissions mobiles ; parcours normal et échecs ; performances à charge réaliste définie ; accessibilité et réseau faible. Utiliser un périmètre de lancement explicite pour les fonctions encore indisponibles.

**Sortie :** dossier de preuves datées, aucune anomalie bloquante ouverte sur le périmètre lancé, responsables d’incident et procédure de récupération connus. Le déploiement/publication fait l’objet de la demande correspondante ; ce plan n’exécute aucun lancement.

## Lot 9 — Fonctions avancées, après stabilisation

| Fonction | Tranche utile | Critère de sortie |
|---|---|---|
| Cake Builder | Contrat options/image/date → devis serveur → capacité/réservation → commande | Aucun prix ou créneau garanti uniquement par Flutter |
| Campagnes | Audience autorisée → lancement → file d’envoi → résultats | Consentement, anti-doublon, statut envoyé réel et suivi d’échec |
| CRM/fidélité Admin | Gestion métier limitée, droits et écritures | Modification traçable ; effets cohérents sur le compte client |
| Groupe | Panier partagé et propriétaire du paiement avant partage financier | Prix/stock serveur ; aucune promesse de paiement partagé sans implémentation |
| Programmation / abonnement | Calendrier et politique de paiement/exécution explicites | Commande automatique créée une seule fois après prérequis valides |
| Audio / assistant | Transcription puis interprétation avec confirmation | Aucune commande ni dépense sans validation ; capacités réelles clairement affichées |

Chaque nouvelle intégration exige vérification de compatibilité, maintenance et conditions ; aucune dépendance n’est ajoutée par ce plan.

## Règle de clôture de chaque lot

1. Lire le dernier état, confirmer le contrat et limiter le changement au sous-lot.
2. Mettre à jour schéma/contrat et consommateurs concernés lorsque nécessaire ; préserver les identifiants et snapshots.
3. Exécuter les contrôles adaptés : TypeScript backend, analyse Flutter de l’app modifiée, tests métier et intégration pertinents. Ajouter une régression pour un défaut démontré, pas un test qui reproduit simplement le code.
4. Rapporter les commandes, résultats, tests ignorés/non exécutés et limites de preuve ; ne pas assimiler un mock à un prestataire réel.
5. Mettre à jour `docs/PROJECT_STATE.md`, contrats, instructions et stratégie de migration/récupération concernées.

**Prochaine tranche recommandée : recette des trois interfaces du lot 2 et fermeture physique sur appareil**. Conserver les limites de preuve des préférences et des paiements mock. Aucun calendrier ferme n’est donné avant cette recette : elle doit préciser les écarts restants et les décisions de règlement et de KDS.

## Avancement 3C — 18 octobre 2026

File KDS par poste raccordée au backend et à Flutter Admin : filtres de disponibilité, blocages explicites, recherche/pagination serveur et conservation des filtres. Contrôle final maintenu dans la vue d’ensemble. Contrat : docs/api/KDS_STATION_QUEUE.md. L’affectation nominative et les permissions par poste restent ouvertes ; conserver les droits cuisine existants. La recette réelle des interfaces/appareils du lot 2 reste ouverte ; le règlement réellement payé reste au lot 4.

Complément A0 du 18 octobre : analyse Flutter réussie (0 erreur/avertissement, 1 information préexistante). Test dédié de 101 catégories ajouté ; suite pagination 6/6 réussie. Première exécution : 5 succès/1 échec dû à l’encodage de la réponse simulée avec accents ; header JSON UTF-8 ajouté, relance verte. Aucun changement du code applicatif nécessaire. A0 reste ouvert pour build/backend frais, suite complète et recette ; prochaine implémentation A1.

## Exécution A1 et progression A2 — 18 octobre 2026

A1 implémenté et vérifié automatiquement : consultation privée intégrée au détail livreur, route existante, accès temporaire en mémoire et ouverture explicite, invalidation session/cuisine/arrière-plan, gestion erreur/retry. Aucun nouveau contrat ni dépendance. Tests A1 8/8 ; suite Admin complète 100/100 avant le dernier test unitaire ajouté ; analyse sans erreur/avertissement, une information préexistante ; build backend frais et tests admin-dispatch 3/3 ; build Web réussi. Détails et recette restante : testing/ADMIN_A1_PRIVATE_DOCUMENTS.md. A1 reste « implémenté, recette navigateur/stockage ouverte ».

A2 démarré : intégration isolée finale 17/17 et les trois clients Flutter 1/1 chacun sur la même commande ; le premier essai restreint a échoué sur le verrou SDK puis la relance autorisée passe. Paiement mock et approbation dossier seedée : ne prouvent pas un prestataire ni une validation documentaire réelle. Tentative d’ouverture du build dans le navigateur intégré : page blanche ; diagnostic ressources locales en cours. A2 non clôturé ; prochaine étape résoudre le rendu puis recetter écrans/profils, conserver A3 ensuite.

Complément A2 : démarrage visuel du build confirmé dans le navigateur après compilation avec --no-web-resources-cdn. Les logs du premier chargement montrent des erreurs de récupération CanvasKit/Roboto externes. Utiliser le build avec ressources locales pour poursuivre la recette sur réseau restreint. A2 reste ouvert pour connexion, profils et écrans métier ; A1 pour téléchargement depuis stockage de test. Serveur de recette temporaire arrêté.

## Exécution A3 et préparation A4 — 18 octobre 2026

A3 implémenté : formulaire fournisseur actif/lignes d’ingrédients de la cuisine, quantités/coûts XOF entiers, 100 lignes maximum et refus doublons ; création par intention persistante purchase.create, resourceId=cuisine avant existence du bon. Lecture des lignes/total serveur dans la liste ; réception totale existante conservée. Aucune migration/dépendance ni élargissement STAFF. OpenAPI/types régénérés. Contrat et limites : api/ADMIN_PURCHASE_ORDERS.md.

Vérifications acquises : Flutter Admin 103/103 ; backend Admin/reprise 43/43 ; intégration isolée HTTP/PostgreSQL/Redis 17/17, run 448ca0da-6668-483a-b18b-e23af544b694, nettoyage réussi. Création unique après rejeu, aucun stock avant réception, réception unique avec mouvement/audit et refus autre cuisine vérifiés. TypeScript lint et build réussis. Analyse et build Web finaux en cours de collecte. A3 : implémenté, recette navigateur ouverte. A1/A2 demeurent ouverts pour fichiers de test/écrans par rôle, pas déclarés clôturés.

A4 : proposition concrète enregistrée dans decisions/ADMIN_PAYOUT_PROPOSAL.md ; choix du mode manuel avec preuve/référence ou prestataire demandé au propriétaire. Pas de paiement réel ni de statut PAID ajouté sans règle adoptée. Prochaine tranche : recette A3 et A1/A2, puis A4.1 après choix du mode.

Décision A4 du propriétaire reçue pendant le lot : « Manuel avec référence et justificatif ». Le choix du mode est levé. Poursuivre A4.1 à partir de decisions/ADMIN_PAYOUT_PROPOSAL.md : référence technique existante conservée, référence externe et justificatif privé distincts, validation administrative séparée de paiement confirmé ; aucun transfert automatisé. Les fonctionnalités A4 ne sont pas encore implémentées.

Clôture des contrôles automatiques A3 : build Web final réussi ; analyse finale sans erreur/avertissement, une information de style préexistante. A3 reste implémenté et testé automatiquement, recette navigateur à faire. Prochain lot métier : A4 manuel, mode désormais validé.

## A4.1–A4.2 — Backend manuel livré et vérifié — 18 octobre 2026

Instruction de suivi appliquée : tableau principal actualisé, pas seulement journal ajouté. A4 reste en cours ; ces deux sous-lots ne clôturent pas le parcours Admin.

| Sous-lot | État au 18 octobre | Preuves / suite |
|---|---|---|
| A4.1 Contrat et migration | Implémenté et vérifié sur base isolée | Colonnes additives, preuve privée, finance.payout, OpenAPI/types ; 13 migrations appliquées dans miadounou_platform_test uniquement |
| A4.2 Transactions et stockage privé | Implémenté et testé automatiquement | Suite backend 245 réussites/0 échec/5 ignorés ; intégration finale 18/18, run d992de24-5086-4f68-b751-461338fd799b ; aucune écriture financière réelle |
| A4.3 Interface Finance / lecture Dely | À réaliser | Liste, soldes séparés, dépôt/lecture pièce, actions et reprise après réponse perdue ; exclure précisément finance/payouts du périmètre cuisine dans le client, sans retirer le contrôle des autres routes Finance |
| A4.4 Échecs et reprise complète | Partiel | Rejet avant traitement et blocage après traitement vérifiés ; traitement d’échec prouvé après PROCESSING reste ouvert, aucun relâchement automatique de réserve |
| A4.5 Recette réelle limitée | Non réalisée | Navigateur/profils, stockage synthétique réel et contrôle des pièces ; aucun prestataire/transfert bancaire réel |

Contrat : api/ADMIN_MANUAL_PAYOUTS.md. approve/process/reject/confirm_paid versionnés et idempotents ; confirmation exige montant exact, référence unique normalisée, date/moyen, fichier privé techniquement vérifié et lié au règlement. Reçu par acteur/clé/ressource ; audit/outbox et deux écritures de règlement atomiques, gains historiques conservés. Solde driverBalance partagé Dely/Finance, réservé et payé séparés. Permission finance.payout pour ADMIN finance/super_admin, STAFF exclu.

Sécurité du stockage : même ETag pour signature, scan et gel, aucune publication ; preuve seulement liée à son règlement, durée de lecture 120 secondes. Tests stockage avec doubles ; preuve de l’intégration = métadonnées synthétiques, pas un fichier bancaire réel. Migration développement/production non appliquée ; rollback conservant colonnes, preuves et registre documenté. Prochaine exécution : A4.3, puis recette des parcours encore ouverts A1/A2/A3/A4.

## Complément A3 — Référentiels, reprise et client réel — 18 octobre 2026

Demande explicite de reprise A3 appliquée avant A4.3. Sous-lot de correction implémenté et vérifié automatiquement : après rechargement, supprimer les références devenues absentes/inactives sans perdre quantités/coûts ; bloquer toute soumission sur chargement de choix échoué ; conserver les protections de contexte et d’incertitude. Libellés des sélecteurs bornés visuellement. Double HTTP de test aligné sur les rejets définitifs serveur.

Preuves : 9/9 ciblés ; suite Admin 110/110 ; analyse zéro erreur/avertissement et une information préexistante ; client Flutter réel 1/1 contre base éphémère migrée puis supprimée, création → stock 0 → réception → stock 3 → bon RECEIVED, MFA et CORS vérifiés. Rapport : testing/ADMIN_A3_PURCHASE_VALIDATION.md. Build Web final en cours de collecte.

A3 reste implémenté et testé automatiquement ; recette manuelle navigateur/profils non exécutée dans ce complément, donc aucune clôture globale annoncée. Tableau A3 actualisé. A4.1/A4.2 backend restent acquis ; A4.3 interface Finance demeure à réaliser après cette reprise demandée.

Vérification finale du complément A3 : build Web avec ressources locales réussi (66,8 secondes), avertissement police Cupertino préexistant ; analyse finale sortie 0 avec une information de style préexistante seulement. Les 110 tests Admin et le Live client réel 1/1 restent les preuves de ce lot. A3 reste en attente de recette manuelle navigateur, comme indiqué au tableau.

## Clôture de recette nominale A3 — 18 octobre 2026

Tableau principal actualisé. A3 validé sur le périmètre livré : création/lecture/réception totale d’un bon, droits achats/auditeur et stock vérifiés en navigateur sur environnement jetable. Bon synthétique unique total 600 XOF ; stock 0 à création puis 3 à réception, un seul mouvement ; lecture auditeur sans création. Comptes et base QA supprimés, serveur statique arrêté. Preuve visuelle et détail : testing/ADMIN_A3_BROWSER_2026-10-18.md.

Deux corrections UI issues de la recette : composant de lignes en français sans champs techniques ; retrait de la recherche achats que le serveur ignorait. 11 tests ciblés et suite Admin 112/112 ; analyse sans erreur/avertissement, une information préexistante. Mode normal du lanceur réel 1/1 rejoué après ajout du mode --browser-a3. Les scénarios de charge/panne complète/production ne sont pas validés par cette recette et restent décrits dans le rapport. Aucun paiement fournisseur ajouté. A4.3 interface Finance est la prochaine tranche.

Clôture des vérifications et du nettoyage A3 : build standard restauré sans API QA (54,5 secondes), adresses QA absentes du fichier généré ; test Live normal 1/1 après modification du lanceur ; environnements temporaires supprimés et serveur statique/onglet fermés. A3 est validé sur création/lecture/réception totale avec les limites du rapport. Prochaine tranche : A4.3.

## A4.3a — Consultation des règlements livreurs — 18 octobre 2026

Tranche ADMIN de lecture raccordée au backend A4.1/A4.2 : nouvel onglet Finance, liste paginée 20 éléments, filtre de statut, détail et soldes globaux du livreur. Modèles Dart stricts : aucun montant absent ou fractionnaire converti artificiellement en zéro. Chargement, vide, erreur et actualisation explicites ; données effacées au changement de session, réponses tardives ignorées. Le solde distingue gains, demandé, approuvé, en traitement, réservé, payé et disponible.

Correction du périmètre : seule la famille exacte finance/payouts est exclue du contexte cuisine du client HTTP. Les autres routes Finance conservent leurs restrictions. L’onglet des règlements reste accessible aux ADMIN autorisés sans cuisine active ; les flux par cuisine affichent alors leur restriction habituelle. Lecture seule ; aucun bouton ne simule un paiement ou une validation. Pas de modification API, schéma ou comportement Dely/Express.

Preuves : suite Flutter Admin 119/119, dont 7 nouveaux tests (permission, absence de cuisine et maintien du refus des autres flux, contrat HTTP, données invalides, détail/solde, changement de session et réponse tardive, pagination/filtre, erreur/vide et largeur 320). Premier passage ciblé 6 réussis/1 échec : débordement de 2,4 pixels du filtre, corrigé puis suite complète réussie. Analyse : zéro erreur/avertissement, une information préexistante operations_connection_test.dart:34. Build Web final réussi (77,0 secondes, ressources locales), avertissement de police Cupertino préexistant ; première compilation réussie en 97,6 secondes.

Suite A4.3b : transitions approve/process/reject avec motif/version, conservation de clé et contenu après résultat incertain, lecture du reçu puis du détail ; dépôt/finalisation/lecture du justificatif privé ; confirmation manuelle référence/moyen/date avec reconnaissance du paiement déjà effectué hors application. Puis recette navigateur Finance et stockage réel de test. A4 complet reste ouvert. Migration de développement/production toujours non appliquée par ce sous-lot.

## A4.3b — Validations, preuve privée et reprise — 18 octobre 2026

Sous-lot interface implémenté : motif/version pour approuver, rejeter avant traitement, passer en traitement, confirmer un paiement externe avec référence/moyen/date/preuve et reconnaissance explicite du paiement déjà effectué. Montant serveur non éditable, aucune instruction de transfert. Dépôt PDF/PNG/JPEG jusqu’à 5 Mio, client PUT sans bearer, finalisation obligatoire et reprise du même fileId ; consultation privée temporaire en deux clics, effacement à expiration/session/arrière-plan. Contrôle des URL partagé avec les justificatifs livreurs existants.

Reprise : clé et corps figés avant envoi ; journal Web local par API et acteur authentifié, conservant uniquement les demandes non résolues. Échec du journal bloque l’envoi, pas de jeton/octets/URL stockés. Après réponse incertaine, relecture du reçu puis de l’état, ou rejeu exact ; version supérieure rapproche l’ancienne demande sans second POST ; aucune répétition passé six jours. Le changement de poste/effacement du journal nécessite un rapprochement serveur, pas une invention de clé.

Preuves : 11 nouveaux tests actions ; suite Admin finale 130/130, première suite 127/127 ; ciblés interopérabilité dossiers/règlements 23/23 avant ajout des trois derniers cas. Client Flutter réel 1/1 via verify-flutter-admin.cjs --payouts, base et bucket S3 jetables : approbation → traitement → vrai dépôt/vérification/téléchargement du PDF synthétique → PAID/version 3, gains 4000/payé 1200/réservé 0/disponible 2800, deux écritures uniques ; environnement nettoyé. Build standard final 97,6 secondes, URL QA absentes. Lint backend et syntaxe du lanceur réussis. Analyse finale consignée dans PROJECT_STATE.md.

Recette navigateur tentée mais non validée : formulaire affiché ; échecs connexion réseau/identifiants puis Authentication throttling unavailable persistant après relance et vérification préalable du limiteur ; Redis PING/Lua indépendants réussis. Cause non établie, aucune protection désactivée. Pas de parcours Finance/auditeur, sélecteur Web ou durabilité localStorage annoncé validé. Trois bases QA jetables supprimées, serveurs/onglet arrêtés, build standard restauré. Rapport : testing/ADMIN_A4_MANUAL_PAYOUT_VALIDATION.md.

Prochaine tranche A4.3c : reproduire/résoudre la connexion de QA depuis le navigateur, puis recette Finance/auditeur, rechargement avec demande incertaine et sélection du justificatif. A4 reste ouvert, notamment limites historiques après PROCESSING, double validation entre personnes distinctes, réconciliation de l’historique et staging/production. Aucun déploiement ni paiement réel.

## A4.3c — Recette navigateur partielle et garde CORS — 19 octobre 2026

Tableau principal actualisé. Connexion Finance avec MFA réussie ; approbation, rechargement immédiat, reconnexion et reprise depuis le journal local réellement vérifiés, puis passage en traitement. État final contrôlé en base : unique demande PROCESSING/version 2, deux reçus, exactement un audit d’approbation et un de traitement, zéro écriture de règlement ; réservé 1200/payé 0/disponible 2800 XOF pour 4000 de gains synthétiques. Capture : testing/screenshots/admin-a4-processing-2026-10-19.jpg.

Cause du refus de PUT reproduite : origine QA 127.0.0.1:8090 absente des origines MinIO autorisées ; localhost:8080 passe le précontrôle réel. Le lanceur annonce et vérifie maintenant MIADOUNOU_QA_WEB_ORIGIN (défaut localhost:8080) avec un précontrôle S3 en lecture seule, avant la recette ; aucune ouverture des droits de stockage. Six tests ciblés réussis, syntaxe et build backend frais réussis. Build standard restauré (36,6 s), adresse QA absente. Les 130 tests Admin du 18 octobre restent historiques : pas de nouvelle exécution globale sans changement de Dart métier.

A4.3c n’est pas clôturé : téléversement sur origine conforme refusé par la validation de sécurité du navigateur, motif autorisation refusée par l’utilisateur ; aucun contournement ni upload indirect après ce refus. Le parcours auditeur a rencontré deux P2028, donc non validé. Le limiteur a aussi connu un échec alors que sa connexion Redis était ready, cause non établie ; aucune sécurité modifiée. Rapport détaillé : testing/ADMIN_A4_BROWSER_2026-10-19.md.

Nettoyage : environnement courant arrêté par finish, sortie 0 ; base et bucket supprimés. Initialisation interrompue nettoyée après identification positive de la fixture, contrôle des noms/rôles/référence/absence de commandes et bucket vide ; vérification finale zéro base et zéro bucket restants parmi ces deux environnements. Onglets fermés, serveurs statiques arrêtés. Prochaine étape : dépôt/confirmation avec autorisation de téléversement, auditeur et stabilité des transactions ; A4 reste ouvert, pas de passage déclaré à A5.


## A4.3c — Reprise autorisée, session et erreurs de transaction — 19 octobre 2026

Autorisation explicite du propriétaire pour le PDF synthétique de test reçue. Nouvelle tentative setFiles rejetée par le contrôle de sécurité du navigateur, qui rapporte encore un refus utilisateur ; ce résultat ne remet pas en cause l’autorisation écrite. Aucun contournement par API, commande ou autre navigateur après rejet. Dépôt, finalisation, lecture de preuve et confirmation PAID Web restent non validés.

Diagnostic affiné du parcours auditeur : POST login HTTP 200 observé, puis dashboard P2028 ; le client assimilait cet échec de chargement à un échec de connexion et fermait la session valide. Le dashboard devient non bloquant pour les erreurs hors 401/403, avec erreur explicite et possibilité de reprise dans le shell existant ; aucun dashboard fictif. Les refus 401/403 et les erreurs de capacités/périmètre restent bloquants. Trois tests vérifient 409, 503 et un vrai appel dashboard 403. Login/refresh utilisent maxWait 10 s et timeout 15 s, sans répétition automatique des écritures ni du MFA. Test réel PostgreSQL/Redis avec une connexion occupée 3 s : échec reproduit avant correction, login et refresh réussis après, session unique et révocation vérifiée.

P2028 est désormais exposé comme 503 PROVIDER_UNAVAILABLE, avec consigne de vérifier toute mutation non confirmée ; P2034/P2002 restent 409. Trois tests du filtre couvrent ces codes et l’absence de détails privés. Contrat partagé Express/Dely/Admin, sans route, table ou événement supplémentaire.

Vérifications : Admin 133/133 ; backend 254 réussis, 5 ignorés, zéro échec (259 cas). Lint TypeScript réussi. Analyse Flutter : aucune erreur ni avertissement, une information préexistante operations_connection_test.dart:34. Build QA isolé .dart_tool/qa/a4-web réussi en 77,7 s. Après chargement de ce build, deux connexions auditeur refusées 503 Authentication throttling unavailable : diagnostic Redis ready/code null, cause non établie ; aucun assouplissement du limiteur. La correction de session est validée automatiquement, pas encore par une consultation auditeur Web réussie. Capture réelle : testing/screenshots/admin-a4-auditeur-blocked-2026-10-19.jpg.

Finance Web : approbation puis traitement constatés. Lecture finale indépendante de la fixture : règlement 7c07d2d9-d20b-4e43-a911-dc776b176c72 PROCESSING/version 2, montant 1200, proofFileId null ; deux reçus, exactement un audit approve et un process ; seule écriture DRIVER_EARNING 4000, aucun débit de règlement. Aucun paiement réel ni état PAID annoncé.

A4.3c reste partiel. Prochaine étape : résoudre l’indisponibilité locale du limiteur sans désactiver ses protections, obtenir une consultation auditeur Web vérifiée et reprendre le dépôt via le contrôle navigateur ou une prise en main du propriétaire. Ne pas passer A4 à terminé sur la seule base des tests automatiques.


Clôture technique de cette reprise : build Web standard réussi en 80,6 s (avertissement police Cupertino préexistant), port QA 61645 absent du JavaScript généré ; trois tests de session rejoués après corrections de style, 3/3. Lanceur QA arrêté par finish avec sortie 0, suppression du bucket annoncée ; serveur statique arrêté et deux onglets de recette fermés.


## A4.3c — Réserve auditeur Web levée — 19 octobre 2026

Connexion MFA normale et consultation auditeur réellement validées sur le backend recompilé : dashboard, flux Finance, liste et détail des règlements, actualisation ; aucune commande de validation ni d’accès à la preuve. Capture et rapport : [recette auditeur](testing/ADMIN_A4_AUDITEUR_2026-10-19.md). Base contrôlée après lecture : REQUESTED/version 0, montant 1200, zéro reçu/audit et aucun débit de règlement.

Correction bornée du délai Redis : configuration IDENTITY_REDIS_COMMAND_TIMEOUT_MS validée 100..10000 ms, défaut 3000 conservé ; lanceur navigateur local 10000 ms. Test Redis réel reproduit 503/ready après pause locale 3,2 s avec défaut 3 s, sans répétition et compteur exécuté une seule fois ; même pause réussie à 10 s. Quotas, TOTP anti-rejeu et refus d’indisponibilité vérifiés. Ce mécanisme n’établit pas à lui seul la cause historique des incidents précédents.

Vérifications : backend 255 réussis, 5 ignorés, zéro échec ; test Redis réel ciblé 1/1, configuration 1/1 ; build/lint/syntaxe réussis. Aucun Dart changé : 133 tests Admin et build standard de la reprise précédente conservés, pas de nouvelle exécution annoncée. A4.3c et A4 restent partiels uniquement sur les réserves restantes, notamment dépôt/finalisation/lecture/confirmation Web, sans nouvel essai d’envoi après le refus antérieur. Prochaine tranche : recette de justificatif autorisée par le contrôle navigateur ou prise en main du propriétaire.

Clôture vérifiée : déconnexion auditeur revenue à l’écran de connexion, onglet fermé, serveur statique arrêté. Trois environnements créés dans cette reprise (dont un arrêté immédiatement à fermeture de stdin) terminés avec sortie 0 et nettoyage du lanceur ; inventaire indépendant : zéro de leurs trois bases et zéro de leurs trois buckets restants. Clés de test Redis aléatoires expirantes, aucun FLUSH. Build standard inchangé et port QA 61645 absent.



## A4.3c — Reprise du justificatif Web, contrôle d’envoi bloquant — 19 octobre 2026

Demande explicite de poursuivre dépôt et confirmation reçue. Environnement local jetable relancé avec délai Redis QA 10 s et CORS localhost:8080 ; connexion Finance MFA normale HTTP 200. Approve puis process effectués depuis le navigateur. Première tentative de process refusée côté formulaire pour motif non conservé lors du changement d’action ; motif ressaisi, relu avant soumission, traitement réussi. Aucun double POST réussi ni reçu supplémentaire.

Le sélecteur Web du PDF synthétique de 54 octets a été ouvert. setFiles a été rejeté par le contrôle de sécurité du navigateur : l’outil rapporte une autorisation d’envoi non accordée pour localhost:8080. Cela ne contredit pas l’autorisation écrite du propriétaire, mais empêche techniquement l’action. Aucun autre essai ni contournement API/CLI/autre navigateur. Aucun fichier téléversé ; aucune confirmation PAID. Formulaire resté en attente du sélecteur, onglet affiché et conservé pour prise en main.

Contrôle indépendant PostgreSQL : règlement f9d32f93-1dd2-4d24-8b54-0fe0944b586e PROCESSING/version 2/montant 1200/proofFileId null ; zéro StoredFile ; deux reçus ; exactement un audit approve et un process ; gain 4000 et aucun débit de règlement. A4.3c reste partiel ; réserve auditeur précédemment levée conservée.

Aucun code modifié ni suite automatique rejouée dans cette reprise ; les 255 tests backend réussis/5 ignorés et 133 tests Admin antérieurs restent historiques. Capture : testing/screenshots/admin-a4-proof-handoff-2026-10-19.jpg. Environnement volontairement actif pour reprise, expiration QA vers 20:38 Africa/Lagos avec nettoyage du lanceur ; ne pas le déclarer déjà supprimé. Prochaine action requise : autorisation effective dans le contrôle navigateur ou prise en main du propriétaire pour le dépôt synthétique, puis reprendre la vérification/confirmation et les contrôles de registre.


## A4.3c — Contrôle après sélection déclarée par le propriétaire — 19 octobre 2026

Le propriétaire indique avoir sélectionné le PDF synthétique. Vérification du même onglet et du backend, sans nouvelle tentative de téléversement automatisée : écran toujours « Dépôt en cours… », champs désactivés, aucun retour du sélecteur traité par l’application. Aucun avertissement/erreur dans les journaux console consultés. Lecture PostgreSQL indépendante : règlement f9d32f93-1dd2-4d24-8b54-0fe0944b586e PROCESSING/version 2, proofFileId null, zéro StoredFile, deux reçus ; seule écriture DRIVER_EARNING 4000. Cela établit l’absence de réception serveur, sans infirmer le geste de sélection déclaré par le propriétaire. La cause exacte de l’absence de retour du sélecteur n’est pas établie ; ne pas assimiler une sélection à un dépôt réussi.

Confirmation PAID non soumise : preuve obligatoire absente. Aucune nouvelle action financière, aucun nouveau setFiles, aucun contournement du refus précédent. Aucun code modifié ni suite automatique rejouée. Capture enregistrée : testing/screenshots/admin-a4-proof-selection-pending-2026-10-19.jpg. Réserve auditeur validée maintenue ; A4.3c toujours partiel. Onglet conservé pour prise en main ; backend QA et serveur statique volontairement actifs dans la fenêtre précédemment annoncée, pas de nettoyage prétendu effectué.

Prochaine action requise : terminer ou annuler le sélecteur resté en attente dans l’interface ; attendre le retour de sélection et la mention de justificatif vérifié avant confirmation. Si le sélecteur a déjà disparu, une reprise manuelle de l’écran sera nécessaire ; aucun paiement ni nouvel upload à inventer. Objectif restant : dépôt reçu, vérification/consultation privée, confirmation synthétique et contrôle de deux écritures uniques, puis nettoyage et clôture documentée.


## A4.3c — Blocage du sélecteur corrigé et testé — 19 octobre 2026

Correctif Flutter du champ natif rattaché au DOM, événement de retour de focus, annulation/erreurs et attente bornée à deux minutes avec nettoyage et rejet des résultats tardifs. Sélection et transfert désormais distingués dans les libellés. Aucun relâchement des contrôles serveur ni confirmation sans preuve. Rapport : [correction du sélecteur](testing/ADMIN_A4_PICKER_FIX_2026-10-19.md).

Preuves : sélection 5/5 et actions 12/12 ; suite Admin finale 139/139 ; analyse sans erreur/avertissement, information de style préexistante ; build QA final 115,1 s réussi. Ancienne fixture expirée et nettoyée par le lanceur, nouvelle recette initialisée ; panne locale de limiteur observée pendant compilation (10013 ms) conservée comme limite. A4.3c reste partiel tant que sélection réellement reçue, vérification, consultation et confirmation Web ne sont pas prouvées. Aucune API/commande utilisée pour remplacer l’envoi navigateur refusé.


## Décision du propriétaire — poursuite des lots indépendants — 19 octobre 2026

A4.3c est laissé en attente à la demande explicite du propriétaire ; ne pas réclamer de nouvelle sélection avant sa reprise. Correctif sélecteur conservé : Admin 139/139, analyse sans nouvelle anomalie, build standard 85,3 s réussi, port QA absent du JavaScript. Nouvelle recette arrêtée par finish avec sortie 0, serveur statique arrêté ; inventaire indépendant zéro base et zéro bucket restants pour 625997... / d152a0bd... ; aucun onglet de recette restant à l’inventaire navigateur. L’approbation sélectionnée juste avant interruption n’avait pas été soumise ; aucun paiement effectué.

## A5.1 — Contrat temps réel des collections cuisine — terminé, 19 octobre 2026

Backend Socket.IO existant étendu, sans dépendance : subscribe.kitchen { kitchenId } et unsubscribe.kitchen {}, accusés ok/FORBIDDEN. Un abonnement cuisine actif par connexion, validé sur orders.read, rôle ADMIN/STAFF, cuisine active et affectation STAFF. Session/profil courants revérifiés ; cuisine d’un événement résolue depuis sa commande en base, jamais depuis une indication Redis. Messages state.changed inchangés et minimaux ; aucun GPS, détail client ni justificatif diffusé.

Les réponses de souscription devenues obsolètes après changement/désabonnement sont écartées ; une autorisation d’émission en cours ne survit pas à un changement de génération. Révocation de session déconnecte ; changement de profil/affectation et désactivation cuisine arrêtent les émissions de collection. Quota de cent souscriptions par connexion conservé. Anciens abonnements user/order inchangés.

Preuves : quatre nouveaux tests métier 4/4 ; test de transport réel Socket.IO/Redis 1/1, IAM/base doublés explicitement ; réception locale observée 30 ms sur ce test, sans promesse de latence en production. Suite backend 259 réussis/5 ignorés/0 échec (264 cas), build et lint réussis. Aucun Dart modifié dans A5.1 : 139 tests Admin de correction du sélecteur restent historiques. Pas de migration ni de déploiement.

Contrat et limites : [ADMIN_LIVE_SYNC.md](api/ADMIN_LIVE_SYNC.md), [rapport A5.1](testing/ADMIN_A5_REALTIME_BACKEND_2026-10-19.md). A5 n’est pas clos : prochaine tranche A5.2 raccordement Flutter, gestion du jeton/session, reconnexion + relecture REST, déduplication/événements tardifs et repli polling. Le serveur de recette A4 utilisé auparavant ne montait pas attachRealtime ; la future recette A5 devra explicitement monter le serveur Socket.IO. A6–A11 restent ensuite à exécuter par tranches indépendantes.


## A5.2 — Flutter raccordé, reconnexion et polling de secours — 19 octobre 2026

Tranche livrée et vérifiée sur le périmètre décrit : transport natif WebSocket Web, Engine.IO v4/Socket.IO du contrat existant, aucune nouvelle dépendance. Handshake avec jeton hors URL, cuisine autorisée confirmée par accusé ; relecture REST après chaque connexion/reconnexion et événement valide. Déduplication bornée 512 IDs, regroupement 150 ms, génération de connexion/cuisine/session et rattrapage unique d’un GET en cours. Rotation de jeton réauthentifie ; arrière-plan, déconnexion, désactivation et démontage ferment le transport. Vue globale ou permissions insuffisantes : REST seulement.

Polling indépendant conservé à 60 s et backoff REST 120/240/300 s ; reprise WebSocket 2/4/8/16/30 s, timeout handshake 10 s, heartbeat borné. Bandeau connecté/secours/suspendu réellement lié à l’état. Contrôleurs actifs rechargés via liveVersion existant ; aucun événement n’est utilisé comme état métier complet.

Preuves : suite Admin 146/146 ; analyse aucune erreur/avertissement, une information préexistante. Build standard final 125,4 s, QA 110,8 s ; avertissement Cupertino préexistant. Flutter réel 1/1 via --realtime contre NestJS/PostgreSQL/Redis isolés : souscription, rupture/reconnexion/relecture, polling pendant panne, pause et logout. Premier essai réel échoué avant test (PostgreSQL indisponible), reprise réussie ensuite ; aucun effacement de volume partagé. Backend lint et syntaxe du lanceur réussis, pas de nouvelle suite backend globale pour ce changement de client/outillage.

Recette Web native : chef/MFA HTTP 200, bandeau connecté et GET vérifiés ; invalidation synthétique sans mutation, lecture de 22:06:06 à 22:06:36 avant polling 60 s. Désactivation puis réactivation : socket fermé puis retour connecté dans la capture finale ; le DOM textuel avait brièvement conservé le statut de secours avant rendu. Aucune mesure de latence réseau déduite de ces horodatages. Déconnexion revenue au formulaire ; preuve : testing/screenshots/admin-a5-realtime-2026-10-19.jpg.

Nettoyage : environnements --realtime et --browser-a5 arrêtés, bases 219871... et 42c72a... supprimées ; inventaire indépendant zéro restante. Aucun bucket de stockage créé dans A5.2. Serveur statique et seul onglet créé pour cette recette fermés, onglets utilisateur conservés. Build standard sans port QA 61645 vérifié.

Rapport : [A5.2](testing/ADMIN_A5_FLUTTER_REALTIME_2026-10-19.md). Les réserves A4 restent différées à la demande du propriétaire. A5 global conserve la matrice prolongée multi-opérateurs/cuisines et la charge, pas de disponibilité production annoncée. Prochaine tranche indépendante du plan : A6.1 carte dispatch avec fraîcheur/consentement GPS, en conservant ces réserves pour recette ultérieure.


## A6.1 — Localisation et carte du détail dispatch — 19 octobre 2026

Raccordement des routes existantes tracking/map, sans nouveau service, SDK, contrat de statut ou permission. Dans Dispatch → Consulter le dossier : état GPS explicite puis carte statique Mapbox demandée par clic seulement si point frais et autorisé. Contrôles stricts de réponse/date/coordonnées/PNG ; image effacée à expiration, révocation observée, erreur de suivi, changement de mission/cuisine/session, arrière-plan et démontage. Éviction du cache Flutter, aucun stockage persistant. Suivi relu toutes les 15 s seulement tant que le panneau est actif ; aucun rafraîchissement fournisseur automatique ni itinéraire simulé. Logo/attribution Mapbox dans l’image conservés sans recadrage.

Validation : nouveaux tests 8/8, suite Admin 154/154, analyse zéro erreur/avertissement et une information préexistante ; build Web standard réussi en 1732,4 s (durée réelle incluant une longue interruption des outils/du poste), avertissement police Cupertino préexistant. Backend frais puis tests ciblés dispatch/drivers/maps : 51 réussis/1 ignoré sur 52, aucun échec.

La variable serveur Mapbox est renseignée ; un unique essai réel avec coordonnées synthétiques a échoué en 502 Carte Mapbox indisponible après environ 6,1 s. Cause fournisseur/réseau/configuration non déterminée ; aucun secret ou URL exposé, aucune autre tentative ni changement de fournisseur. Les images du test Flutter sont des doubles PNG identifiés ; elles ne prouvent pas un rendu fournisseur réel. Cette réserve reste ouverte conformément à l’instruction du propriétaire ; aucune nouvelle demande de configuration ni reprise A4.

Contrat : api/ADMIN_DISPATCH_MAP.md ; rapport : testing/ADMIN_A6_DISPATCH_MAP_2026-10-19.md. A6 n’est pas clôturé. Suite indépendante A6.2 : gestion des cuisines, actuellement consultation active seulement via GET /admin/kitchens ; définir les mutations et leurs permissions/effets sur commandes ouvertes avant raccordement. Aucune fausse action de création/désactivation ajoutée à l’interface dans A6.1.


### A6.2 — Gestion des cuisines — 20 octobre 2026

- Tranche verticale API + Flutter : liste complète/recherche, création inactive, nom/adresse/capacité, activation/désactivation avec motif, jeton de concurrence et Idempotency-Key. Sélecteur actif GET /admin/kitchens conservé ; rechargement après succès, blocage opérationnel si rechargement échoue.
- Contrat et décisions : [ADMIN_KITCHENS.md](api/ADMIN_KITCHENS.md), OpenAPI exporté. kitchens.read pour super_admin/direction/auditeur et accès historique, kitchens.write pour super_admin/ADMIN historique ; STAFF ne peut pas écrire. Aucune migration, suppression, nouvelle dépendance ou réaffectation de commandes.
- Désactivation : commandes, production, livraisons engagées, achats et réservations ouverts refusés. Une livraison non attribuée/proposée d’une commande annulée ne bloque pas artificiellement la désactivation. Capacité non abaissable sous les commandes ouvertes pour une cuisine active. Transactions Serializable, audit/outbox et replay atomiques.
- Preuves fraîches : suite backend 270 réussis/5 ignorés sur 275 ; ciblés cuisines 11/11 ; Flutter ciblés 4/4, suite 158/158. Script verify-admin-kitchens.cjs : vraie base locale jetable migrée, replay sans doublon, conflit d’éditions, course désactivation/admission forcée et livraison annulée ; base supprimée et absence vérifiée. Le prédicat d’admission est reproduit dans cette recette PG : ce n’est pas le checkout client complet.
- Validation Web statique : build Web réussi en 100,7 s (avertissement Cupertino préexistant). Analyse finale consignée ci-dessous. Recette manuelle navigateur de gestion non effectuée.
- Réserves explicites : horaires conservés sans édition (format non adopté), intentions durables de ces nouvelles mutations non raccordées, sélecteurs des autres sessions sans propagation instantanée. Après résultat incertain, consultation avant nouvelle création. Pas de disponibilité production annoncée. A4 et Mapbox 502 toujours différés.
- Suite : A6.2b recette navigateur multi-profils/cuisines et pertes réseau ; A7.1 flux/rapports/exports peut avancer indépendamment des réserves A4. A6 complet conserve ses validations ouvertes.

- Contrôles finaux A6.2 : npm run lint réussi ; flutter analyze --no-pub --no-fatal-infos réussi, zéro erreur/avertissement, une information préexistante operations_connection_test.dart:34. git diff --check réussi. Build Web standard conservé ; aucun serveur/onglet/bucket QA créé ; bases PostgreSQL de cette recette supprimées et absence vérifiée.
