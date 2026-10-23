# Audit fonctionnel Miadounou Admin — 18 octobre 2026

Rectification après relecture du code courant lors de la préparation du plan : `fetchCategories` utilise désormais `_collectPages`. Le constat de troncature à 100 catégories ci-dessous est dépassé et ne constitue plus une correction applicative à réaliser. La régression spécifique reste à vérifier. Suivi et ordre d’exécution dans `docs/IMPLEMENTATION_CORRECTION_PLAN.md`, section Exécution Admin.

Périmètre : ADMIN Flutter Web dans admin/, raccordements NestJS et contrats partagés. Audit du code et tests ciblés ; aucune recette navigateur ni preuve de disponibilité en production. Les résultats historiques du journal ne sont pas des tests rejoués aujourd’hui.

## Couverture constatée

| Module | État du parcours connecté | Limites |
|---|---|---|
| Authentification / IAM | Connexion mot de passe et TOTP, renouvellement, déconnexion, capacités, profils et périmètre cuisine | Recette réelle de chaque profil non effectuée dans cet audit |
| Dashboard | Indicateurs serveur, périodes, cuisine, incidents et commandes récentes | Polling ; pas de preuve de performance ou de déploiement |
| Commandes | Recherche, filtres, pagination, détail et snapshot, annulation et demande de remboursement | Succès prestataire réel non vérifié ; demande différente du remboursement confirmé |
| KDS | Démarrage, checklist par article, étapes de recette, contrôle final, file par poste, blocages et pagination | Pas d’affectation nominative, droits par poste, réouverture ou quantités partielles |
| Catalogue | Produits, catégories, disponibilité et archivage | Catégories chargées sur une seule page limitée à 100 |
| Food Builder | Configuration serveur des options, contraintes, allergènes et vérification du prix | Ne couvre pas un Cake Builder avancé ni sa capacité de production |
| Stocks / recettes | Ingrédients, ajustements, mouvements, recettes et étapes de production | Achats et traitements partiels restent incomplets |
| Fournisseurs / achats | Création/modification fournisseur, liste achats, réception totale | Aucun formulaire de création de bon d’achat raccordé malgré le POST backend existant |
| Cuisines | Consultation et sélection des cuisines autorisées | Pas de gestion complète création/modification/désactivation dans l’interface |
| Dispatch | Missions, détail, proposition, attribution et transfert | Pas de carte opérationnelle raccordée ; pas de recherche dans cette liste |
| Livreurs | Liste, détail, approbation/rejet des dossiers soumis | Justificatifs présentés par leurs références ; pas d’ouverture privée raccordée dans ce parcours |
| Finance | Paiements, remboursements, registre agrégé, indicateurs et réconciliation | Pas de cycle Admin de règlement effectivement payé ; pas d’export réel constaté |
| CRM | Consultation clients et agrégats | Pas de gestion métier complète CRM/fidélité |
| Marketing | Coupons et brouillons de campagne modifiables/archivables | Aucun lancement ni suivi d’envoi de campagne |
| Personnel | Création/modification, profil, cuisine et activation | Recette matricielle de tous les rôles à effectuer |
| Support | Tickets, messages paginés, réponse, statut et revue de demande de compte | Revue sans suppression effective ; pas d’affectation/priorité opérationnelle complète |
| Rapports / audit | Analytics serveur et consultation du journal d’audit | Rapports génériques ; absence d’export réel dans le parcours connecté |
| Notifications / paramètres | Boîte personnelle, lecture, lien commande, préférence de polling | Préférence en mémoire ; réglages push/compte non raccordés ; aucun abonnement WebSocket Admin |
| Assistant IA | Indisponible en session connectée | Écran de démonstration non assimilable à une intégration |

## Écarts prioritaires

1. **P1 — Contrôle des dossiers livreurs incomplet.** `operation_actions.dart` propose approbation/rejet alors que `OperationsPage.detail` affiche `RecordDetails`, qui restitue les références de fichiers en texte. Intégrer la lecture privée et ses erreurs/expiration avant une validation documentaire opérationnelle. Le contrôle serveur d’autorisation ne dispense pas de l’examen des pièces.
2. **P1 — Règlement livreur non achevé.** Le service Dely crée la demande et réserve le solde ; aucune chaîne Admin de validation/paiement/échec/rapprochement n’a été identifiée. Définir mode, référence et preuve avant PAID.
3. **P1 — Actualisation à mesurer pour l’exploitation.** `AdminLiveSync` utilise 60 secondes, avec repli jusqu’à cinq minutes après erreur. Pas d’abonnement WebSocket Admin. Risque de décision sur une lecture ancienne, même si les mutations sont revalidées au serveur. Recetter le KDS/dispatch concurrent et raccorder les événements authentifiés existants.
4. **P2 — Achats non autonomes.** `operationsFor` ne fournit que la réception totale des bons existants ; le backend propose déjà leur création. Ajouter une tranche création → réception → mouvement audité.
5. **P2 — Catalogue de catégories tronqué.** `fetchCategories` lit uniquement page=1, limit=100, puis les écrans utilisent cette collection. Au-delà de 100 catégories, les suivantes sont absentes des sélecteurs. Paginer ou rechercher côté serveur ; ne pas multiplier arbitrairement la limite.
6. **P2 — Pilotage limité.** Carte dispatch, gestion cuisines, CRM/fidélité, exports et lancement des campagnes restent à compléter par lots distincts.
7. **P2 — Maintenabilité et documentation.** `main.dart` dépasse 9 000 lignes et conserve beaucoup de démonstration ; les modules génériques affichent parfois des structures de données plutôt qu’un parcours métier dédié. La police configurée est Arial, contrairement à Inter/Manrope prévus. Des documents historiques mentionnent encore Admin prototype/Next.js malgré la décision Flutter officielle ; ne pas les prendre comme cible active.

## Points solides vérifiés dans le code

Le démarrage utilise le mode connecté par défaut. `_scopedPage` détourne les modules génériques vers leurs API et signale les modules non raccordés sans injecter les données de démonstration. Les machines commande/paiement/production/livraison restent distinctes. Les contrôles cuisine, permissions, version et idempotence existent ; le KDS impose les articles et le contrôle final avant READY. Les indicateurs financiers distinguent commandes et flux confirmés du registre. La reprise des mutations sensibles est un mécanisme explicite.

## Vérifications de cet audit

- `npm run lint` (backend) : succès, contrôle TypeScript sans émission.
- `node --test src/modules/admin/test/admin.test.cjs src/modules/admin/test/mutation-intents.test.cjs test/production-queue.test.cjs test/production-plan.test.cjs` : **47/47**, zéro échec/ignoré. Exécution sur le dist existant ; lint vérifie les sources, mais aucun build frais exécuté dans cet audit. Doubles de dépendances ; pas une intégration PostgreSQL/Redis/prestataire.
- `flutter analyze --no-pub --no-fatal-infos` et `flutter test --no-pub` : premiers lancements sans sortie, interrompus ; aucune réussite revendiquée. Relance d’analyse hors sandbox également sans résultat au moment de la rédaction.
- Non effectués : recette navigateur, tests visuels/accessibilité, build Web, intégration HTTP/PostgreSQL/Redis, prestataires et paiement réels, charge et suites Express/Dely.

## Prochaine tranche recommandée

Recette navigateur du parcours connecté avec profils cuisine/dispatch/finance, en priorité commande → KDS par poste → retrait/livraison. Compléter ensuite l’accès privé aux justificatifs et le règlement livreur ; poursuivre les achats et la carte dispatch. Cet audit ne modifie aucun comportement applicatif, contrat, table ou événement.
