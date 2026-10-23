# A3 — Recette navigateur du 18 octobre 2026

Périmètre validé : création, consultation et réception totale d’un bon d’achat avec le profil achats ; consultation du bon reçu avec le profil auditeur. Application Flutter Web officielle, API NestJS et PostgreSQL/Redis réels, données synthétiques uniquement. Aucun achat ni règlement fournisseur réel.

## Environnement reproductible

`backend/scripts/verify-flutter-admin.cjs --browser-a3` réutilise le lanceur existant. Il refuse la production et les hôtes DB/Redis distants ; crée une base aléatoire `miadounou_flutter_test_<uuid>`, la migre et démarre Core sur une adresse loopback éphémère. JWT/poivres/secrets de webhook sont générés uniquement pour ce processus. Deux comptes synthétiques ADMIN portent les profils achats et auditeur ; MFA conservée, mot de passe public de fixture limité à cette base temporaire, aucune information de compte réel.

Le lanceur affiche les identifiants synthétiques et la base URL, accepte `code` (TOTP synthétique actuel), `inspect` (états/quantités/mouvements du seul environnement QA) et `finish` (arrêt et suppression de la base). Un watchdog de 60 minutes ferme l’environnement si la recette n’est pas terminée. Le mode normal sans argument continue de lancer les tests Flutter puis de supprimer sa propre base ; il a été rejoué avec succès après modification.

Compiler Admin avec API_BASE_URL égal à l’URL loopback affichée et --no-web-resources-cdn ; servir build/web sur loopback ; utiliser les contrôles visibles du navigateur. Après recette, fermer l’onglet, envoyer finish, arrêter le serveur statique et reconstruire sans l’URL QA. Aucun reset de la base de développement.

## Parcours réellement effectué

1. Connexion du compte achats avec mot de passe et TOTP, navigation Cuisines & réseau → Achats : liste vide et action Nouveau bon d’achat disponible.
2. Sélection de `[TEST A3] Fournisseur navigateur` et `[TEST A3] Riz navigateur (kg)` ; quantité 3, coût unitaire 200 XOF. Soumission dans l’interface réelle ; champs et fermeture désactivés pendant l’enregistrement.
3. Retour à la liste : un seul bon ORDERED, total serveur 600 XOF. Inspection du serveur : quantité 0 et aucun mouvement de stock.
4. Ouverture des lignes puis Réceptionner la totalité ; saisie d’un motif synthétique et confirmation dans l’interface.
5. Après réception : même bon RECEIVED, action de réception disparue ; inspection serveur : quantité 3 et exactement un mouvement. Bon de test : `f45b821b-8392-4896-bb51-a14447aeb5c0`.
6. Déconnexion puis connexion du compte auditeur avec MFA. Consultation du même bon ; action de création absente. La vérification auditeur porte sur un bon déjà reçu, pas sur une tentative de réception d’un bon encore commandé.
7. Rechargement du build corrigé, nouvelle connexion auditeur et vérification visuelle : statut Réceptionné, libellés français, données de ligne lisibles, aucune recherche d’achats non prise en charge ni bouton de création. Capture enregistrée ci-dessous.
8. Inspection finale : toujours un seul bon reçu, total 600, quantité 3, un mouvement. Fermeture de l’onglet et fin du lanceur : sortie 0 et base QA supprimée. Serveur statique arrêté. Build standard sans l’URL QA relancé séparément.

![Bon synthétique réceptionné, profil lecture seule](screenshots/admin-a3-received-auditeur-2026-10-18.jpg)

## Corrections issues de cette recette

- Les lignes ne montrent plus de noms techniques comme unitCostMinor/ingredientId : composant PurchaseOrderLines dédié, libellés français, valeurs du snapshot serveur et mention explicite des valeurs absentes, sans zéro fabriqué. Statuts ORDERED/RECEIVED traduits à l’affichage seulement.
- La recherche offerte dans Achats n’était pas appliquée par purchaseOrders côté serveur. Elle est retirée de cette liste pour éviter des résultats non filtrés présentés comme une recherche. Le contrat backend et les autres recherches restent inchangés ; une vraie recherche achats pourra constituer une extension ultérieure.

## Vérifications automatiques et incidents

- 11 tests A3 ciblés réussis, puis suite Admin 112/112. Analyse finale : zéro erreur/avertissement, une information préexistante operations_connection_test.dart:34.
- Build de recette final réussi avec ressources locales (61,7 secondes), avertissement de police Cupertino préexistant. Le build standard est restauré après la recette ; résultat final dans PROJECT_STATE.md.
- Lanceur en mode normal rejoué : test Live 1/1 avec vrai client Flutter, Core, DB, Redis, MFA et CORS ; création/réception et solde de stock vérifiés, base dédiée supprimée.
- Première tentative de recette : watchdog initial de 15 minutes expiré avant fin du parcours. L’interface a figé la soumission comme résultat incertain au lieu d’annoncer un succès. Base temporaire supprimée ; tentative non comptée comme recette réussie. Fenêtre QA portée à 60 minutes et recette entièrement recommencée.
- Un code TOTP périmé a été refusé, puis la connexion auditeur a réussi avec un code actuel. Une erreur DB P2028 isolée a été journalisée pendant les contrôles parallèles ; le parcours final et l’inspection finale ont réussi. Aucun succès antérieur n’est supposé compenser un transfert ou un paiement réel : il n’y en avait aucun.

## Limites

Pas de réception partielle, modification/annulation de bon ou paiement fournisseur dans A3. Pas de test de charge, de prestataire, d’appareil mobile ou de production. Les scénarios de conflit/rejeu/isolement et de réponse perdue sont couverts par les tests précédents documentés, pas tous rejoués par clics dans cette recette. La coupure initiale montre le gel côté UI, pas une preuve complète de reprise après panne persistante. L’aspect général des modules et l’accessibilité exhaustive restent à A10/A11.
