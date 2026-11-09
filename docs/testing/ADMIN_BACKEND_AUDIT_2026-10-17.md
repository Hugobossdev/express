# Vérification du backend Admin — 17 octobre 2026

Périmètre : Miadounou Core API NestJS dans `backend/`, services partagés avec Express/Dely. `admin-web/` est une interface Next.js avec BFF ; ce BFF ne constitue pas le backend métier audité.

## Conclusion

Toutes les fonctionnalités prévues par AGENTS.md ne sont pas terminées. Un socle métier important est implémenté et les vérifications exécutées passent. Cela ne constitue pas une validation de production ni une recette exhaustive de chaque route ou de Flutter Web.

## Couverture constatée dans le code

| Domaine | État observé | Preuve / limite |
| --- | --- | --- |
| Authentification et IAM | Implémentés | `backend/src/modules/identity/` : profils, permissions, guard et capacités ; authentification HTTP réelle couverte par intégration. La matrice complète des profils est principalement vérifiée par tests unitaires. |
| Dashboard et commandes | Implémentés | `admin.controller.ts`, `admin.service.ts` : listes, détail, filtres, périmètres cuisine ; annulation et remboursement délégués au commerce partagé. |
| Catalogue et personnalisation | Implémentés | Produits, catégories, variantes, groupes, édition versionnée et prévisualisation via le moteur commerce. Le test PostgreSQL dédié catalogue est ignoré dans la suite standard. |
| Stocks, recettes, achats | Socle implémenté | Ingrédients, ajustements, réservations, recettes, fournisseurs, commandes et réception complète d'achat. Ce socle ne prouve pas la couverture de tous les besoins avancés de stock/achat. |
| KDS | Partiel | Transitions QUEUED → PREPARING → READY, snapshots, stock et outbox ; contrôle de périmètre et rejeu testés en HTTP/PostgreSQL. `ProductionTicket` porte un statut par commande, sans progression persistée par article/poste ni contrôle qualité détaillé. |
| Dispatch et livreurs | Socle implémenté | Offres, attribution, transfert, expiration, dossiers et approbation/rejet ; concurrence d'acceptation et preuves testées par intégration. L'approbation du livreur est injectée dans les fixtures de cette intégration, pas testée par ce parcours HTTP. |
| Tracking | Implémentation présente, recette externe restante | Consentement, fraîcheur et périmètres dans les services drivers/maps ; aucun test Mapbox réel exécuté ici. |
| Finance et remboursements | Partiel | Consultation paiements/remboursements, agrégats et rapprochement local ; registre partagé commerce. Prestataires et remboursements réels non validés par cette session ; l'intégration utilise un paiement mock signé. |
| Règlements livreurs | Incomplet | `drivers.service.ts` crée des demandes et réserve le solde. Aucun traitement `driverPayout.update/updateMany` vers PAID trouvé dans `src/` ou `worker/`, ni endpoint Admin de validation/paiement dans les contrôleurs inspectés. Demander un règlement ne signifie pas qu'il est versé. |
| CRM et fidélité | Partiel | Liste clients et agrégats Admin ; compte/écritures/échange de fidélité côté client. Pas de console API Admin complète de gestion fidélité identifiée dans les contrôleurs inspectés. |
| Marketing | Partiel | Coupons et campagnes brouillons/archivage. Pas de lancement de campagne dans le service Admin. Le broadcast de notifications existe séparément, sans établir un cycle complet de campagne. |
| Support et vie privée | Partiel | Conversations, statuts et procédures documentées dans `docs/api/ADMIN_SUPPORT.md`, tests support présents. Affectation/priorité et suppression effective du compte explicitement hors tranche ; le test PostgreSQL support dédié est ignoré dans la suite standard. |
| Personnel, audit, rapports | Socle implémenté | CRUD personnel, révocation, journaux et statistiques. Gestion fine des profils présente ; exports et reporting métier exhaustifs non validés. |
| Gestion des cuisines | Partiel | Lecture des cuisines autorisées ; pas de CRUD Admin de cuisines exposé dans le contrôleur Admin inspecté. |

Les chemins courts du tableau sont relatifs à `backend/src/modules/admin/`, sauf indication contraire. Les mentions « implémenté » décrivent le code disponible et ne signifient pas que tous les parcours ont été testés contre un prestataire réel.

## Vérifications exécutées

- `npm test` dans `backend/` : compilation réussie ; 226 tests, 222 réussis, 0 échec, 4 ignorés.
- Tests ignorés : PostgreSQL catalogue, PostgreSQL support, PostgreSQL concurrence drivers, PostgreSQL OTP email. L'intégration plateforme couvre séparément certaines concurrences drivers mais ne remplace pas toutes ces suites spécialisées.
- `npm run lint` : contrôle TypeScript `tsc --noEmit` réussi. Le script nommé lint ne lance pas ESLint.
- `npm run test:integration` : compilation, migrations et 14 tests réussis, 0 échec/ignoré. HTTP réel, PostgreSQL local isolé `miadounou_platform_test`, Redis DB 15 ; aucune réinitialisation de la base de développement.
- Ce parcours couvre les frontières d'authentification, OTP concurrent, isolation clients/rôles, rotation refresh, calcul serveur, idempotence commandes/paiements, dernière unité de stock, KDS, acceptation concurrente, consentement/preuves de livraison, réservation concurrente des gains, désactivation/logout.
- Recherche ciblée de routes, traitements et modèles dans les contrôleurs Admin/Drivers/Customers/Engagement/Notifications, guard IAM, services Admin/Drivers et schéma Prisma.

Non exécutés : suites PostgreSQL spécialisées ignorées, recette Flutter Web, recette Next/BFF, E2E avec paiement/remboursement/FCM/Mapbox réels, validation de déploiement TLS, sauvegarde/restauration, audit de sécurité exhaustif et charge.

## Suite recommandée

1. Finaliser le KDS par article/poste et contrôle de préparation selon les invariants métier.
2. Définir puis implémenter le règlement effectif des livreurs avec validations Admin, prestataire, rapprochement et audit.
3. Exécuter les suites PostgreSQL spécialisées et les parcours Admin Flutter sur API réelle ; valider les prestataires en staging.
4. Compléter campagnes, vie privée, gestion des cuisines, fidélité/CRM et reporting selon les priorités retenues.

Aucun code applicatif, contrat, état métier ou table n'a été modifié par cet audit.
