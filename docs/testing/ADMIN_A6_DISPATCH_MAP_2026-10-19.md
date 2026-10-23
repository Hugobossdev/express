# A6.1 — Validation du raccordement dispatch — 19 octobre 2026

## Livré

Panneau de suivi/carte dans le vrai détail OperationsPage dispatch. Réutilise les routes adoptées tracking/map et dispatch.read. Aucun nouveau SDK, jeton public, endpoint ni migration. Image statique sur clic, contrôle de fraîcheur/consentement via API, expiration locale et refus des réponses incohérentes ; effacement + éviction du cache Flutter. Changements session/cuisine/mission et arrière-plan protégés. Polling tracking 15 s ; appels Mapbox uniquement explicites.

## Vérifications

- flutter test --no-pub test/dispatch_tracking_test.dart : 8/8. Détail depuis liste à 320 px sans débordement, position absente ; états stricts sans point privé ; coordonnées/dates/TTL/image invalides ; clic seul déclenche map ; retrait de consentement supprime image/cache ; expiration pendant un GET retenu par un double ; changement cuisine ignore carte tardive ; configuration absente rend une erreur ; permission avant HTTP.
- flutter test --no-pub : 154/154. Flutter analyze sans erreur/avertissement, une information de style préexistante operations_connection_test.dart:34.
- Build Web standard réussi en 1732,4 s. La longue durée est celle rapportée par la commande, avec interruption prolongée des outils/du poste ; aucune conclusion de performance produit. Avertissement police Cupertino préexistant. API QA absente contrôlée à la clôture.
- Backend frais : npm run build puis node --test test/admin-dispatch.test.cjs test/drivers.test.cjs test/maps.test.cjs : 52 cas, 51 réussis, 1 ignoré, aucun échec. Backend de production inchangé ; mocks fournisseur et repository explicitement utilisés dans ces suites, intégration PostgreSQL de concurrence ignorée.
- Test opt-in ajouté : TEST_ADMIN_MAP_PROVIDER=true node --test test/live/admin-map-provider.test.cjs. Variable MAPBOX_SERVER_TOKEN présente sans affichage de sa valeur ; requête fournisseur unique sur coordonnées synthétiques 1.2,6.1. Échec réel 1/1 : BadGateway/502 Carte Mapbox indisponible, environ 6085 ms. Cause exacte non établie. Pas de retry, nouvelle clé, changement de fournisseur ou donnée personnelle envoyée.

## Échecs corrigés

Premier test d’expiration recevait un nouveau point frais à chaque polling : il ne testait pas une expiration sans réponse. Double corrigé en suspendant le GET suivant, expiration vérifiée. Assertion d’éviction du cache initialement dans un mauvais scope du test, déplacée puis suite corrigée complète verte. Ces échecs ne sont pas présentés comme des anomalies serveur. Style des nouveaux fichiers corrigé ; aucune modification du test de style préexistant.

## Réserves

Rendu Mapbox réel et parcours navigateur complet non validés après 502 ; le petit PNG Flutter est un double identifié. Aucun compte livreur réel, localisation utilisateur réelle, mission réelle ni transfert financier utilisé. Aucune configuration sensible modifiée. Pas de nouvel environnement PostgreSQL/S3 de recette créé dans cette tranche ; timers/doubles des tests démontés.

A6.1 implémenté et testé automatiquement, réserve fournisseur conservée. A6.2 reste la gestion des cuisines : lecture active existante seulement, mutations/permissions et garde des commandes ouvertes à définir puis implémenter. A4 et autres points différés restent inchangés ; aucune disponibilité production annoncée.
