# Référence de recette — lots 0, 1A et 2

Mise à jour : 17 octobre 2026. Cette procédure utilise les scripts existants ; elle ne certifie pas un lancement public.

## Prérequis et isolation

- Installer les dépendances verrouillées du backend et des applications ; utiliser la version Flutter du projet.
- Démarrer PostgreSQL/PostGIS local sur 5434 et Redis sur 6380 suivant la configuration Docker existante. Ne pas arrêter un worker partagé et ne pas réinitialiser la base de développement.
- Configurer les variables requises dans l’environnement backend ou son fichier local privé. Ne jamais copier des secrets dans les rapports.
- Le lanceur `backend/scripts/test-platform.cjs` refuse la production et impose les cibles locales attendues ; il crée/réutilise `miadounou_platform_test`, applique les migrations et utilise Redis DB 15. Les fixtures utilisent des identifiants uniques et sont nettoyées par la suite. Réserver cette DB Redis aux tests et exécuter les suites d’intégration en série.
- L’application HTTP écoute une adresse loopback avec port éphémère. Paiement mock signé, OTP de test et approbation livreur injectée sont des prérequis identifiés, pas des preuves prestataire ou de contrôle documentaire S3.

## Commandes

Dans `backend/` :

```powershell
npm run test:integration
```

Dans `express/` :

```powershell
flutter test --no-pub --concurrency=2
flutter test --no-pub --dart-define=USE_DEMO_DATA=true test/reviews_page_test.dart
flutter analyze --no-pub --no-fatal-infos
```

Le test des avis est exécuté une fois avec le mode réel par défaut et une fois en démonstration : aucun formulaire ni avis fictif en mode réel ; exemples et simulation explicitement identifiés en démo. Ne pas activer `USE_DEMO_DATA` pour la recette du commerce réel.

## Couverture et limites

Pour prolonger le parcours isolé avec les trois clients Flutter réels, utiliser `npm run test:flutter-order` depuis `backend/`. Voir [commande commune Flutter](SHARED_ORDER_FLUTTER.md) : vérification des repositories et décodeurs sur le même ordre livré, distincte de la recette visuelle. SDK et dépendances Flutter requis ; échec explicite si indisponibles.

L’intégration plateforme exerce HTTP, PostgreSQL et Redis : identité, scopes, prix/devis, création idempotente, webhook signé, production, affectation concurrente, retrait/remise avec preuves et réservation du solde de règlement. Consulter les noms des tests et résultats de chaque exécution, sans déduire de la réussite une couverture de toutes les variantes.

La CI backend fournit désormais Redis avec contrôle de santé et lance `npm run test:integration` après la suite standard. Sa réussite distante reste à constater après synchronisation ; la modification locale du workflow ne vaut pas exécution GitHub Actions.

La recette des interfaces reste distincte : publier une configuration Admin, la commander dans Express, préparer et affecter dans Admin, accepter/retirer/livrer dans Dely, puis relire les mêmes identifiants et écritures. Faire ce parcours avec comptes synthétiques et API de staging configurée. Les tests HTTP n’interagissent pas avec les trois interfaces Flutter.

La reprise persistante Express possède désormais des tests de stockage simulé conservé entre instances, d’isolation compte/API, de purge à la déconnexion, de réponse tardive et de panneau responsive avec confirmation. L’intégration plateforme ajoute une course réelle entre création et clôture du devis. La fermeture physique d’une app Android/iOS reste à recetter ; les préférences ne constituent pas une garantie de synchronisation disque ou de verrouillage entre processus.

Restent à vérifier séparément : fermeture physique du client pendant un paiement incertain (lot 1B), SMS/e-mail réels, paiement/remboursement CinetPay, S3 privé, Mapbox, FCM et permissions sur Android/iOS. KDS par élément et paiement effectif des règlements restent les lots suivants, même si leurs précurseurs HTTP passent.

## Correction d’avis livrée au lot 1A

`express/lib/features/support/support_pages.dart` n’affiche plus de faux succès ni d’avis de démonstration comme vérifiés en mode réel. Le mode démo utilise « Simuler un avis » et annonce « avis simulé, non publié ». La publication persistante demeure indisponible jusqu’à adoption du contrat d’évaluation. Aucun endpoint, modèle concurrent ou dépendance ajouté.

Résultats exécutés : voir la dernière entrée datée de `docs/PROJECT_STATE.md` ; ne pas reprendre un résultat ancien comme une exécution nouvelle.
