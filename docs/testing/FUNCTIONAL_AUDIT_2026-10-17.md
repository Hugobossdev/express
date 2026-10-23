# Audit fonctionnel transversal — 17 octobre 2026

> Suivi après audit : le faux succès d’avis et l’affichage des exemples en mode réel ont été corrigés au premier lot. Les avis réels sont explicitement indisponibles ; leur publication persistante reste à implémenter. La CI backend fournit désormais Redis et lance l’intégration plateforme. Ces corrections ne ferment pas les autres constats. Voir [la référence de recette](PLATFORM_BASELINE.md) et le dernier journal projet pour les résultats datés.

## Conclusion et méthode

L'écosystème dispose d'un socle fonctionnel conséquent, mais toutes les fonctionnalités prévues ne sont pas terminées. Une mise en production complète ne peut pas être validée sur les preuves disponibles. Les écarts prioritaires concernent le KDS détaillé, le règlement effectif des livreurs et la validation du parcours commande-paiement-livraison avec les prestataires et appareils réels.

Périmètre : Express, Dely, Admin Flutter Web, Core API NestJS, contrats, données et automatisations. Audit local du code et de la documentation ; aucun paiement réel, envoi marketing, suppression de compte ou déploiement effectué. Référence : AGENTS.md v1.1 et ADR 0002. Next.js/admin-web est historique et ne constitue plus une quatrième interface à maintenir.

**Lecture des statuts :** « Raccordé » signifie que l'interface et les appels serveur existent ; cela ne signifie pas validation de production. « Partiel » désigne un parcours incomplet. « Non validé » désigne une preuve d'exécution manquante. Aucun pourcentage global n'est calculé : compter les écrans masquerait les écarts métier.

## Express — application clients

| Fonction | Constat | Limite / travail restant |
|---|---|---|
| Démarrage, onboarding, choix zone | Interfaces présentes ; zones serveur | Recette localisation/zone sur appareils réels à faire |
| Authentification OTP, profil, session | HTTP et renouvellement raccordés | Livraison SMS/e-mail réelle et reprise après redémarrage à valider selon environnement |
| Catalogue, catégories, recherche, fiches | Repositories HTTP et contrôleur catalogue présents | Vérifier publication d'un changement Admin dans Express sur staging |
| Food Builder | Configuration, validation serveur et recalcul présents | Recette exhaustive min/max, incompatibilités, allergènes et rupture simultanée à conserver |
| Cake Builder | **Partiel : interface de composition** | En mode réel, le code bloque l'ajout et indique que le contrat options/image doit être raccordé ; devis, capacité et réservation de production non achevés |
| Panier, devis, commande | Panier serveur, devis et création raccordés | Vérification E2E après relance/réseau incertain requise |
| Paiement | Intention serveur et ouverture du lien HTTPS CinetPay | Aucun encaissement réel démontré ; clés d'idempotence client conservées en mémoire seulement, reprise après arrêt à vérifier |
| Historique, détail, annulation, recommander | Appels Core API présents | Recette annulation/remboursement avec prestataire requise |
| Suivi préparation/livraison | Écrans, API et cartographie présents | GPS physique et actualisation continue non prouvés sur appareil |
| Adresses, favoris | CRUD / listes raccordés | Permissions GPS, réseau faible et zones limites à recetter |
| Coupons, fidélité | Compte, écritures et échange présents | Ne pas confondre avec un back-office complet de fidélité |
| Assistance | Tickets et messages raccordés | Support opérationnel, délais et affectation à compléter |
| Avis / évaluations | **Faux succès en mode réel** | `support_pages.dart:611` vide le formulaire et affiche « Avis enregistré » sans appel repository/API ; aucune publication persistée dans ce traitement |
| Notifications | Centre et intégration push présents | Réception FCM et ouverture des liens sur Android/iOS à valider |
| Export / confidentialité | Export applicatif et demande de suppression suivie par ticket | Export paginé sans snapshot global ; compte non effectivement supprimé par cette demande |
| Commandes de groupe | Création/jonction serveur présentes | `sharedCheckoutAvailable: false` ; paiement partagé indisponible |
| Repas programmés | Créneaux persistés | `automaticOrderingAvailable: false` ; aucune commande automatique garantie |
| Abonnements | Catalogue et demandes persistés | Paiement récurrent indisponible ; demande en attente ne vaut pas abonnement payé |
| Assistant / commande vocale | Recommandations budget et interprétation texte | Préférence d'humeur visuelle ; transcription audio explicitement inactive ; ne pas présenter comme IA vocale complète |
| Parrainage | Indisponibilité documentée | Contrat opérationnel à implémenter |

