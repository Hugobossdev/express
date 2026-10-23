# A1 — Consultation privée des justificatifs livreurs

18 octobre 2026. Interface Flutter Web Admin, Core API inchangée.

Dans Livreurs, ouvrir le détail du dossier. La section Justificatifs privés permet de préparer un accès puis d’ouvrir le fichier par un second clic explicite. La route existante GET /api/v1/admin/drivers/:driverId/documents/:fileId/download-url exige ADMIN et drivers.write ; le fichier doit être lié au dossier, appartenir au livreur et être vérifié. Aucun document rendu public.

Le lien signé reste uniquement en mémoire du composant et expire au plus tard 120 secondes après le début de la requête ; le temps réseau n’étend pas sa durée. L’ouverture revérifie expiration, session et permission. La déconnexion, le changement de cuisine, l’arrière-plan et la fermeture du composant effacent les liens. Une réponse en retard après invalidation est ignorée. Aucune URL signée affichée, journalisée ou stockée dans les préférences. HTTPS requis, sauf HTTP loopback de développement. Le navigateur ouvre avec noopener/noreferrer ; aucune nouvelle dépendance.

Le second clic évite d’ouvrir une fenêtre après une opération asynchrone. L’interface ne peut pas confirmer un téléchargement réussi après transfert au navigateur ; stockage indisponible, expiration et blocage de fenêtre restent à recetter. Une URL déjà remise au navigateur reste utilisable jusqu’à son expiration serveur : l’effacement local ne la révoque pas et ne supprime pas les fichiers téléchargés. Approbation/rejet existants conservés ; aucun examen automatique des pièces, nouvelle obligation métier ou statut concurrent ajouté.

## Preuves

- Build backend frais réussi ; tests admin-dispatch : 3/3 dont droits reviewer, liaison dossier/propriétaire/fichier vérifié et signature 120 secondes.
- Tests Flutter A1 finaux : 8/8 ; route et auth, rôle lecture seule sans requête, refus de liens dangereux, expiration du modèle, ouverture explicite, invalidation session et retry après 404. Réponses HTTP simulées, pas de stockage réel.
- Suite Admin complète : 100/100 avant l’ajout du dernier test unitaire d’expiration ; celui-ci figure dans les 8/8 ciblés finaux. Analyse finale : zéro erreur/avertissement, une information préexistante operations_connection_test.dart:34.
- Build Web réussi ; avertissement sur la police Cupertino absente à examiner dans A10.
- A2 : npm run test:flutter-order final 17/17 et trois clients Flutter 1/1 chacun ; base miadounou_platform_test, Redis /15, 12 migrations sans migration en attente. Run e7c248ef-2ccc-41aa-9c31-74cb0be525a0. Paiement mock, approbation livreur préparée comme fixture. Premier lancement restreint : 15 succès et échec du sous-test Flutter ainsi que du parent par accès SDK refusé ; relance autorisée verte.
- Tentative navigateur : titre du build accessible mais rendu blanc dans le navigateur intégré, sans erreur dans les logs disponibles ; recette visuelle non validée. Diagnostic par build avec ressources locales en cours, aucune cause certaine annoncée.

## Recette restante

Avec des pièces synthétiques dans le stockage de test : ouvrir chaque type de pièce ; vérifier contenu attendu ; attendre expiration, renouveler ; simuler stockage indisponible, fichier non vérifié/absent, rôle refusé ; changer session/cuisine pendant requête ; vérifier fenêtre bloquée et comportement arrière-plan. Ne pas utiliser de pièces personnelles réelles pour cette recette. Puis poursuivre A2 dans les écrans KDS/dispatch par rôle avant clôture ; A3 création achats reste suivant.

Complément navigateur : le rebuild `flutter build web --no-pub --no-wasm-dry-run --no-web-resources-cdn` réussit et, après rechargement, l’écran de connexion Admin est effectivement visible. Les logs du premier chargement signalent le refus de récupération de CanvasKit depuis www.gstatic.com et de Roboto depuis fonts.gstatic.com. Les ressources Flutter locales permettent le démarrage dans cet environnement ; aucune connexion ni lecture de pièce réelle effectuée. Cette commande ne garantit pas l’absence de toute ressource externe dans tous les écrans. Le serveur HTTP local temporaire a été arrêté après vérification.
