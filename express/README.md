# miadounou

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# MIADOUNOU EXPRESS

## Isolation des comptes — 20 octobre 2026

La déconnexion efface immédiatement les identifiants actifs et les états privés
des contrôleurs (panier/devis, commandes/suivi, assistance, favoris,
notifications/fidélité, groupes, planifications et abonnements). Les réponses
de l'ancienne session sont écartées. La révocation distante et le retrait du
terminal push utilisent une copie temporaire de l'ancienne session, sans
modifier une nouvelle connexion.

Une connexion charge le panier enregistré sur le serveur. Le panier invité
n'est pas fusionné automatiquement ; cette politique est affichée sur l'écran
de connexion. Une erreur de chargement bloque les modifications du panier et
propose une nouvelle tentative. La session elle-même reste en mémoire :
ce lot n'ajoute pas de stockage durable des jetons.

Preuves et limites : [correction de l'isolation](../docs/testing/EXPRESS_ACCOUNT_ISOLATION_2026-10-20.md).

### Avis clients — état actuel

En mode réel, la page Avis affiche une indisponibilité explicite : aucun avis
n’est publié et aucun exemple fictif n’est présenté comme vérifié. Le contrat
serveur de publication reste à implémenter. Avec `USE_DEMO_DATA=true`, les
exemples et le bouton de simulation sont clairement identifiés comme démonstration.

## Connexion au backend

Le catalogue utilise désormais l’API NestJS par défaut. Démarrer le backend puis
lancer l’application Flutter Web avec une origine autorisée par `CORS_ALLOWED_ORIGINS` :

```bash
flutter pub get
flutter run -d chrome --web-port 3001 --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

Le mode démonstration reste disponible explicitement pour les écrans dont les
endpoints backend ne sont pas encore implémentés :

```bash
flutter run -d chrome --web-port 3001 --dart-define=USE_DEMO_DATA=true
```

Les endpoints réels déjà raccordés sont le catalogue public, la demande et la
vérification OTP, le renouvellement de session, les zones/adresses client, le
panier serveur, les devis checkout, le support, la lecture des commandes, les
favoris, les notifications, le compte fidélité, les écritures et les coupons
personnels. Le client ajoute automatiquement le bearer token et rejoue une fois
la requête après renouvellement du refresh token.

La création de commande utilise le devis serveur et le paiement ouvre le lien
HTTPS fourni par le Core API via CinetPay. La disponibilité réelle dépend de la
configuration du prestataire côté serveur ; aucun paiement réel n’a été validé
dans le lot du 15 octobre. Express ne collecte aucune coordonnée bancaire lorsque
`USE_DEMO_DATA=false`. Les reprises d’un même devis réutilisent leurs clés
d’idempotence. Le parcours réel mémorise maintenant les identifiants et clés de
la tentative, liés au compte et à l’API, avant l’envoi ; aucun prix, adresse ou
token n’est stocké dans ces préférences. Après arrêt et reconnexion, les panneaux
Paiement/Mes commandes proposent une reprise explicite ou une vérification avec
clôture serveur du devis inutilisé. L’affichage ne déclenche aucune commande.
Une déconnexion purge la reprise du compte courant uniquement sur cette API.
Les préférences ne garantissent pas une écriture disque après une coupure brutale :
l’historique serveur reste la référence si le contexte local est perdu.
Voir [la reprise checkout](../docs/api/CHECKOUT_RECOVERY.md). Le
parrainage reste indisponible tant que son contrat opérationnel n’est pas fourni.

La page Confidentialité propose un export JSON à consulter/copier (profil,
adresses, commandes, favoris, fidélité, assistance, planifications, abonnements).
La lecture paginée n’est pas un instantané global et n’inclut pas les secrets
d’authentification ni les données opérationnelles des autres personnes.
La suppression est une **demande suivie par ticket**, après confirmation explicite.
Le compte reste actif pendant son traitement ; aucune anonymisation automatique
ni suppression des écritures financières n’est exécutée par cette action.
Ces parcours exigent la nouvelle version du Core API décrite dans
[le contrat confidentialité](../docs/api/PRIVACY.md).

Depuis l’historique et le détail, une commande en attente permet de reprendre
le paiement via `POST /payment-intents`. L’annulation utilise
`POST /orders/:id/cancel` avec confirmation et clé d’idempotence ; le serveur
vérifie les états de préparation/livraison et pilote le remboursement séparément.
Le détail charge aussi la commande lors d’une ouverture directe par son lien.

Les préférences de promotions et fidélité utilisent `GET/PATCH /me` et les clés
`promotions` / `loyalty` de `notificationPreferences`. Les autres clés chargées
sont conservées lors de la sauvegarde. Les notifications transactionnelles restent
actives selon les règles serveur. Les canaux de notification SMS/e-mail restent
désactivés dans l’interface réelle ; les OTP sont un service distinct.

## Cartographie Mapbox (2026-10-14)

Configuration et limites : [Guide Mapbox](../docs/api/MAPBOX.md).
Renseigner `MAPBOX_PUBLIC_TOKEN` dans `.env.maps` et `MAPBOX_SERVER_TOKEN`
dans `../backend/.env`, puis relancer l'API et `./scripts/run-express.ps1 -Target web`.
Les jetons sont volontairement vides. Android et iOS utilisent les mêmes Dart defines.
Le mode démonstration ne fabrique aucun résultat Mapbox.

## Version Flutter

Flutter **3.47.7 stable**, Dart **3.13.5**, commun aux trois projets.
Version fixée dans `.fvmrc` ; voir [la configuration commune](../docs/FLUTTER_TOOLCHAIN.md).