Preuves principales : `express/lib/core/config/app_environment.dart`, `core/repositories/http_repositories.dart`, `core/state/`, `features/builder/cake_builder_page.dart:181`, `features/upcoming/feature_pages.dart`, `features/support/support_pages.dart`, `express/README.md`. `USE_DEMO_DATA` vaut false par défaut ; les mocks existent mais sont un mode explicite.

## Dely — application livreurs

| Fonction | Constat | Limite / travail restant |
|---|---|---|
| OTP et profil | API réelle par défaut, refresh de session | Recette SMS et appareil nécessaire |
| Véhicule, documents, candidature | Métadonnées, upload/complétion et soumission raccordés | Vérifier caméra/fichier, S3 privé et validation d'un dossier réel de test |
| Disponibilité | Mise à jour serveur | Éligibilité et rafraîchissement à tester dans le parcours complet |
| Offres, acceptation/refus | API et clés d'idempotence présentes | Test de concurrence réelle à maintenir ; une offre n'est pas une mission acquise |
| Mission, retrait et remise | Transitions serveur avec codes de preuve | Contrôle terrain du bon colis et procédure de récupération des codes à recetter ; scanner QR complet non certifié |
| Incidents et historique | Endpoints et appels clients présents | Suivi administratif de résolution à vérifier |
| GPS et consentement | Consentement serveur, permission appareil, envoi localisation présents | Navigation terrain, fréquence/batterie et arrêt après mission non validés sur appareil |
| Gains | Écritures et agrégats serveur | Estimé, acquis, demandé et payé doivent rester distincts |
| Règlements | Liste et demande de règlement présentes | **Pas de chaîne complète identifiée de validation puis paiement effectif avec preuve et passage PAID** |
| Support livreur | Incidents métier présents | Support conversationnel Dely complet non établi par les preuves examinées |

Preuves : `dely/lib/core/dely_api.dart`, `dely/lib/app/state/app_state.dart`, `dely/lib/main.dart`, `backend/src/modules/drivers/drivers.controller.ts`, `drivers.service.ts`. La base URL par défaut est localhost : un build téléphone doit recevoir une adresse API accessible ; localhost désigne le téléphone/émulateur.

## Admin — exploitation Flutter Web

