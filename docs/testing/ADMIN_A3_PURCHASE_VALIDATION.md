# A3 — Vérification complémentaire des achats

18 octobre 2026. Périmètre Admin Flutter Web, contrats et backend conservés. Ce lot complète A3 ; il ne remplace pas la recette manuelle des écrans.

## Défaut corrigé

Après refus de création, le rechargement des référentiels pouvait conserver un fournisseur devenu inactif alors qu’il avait disparu des choix. Le DropdownButtonFormField recevait alors une valeur absente de ses items. Les références devenues invalides sont maintenant effacées et les champs de choix sont recréés à chaque chargement complet. Les quantités et coûts saisis sont conservés. La même remise à zéro s’applique à un ingrédient qui disparaît du référentiel.

Une création est également bloquée si le rechargement a échoué : les derniers choix en mémoire ne sont plus traités comme un référentiel disponible. Le bouton Recharger les choix permet de réessayer. Le changement de session/cuisine invalide le formulaire ; les champs demeurent figés après un résultat incertain. Les libellés longs des fournisseurs/ingrédients sont tronqués visuellement plutôt que de déborder du sélecteur.

## Vérifications effectuées

- `flutter test --no-pub test/purchase_order_form_test.dart test/purchase_order_validation_test.dart` : 9/9. Soumission normale, indisponibilité et perte de réponse après création ; une seule création confirmée. Sélection par vrais gestes de widgets dans les nouvelles validations : fournisseur inactif après refus, rechargement échoué puis réussi, contenu corrigé avec nouvelle intention seulement après refus définitif, invalidation session/cuisine, coûts décimaux et lignes dupliquées refusés, suppression d’une ligne puis soumission à 320 et 768 pixels, aucun overflow/exception observé dans ces scénarios.
- `flutter test --no-pub` : 110/110, aucun échec. Le double HTTP de mutations marque désormais les rejets 4xx comme FAILED, conformément au comportement serveur ; les erreurs 5xx restent incertaines.
- `flutter analyze --no-pub --no-fatal-infos` : zéro erreur/avertissement, une information préexistante operations_connection_test.dart:34.
- `node scripts/verify-flutter-admin.cjs` : test Live Flutter 1/1, vrai AdminApiClient contre NestJS/PostgreSQL/Redis et préflight CORS. Base temporaire aléatoire `miadounou_flutter_test_*`, migrée puis supprimée par le script existant ; aucun reset de développement. Création du fournisseur et de l’ingrédient synthétiques, création du bon par le registre de reprise, total serveur 600 XOF, quantité 0 avant réception puis 3, bon relu RECEIVED. Authentification MFA réelle avec compte éphémère synthétique. Aucun achat ou paiement fournisseur réel.

## Limites et suite

Les tests de widgets emploient un double HTTP explicite ; ils ne constituent pas une recette manuelle dans le navigateur. Le test Live confirme la compatibilité du vrai client et les effets serveur, sans cliquer dans un écran. Aucun utilisateur réel, prestataire, appareil mobile ni paiement réel impliqué. La recette manuelle navigateur par profil et réseau faible reste ouverte dans le plan ; ne pas déclarer A3 intégralement clôturé avant cette preuve.

Contrat métier : [bons d’achat et reprise](../api/ADMIN_PURCHASE_ORDERS.md). Aucun endpoint, schéma de données, événement ni dépendance modifié par ce complément.

Build final : flutter build web --no-pub --no-wasm-dry-run --no-web-resources-cdn réussi en 66,8 secondes, avertissement de police Cupertino préexistant. Le test Live utilise le dist backend existant ; aucun fichier source backend n’a été modifié ni recompilé dans ce complément.
