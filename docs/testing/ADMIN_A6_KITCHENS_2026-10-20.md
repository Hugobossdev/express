# A6.2 — Gestion des cuisines

Date : 20 octobre 2026. Admin Flutter Web et Core API NestJS.

## Vérifications effectuées

- npm test : build TypeScript frais, 275 tests, 270 réussis, 5 ignorés, aucun échec. Inclut les 11 nouveaux tests cuisines et la matrice de permissions HTTP actualisée.
- Ciblés cuisines backend 11/11 : création inactive/replay, conflit de clé/version, horaires conservés, cinq catégories bloquantes, capacité, rollback audit/outbox, STAFF borné, auditeur/direction en lecture, validation DTO.
- node scripts/verify-admin-kitchens.cjs : vraie base PostgreSQL locale jetable avec migrations, replay et une seule trace, éditions concurrentes, course forcée désactivation/admission, livraison non attribuée d’une commande annulée. Base supprimée, absence vérifiée. Aucun bucket ni compte réel créé.
- npm run contracts:export : build et export OpenAPI réussis, sans DB/réseau.
- Flutter ciblés 4/4 : auditeur sans écriture, jeton temporel, conflit visible, même clé, résultat incertain bloquant une nouvelle soumission, sélecteur rechargé après désactivation.
- Flutter suite complète : 158/158. HTTP des widgets explicitement doublés ; ce n’est pas une recette navigateur.

Compilation Web standard réussie en 100,7 s ; avertissement Cupertino préexistant. Analyse finale consignée ci-dessous.

## Limites

Pas de recette manuelle navigateur de ce parcours ni checkout/paiement complet concurrent. Le script PostgreSQL reproduit le prédicat d’admission ; il n’exécute pas le commerce client complet. Pas de charge, déploiement ou modification de données métier partagées. Horaires non éditables ; sélecteurs des autres sessions sans actualisation instantanée ; registre durable AdminMutationIntent non raccordé à ces nouvelles mutations. [Contrat et décisions](../api/ADMIN_KITCHENS.md).

Un premier test widget cherchait le nom seul, l’interface affiche Cuisine : nom ; assertion corrigée puis ciblés et suite globale repassés. Une information de lint nouvelle corrigée par accolades ; information historique operations_connection_test.dart:34 conservée.

A6.2 implémenté, validation complète ouverte jusqu’à recette Web multi-profils/cuisines. A4 et Mapbox A6.1 restent différés.

- Contrôles finaux A6.2 : npm run lint réussi ; flutter analyze --no-pub --no-fatal-infos réussi, zéro erreur/avertissement, une information préexistante operations_connection_test.dart:34. git diff --check réussi. Build Web standard conservé ; aucun serveur/onglet/bucket QA créé ; bases PostgreSQL de cette recette supprimées et absence vérifiée.