| Module | Constat | Limite / travail restant |
|---|---|---|
| Connexion, MFA, permissions, cuisine | Raccordés au Core API ; capacités serveur | Sessions en mémoire, reconnexion après rechargement ; recette de chaque rôle nécessaire |
| Dashboard et commandes | Lecture et actions métier raccordées | Couverture réelle par rôle/cuisine à maintenir |
| KDS | Tickets, démarrage, statut prêt | **Ticket global par commande ; progression par article/poste et contrôle qualité complet absents** |
| Catalogue / Food Builder | Produits, configuration, version attendue, prévisualisation serveur | Exhaustivité catégories, variantes et médias privés à recetter ; une route backend ne garantit pas une UI complète |
| Stocks / ingrédients / recettes | Pages opérationnelles existantes et API | Réceptions partielles, pertes, achats avancés non considérés terminés |
| Fournisseurs | Liste et création/édition raccordées | Gestion achats complète à finir |
| Achats | Lecture et réception raccordées | Création de bon d'achat non portée dans le nouveau formulaire Flutter |
| Cuisines | Liste et sélection des cuisines autorisées | CRUD complet de cuisine absent côté Admin API inspectée |
| Dispatch | Liste, détail, offre, affectation et réaffectation | Carte de dispatch et suivi graphique non portés dans le nouveau raccordement |
| Livreurs | Liste, détail, approbation/rejet avec raison | Consultation privée complète des justificatifs non portée dans Flutter |
| Finance | Paiements, remboursements, synthèses, rapprochement local | Aucun rapprochement bancaire/prestataire réel démontré ; marge/coûts/règlements fournisseurs non complets |
| Clients / CRM | Listes et statistiques | Segmentation, dossiers CRM et gestion complète de fidélité non terminés |
| Promotions | Coupons créables/modifiables | Recette application/remboursement coupon requise |
| Campagnes | Création/édition/archivage de brouillons | Pas de circuit campagne envoyée, segmentation et mesure des performances |
| Personnel et rôles | Création/édition, profil et périmètre | Matrice de rôles serveur à vérifier lors de chaque extension |
| Rapports / audit | Lectures serveur raccordées | Exports et reporting financier complet non certifiés |
| Support | Tickets, messages paginés, réponses, statuts | Affectation interne et priorité non achevées |
| Suppression de compte | Revue VERIFIED puis PROCESSING | Pas de suppression/anonymisation effective ni de politique de rétention exécutée |
| IA | Indisponible en session réelle | Pas de moteur opérationnel à annoncer |
| Actualisation | Polling REST avec reprise | Pas d'abonnement WebSocket dans `admin/lib/core/live_sync.dart` ; écart à la cible temps réel |

Preuves : `admin/lib/core/{admin_api,operations_api,live_sync}.dart`, `admin/lib/features/shell/`, `admin/lib/features/orders/catalog_configuration.dart`, `admin/README.md`. Les vues de démonstration sont séparées du chemin authentifié. Rapport détaillé complémentaire : [raccordement Admin](ADMIN_FLUTTER_CONNECTION_2026-10-17.md).

## Core API et invariants transversaux

Le backend est centralisé : identité/IAM, catalogue, commerce, clients, livreurs, Admin, engagement, notifications, stockage et cartes. REST versionné, contrats OpenAPI, Prisma/PostgreSQL, Redis, worker et journalisation/audit existent. Les quatre statuts commande/paiement/production/livraison sont distincts dans le modèle.

| Invariant | Éléments présents | Niveau de preuve / réserve |
|---|---|---|
| Prix serveur et XOF entiers | Devis, validation configuration, création commande | Source et tests backend antérieurs ; recette front-to-back complète encore nécessaire |
| Snapshot de commande | Modèle et logique commerce | Empêcher les régressions après modification catalogue |
| Stock et concurrence | Transactions et contrôles métier | Tests de charge/rupture et reprise après panne non exécutés dans cet audit |
| Attribution unique livreur | Contrôles atomiques et idempotence dans drivers | Ne pas supprimer ces contrôles en ajoutant des actions Admin |
| Preuves de livraison | Transitions et codes serveur | Preuve terrain non équivalente à un test de méthode |
| Paiements / remboursements | Adaptateurs, webhooks, idempotence, écritures | Paiement mock signé vérifié antérieurement ; prestataire réel non validé |
| Événements fiables | Outbox, worker, notifications | Délai, redelivery et panne Redis en staging à éprouver |
| Autorisations | Guards, profils Admin, scopes cuisine | Restriction globale de certaines listes en plus des capacités ; recette achats/support/dispatcher requise |
| GPS privé | Consentement et accès opérationnel | Rétention effective et comportement appareil à vérifier |
| Registre financier | Ledger et gains présents | Ne prouve ni paiement livreur ni rapprochement bancaire complet |

Le modèle `ProductionTicket` contient `orderId` unique, `kitchenId`, `status` et dates ; il ne représente pas les éléments et postes requis par le KDS cible. Les agrégats de règlements incluent REQUESTED/APPROVED/PROCESSING/PAID, mais aucune mutation opérationnelle `driverPayout.update/updateMany` de règlement effectif n'a été identifiée dans les sources et worker inspectés. La présence de l'enum PAID ne constitue pas un circuit de paiement.

## Intégrations et exploitation

- CinetPay, OTP, FCM, Mapbox et S3 ont des frontières d'intégration ; leur présence dans le code ne certifie pas la configuration de production ni la disponibilité du service dans le pays de lancement.
- Dix migrations Prisma ont été restaurées dans l'export GitHub backend lors du lot précédent. Aucune nouvelle migration exécutée pour cet audit.
- Le workflow backend fournit PostgreSQL/PostGIS ; il déclare une URL Redis sans service Redis dans ce workflow. Il exécute des tests et vérifications spécialisés, mais pas le parcours complet `test:integration` avec les trois interfaces. Un vert CI éventuel ne prouve donc pas ce parcours.
- L'état courant des exécutions GitHub Actions, la restauration d'une sauvegarde, les clés de production, HTTPS/CORS déployés, la supervision et la reprise après panne ne sont pas vérifiés ici.
- Android/iOS : aucune installation terrain ou validation de publication App Store/Play Store effectuée. La documentation de certains lots est historique ; se référer aux résultats datés plutôt qu'à une phrase générale « prêt ».

## Vérifications et portée des preuves

Les résultats du lot Admin immédiatement précédent, conservés dans les rapports et le journal projet, sont : backend 230 tests dont 225 réussis et 5 ignorés ; vérification TypeScript réussie ; suite Admin 83/83 puis régression ciblée 6/6 après correction ; build Web réussi ; intégration réelle Flutter–Nest–PostgreSQL–Redis isolée réussie. Ce ne sont pas de nouvelles exécutions de cet audit et ils ne prouvent pas une recette mobile ou prestataire réel. L'analyse Admin finale avait une information de style, sans erreur ni avertissement.

Tests relancés pendant cet audit : `flutter test --no-pub --concurrency=2` dans Express : **34/34 réussis**, code de sortie 0 ; même commande dans Dely : **4/4 réussis**, code de sortie 0. Les quatre tests Dely couvrent le contrat OTP, l'acceptation avec clé, les erreurs réseau et le refresh ; ils ne couvrent pas le parcours terrain. Ni lint global des trois apps, ni nouveau test backend complet, ni E2E prestataire réel ne sont déclarés exécutés pour cet audit. Les tests verts Express n'ont pas détecté le faux succès de publication d'avis : il manque un contrôle d'intégration de ce parcours.

## Priorités de correction et critères de sortie

1. **P1 — Supprimer le faux succès des avis et recetter le parcours critique** : raccorder les avis à un contrat persistant ou les marquer indisponibles en mode réel. Sur environnement de test configuré, commander dans Express, confirmer le paiement serveur, préparer dans Admin, accepter/retirer/livrer dans Dely et vérifier suivi et écritures. Ajouter double clic, coupure réseau, reprise après arrêt, offre concurrente et refus d'accès. Réussite = mêmes identifiants et états cohérents dans les trois apps, sans doublon.
2. **P1 — KDS par élément/poste** : persister l'avancement et le contrôle requis, interdire READY tant qu'un élément manque ; tests métier et migration ciblée.
3. **P1 — Règlements livreurs** : définir validation, exécution prestataire/manuelle traçable, référence de paiement, échec/reprise et rapprochement ; PAID uniquement après preuve, sans double paiement.
4. **P2 — Compléter les parcours Admin** : création achats, documents privés, carte dispatch, gestion cuisine selon le périmètre retenu ; conserver permissions et reprise des mutations.
5. **P2 — Temps réel et terrain** : abonnements authentifiés ou délai de polling explicitement accepté, GPS consenti et arrêté correctement, tests push sur appareils.
6. **P2 — Confidentialité et finances** : traitement effectif des demandes, règles de rétention documentées, rapprochement externe et distinction encaissé/remboursé/dû/payé.
7. **P3/P4 — Fonctions avancées** : Cake Builder serveur, campagnes envoyées, CRM/fidélité Admin, puis paiement partagé/récurrent et audio. Les rendre indisponibles ou explicites jusqu'à réalisation.

Aucun code métier modifié par cet audit. Les constats établissent les écarts ; ils n'autorisent pas à remplacer l'architecture ni à annoncer les fonctions partielles comme terminées.
