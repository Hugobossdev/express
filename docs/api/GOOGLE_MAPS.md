> Historique : Google Maps a été remplacé par Mapbox le 2026-10-14 à la demande du propriétaire. Utiliser [MAPBOX.md](MAPBOX.md) pour toute configuration actuelle. Les instructions Google ci-dessous ne sont plus applicables.

# Google Maps — Express / Core API

## Fonctionnalités et frontières

Express affiche Google Maps dans le choix d'adresse et le suivi. Recherche Places
(New) avec debounce, sessions UUID v4 et Place Details, géocodage inverse après
placement/déplacement du repère, position GPS ponctuelle sur action explicite,
persistance via les contrats Address existants, vérification de couverture,
marqueurs destination/livreur, polyligne routière, distance et durée estimées.
Les coordonnées du livreur proviennent exclusivement du suivi Core API existant,
après contrôle du propriétaire de commande, du consentement, du statut et d'une
fraîcheur maximale de cinq minutes. Aucun simulateur Google, GPS de fond ou
contournement des permissions. Les requêtes de suivi sont suspendues en arrière-plan.
Le prix XOF et les délais de préparation restent calculés par le commerce existant.
La durée Google est une estimation de trajet automobile, pas une promesse de livraison.
Dely conserve son endpoint GPS et Admin ses zones existantes ; aucune nouvelle
machine à états, aucun contrat concurrent, aucune migration de base.
La navigation guidée du livreur appartient au périmètre Dely et n'est pas ajoutée ici.

## Démarrage après remplissage des variables

À la demande du propriétaire, les clés sont laissées vides. Remplir uniquement :
- `backend/.env` : `GOOGLE_MAPS_SERVER_API_KEY` ; redémarrer l'API.
- `express/.env.maps` : clé SDK du/des supports visés ; `API_BASE_URL` si nécessaire.

Depuis Express, exécuter `./scripts/run-express.ps1 -Target web` (ou `android`/`ios`,
avec `-Device` si plusieurs appareils). Pour compiler : ajouter `-Build`.
Ce script prépare les clés natives/Web et le fichier Dart de configuration ; il
active automatiquement la carte si la clé du support choisi est renseignée.
Aucune clé secrète n'est affichée. Les fichiers locaux sont ignorés par Git.
Les builds iOS nécessitent macOS/Xcode. Les versions manuelles ci-dessous restent
possibles. Aucun compte Google n'a été modifié et aucun appel Google facturé n'a été
exécuté pendant l'implémentation.

## Configuration Google Cloud

Activer la facturation et les API dans le projet Google Cloud existant :
- Maps SDK for Android, Maps SDK for iOS et Maps JavaScript API pour les cartes.
- Places API (New), Geocoding API et Routes API pour le serveur.

Utiliser des clés distinctes et restreintes : Android par package
`com.miadounou.express` et empreintes SHA-1 de signature ; iOS par bundle réellement
configuré dans Xcode ; Web par domaines/referrers autorisés ; serveur par IP de
sortie et par API. La clé serveur ne doit jamais être placée dans Flutter.
Les clés SDK client sont présentes dans les applications distribuées : leurs
restrictions Google Cloud sont nécessaires. Configurer quotas et alertes Google.
Ne pas enregistrer de clés dans Git, les journaux ou les captures de test.

### Core API

Renseigner dans `backend/.env` (ou le gestionnaire de secrets de déploiement) :

```dotenv
GOOGLE_MAPS_SERVER_API_KEY=valeur_locale_non_committee
GOOGLE_MAPS_REGION_CODES=
MAPS_DELIVERY_AREAS=[]
```

`GOOGLE_MAPS_REGION_CODES` est optionnel : 1 à 15 codes pays ISO à deux lettres,
séparés par virgules. Aucun pays/ville de lancement n'est imposé.
Redémarrer/reconstruire l'API après configuration. Docker Compose transmet ces
variables au conteneur API. La configuration sans clé reste valide et les appels
Google renvoient explicitement HTTP 503.

### Zones GPS

Le modèle DeliveryZone existant n'a pas de polygone. Cette tranche ajoute une
configuration de cercles de couverture sans migration destructive :

```json
[{"zoneId":"UUID_REEL_DE_LA_ZONE","lat":0,"lng":0,"radiusMeters":5000}]
```

Remplacer les coordonnées et UUID par les périmètres opérationnels validés ; cet
exemple n'est pas un périmètre réel. Plusieurs cercles peuvent couvrir une zone.
Le serveur vérifie les zones desservies et les cuisines actives. Pour les zones
configurées, un point dans leur périmètre est obligatoire à la création/modification
d'adresse, au devis et à la création de commande, y compris depuis un client modifié.
Les zones sans cercle conservent leur comportement existant : leur couverture GPS
n'est pas certifiée. Sans configuration, le picker le signale et laisse confirmer
manuellement la zone. Configurer toutes les zones desservies avant de revendiquer
une validation géographique complète. Un éditeur Admin de polygones PostGIS reste
une évolution distincte.

### Express Android

Définir `GOOGLE_MAPS_ANDROID_API_KEY` dans l'environnement du processus de build.
Gradle injecte la clé dans le placeholder du manifeste. SDK minimum : Android 24.
Lancer avec `--dart-define=GOOGLE_MAPS_ENABLED=true` après configuration.
Les permissions coarse/fine sont demandées uniquement au clic sur « Utiliser ma
position actuelle ». Aucun ACCESS_BACKGROUND_LOCATION.

### Express iOS

Sur macOS, créer `express/ios/Flutter/Maps.local.xcconfig` (ignoré par Git) :

```text
GOOGLE_MAPS_IOS_API_KEY = valeur_locale_non_committee
```

Debug/Release incluent ce fichier optionnel ; AppDelegate initialise Google Maps
avec la valeur Info.plist. La cible iOS existante reste 15.1. Vérifier CocoaPods
et tester la permission WhenInUse sur appareil. Lancer/compilier avec
`--dart-define=GOOGLE_MAPS_ENABLED=true`. Aucun mode de localisation en arrière-plan.

### Express Web

Depuis PowerShell, définir `GOOGLE_MAPS_WEB_API_KEY` dans l'environnement puis :

```powershell
./scripts/configure-maps-web.ps1
flutter run -d chrome --web-port 8080 --dart-define=GOOGLE_MAPS_ENABLED=true --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

Le script génère `web/maps-config.js`, ignoré par Git. Il doit être généré aussi
dans la CI avant `flutter build web`. Le bootstrap attend le SDK JavaScript Google.
Sans clé ou sans activation Dart, la saisie d'adresse manuelle et le suivi textuel
restent disponibles. Le GPS Web nécessite HTTPS (localhost autorisé).
Ne pas déployer avec GOOGLE_MAPS_ENABLED=true si la clé SDK correspondante manque.

## API authentifiée

Toutes les routes ci-dessous sont réservées à CUSTOMER avec Bearer JWT.
Préfixe `/api/v1/client/maps`. Réponses dans l'enveloppe `{ data, meta }` existante.
En-tête `Cache-Control: no-store`. Quota Redis atomique : 40 demandes/minute/client,
HTTP 429 si dépassé, HTTP 503 si Redis indisponible. Timeout Google : six secondes.
Pas de cache durable des résultats Google, de journaux de clés ou de réponse
fournisseur brute. Respecter les politiques Google de confidentialité, attribution,
affichage et conservation ; publier les conditions et la politique de confidentialité
avant un lancement public. Les adresses enregistrées sont explicitement confirmées
par le client et restent soumises à la politique de conservation de l'application.

| GET | Paramètres | Réponse data |
| --- | --- | --- |
| `/autocomplete` | `input` 3–200 caractères, `sessionToken` UUID v4 | `suggestions: [{placeId,text}]` |
| `/place` | `placeId`, même `sessionToken` | `formattedAddress,lat,lng,city,district,placeId` |
| `/reverse` | `lat,lng` | adresse/point ; adresse vide si aucun résultat |
| `/coverage` | `lat,lng` | `configured,served,zones:[{id,name,city,deliveryFee,etaMinutes}]` |
| `/orders/:id/route` | UUID de commande appartenant au client | `available:false,reason` ou `distanceMeters,durationSeconds,encodedPolyline,computedAt,estimated:true,available:true` |

Les DTO sont exposés par le module Nest existant et Swagger de développement.
La route déduit origine/destination du serveur ; le client ne fournit pas de trajet
arbitraire. Consentement et disponibilité sont revérifiés après l'appel Google.
Pas d'itinéraire si le GPS est masqué, ancien, la commande clôturée ou la destination
absente. Le frontend efface le GPS si son actualisation échoue et la polyligne si
le calcul échoue. Les appels Google des tests sont des doubles explicites.

## Vérification et activation réelle

Commandes : `npm test` dans backend ; `flutter analyze --no-pub`,
`flutter test --no-pub`, `flutter build web --no-pub` dans Express.
Tester ensuite avec les clés configurées : recherche réelle, repère déplacé, refus
GPS, couverture en/hors zone, enregistrement et devis, suivi d'une vraie mission,
révocation du consentement, réseau coupé, fermeture et reprise de l'application.
Ne pas déclarer l'intégration active ou validée en production sans ces tests.

## Sources et dépendances

- https://developers.google.com/maps/flutter-package/config
- https://developers.google.com/maps/documentation/places/web-service/using-session-tokens
- https://developers.google.com/maps/documentation/places/web-service/policies
- https://developers.google.com/maps/documentation/routes/compute_route_directions
- https://pub.dev/packages/google_maps_flutter (BSD-3-Clause, publié par flutter.dev)
- https://pub.dev/packages/geolocator (MIT, Baseflow)

Le solveur conserve les versions compatibles avec Flutter 3.35/Dart 3.9 dans le
lockfile : google_maps_flutter 2.14.2, geolocator 14.0.2. Les plugins actuellement
plus récents ne sont pas forcés sur le SDK existant.

## Diagnostic InvalidKey

Google `InvalidKey` signifie que la valeur fournie comme clé ne semble pas correcte :
https://developers.google.com/maps/documentation/javascript/error-messages#invalid-key
Le loader refuse localement les valeurs manifestement mal formées avant tout appel
Google ; cette vérification de format ne certifie pas la validité côté Google Cloud.
Il distingue ensuite refus d'authentification (gm_authFailure), erreur réseau et timeout.
Le démarrage Flutter reste possible dans chaque cas, avec la saisie manuelle.

Remplacer seulement GOOGLE_MAPS_WEB_API_KEY dans express/.env.maps par la clé
API Web réelle du projet Google Cloud, puis relancer scripts/run-express.ps1 -Target web.
Ne pas utiliser l'identifiant du projet, une URL, un token OAuth ou la clé serveur.
Dans Google Cloud : activer Maps JavaScript API, vérifier la facturation et les
referrers de développement utilisés (par exemple http://localhost:8080/* et
http://127.0.0.1:8080/* si les deux sont utilisés).
Effectuer un redémarrage complet/rechargement du navigateur après régénération ;
un hot reload Dart seul ne recharge pas index.html ni les clés JavaScript.
Pour un site compilé, reconstruire avec -Build puis remplacer le build servi.

Test ciblé du bootstrap : node --test express/test/maps_loader.test.cjs depuis
la racine. Tests sans réseau, avec un SDK explicitement doublé.

## Corrections du 14 octobre 2026

- Une modification manuelle de la recherche invalide désormais le repère et la
  couverture confirmables ; un ancien résultat Places reçu en retard est ignoré.
- Le routage vérifie une identité interne mission/livreur avant et après Google.
  Le déplacement normal du même livreur conserve le trajet. Réaffectation,
  consentement retiré ou GPS indisponible invalident le résultat. Ces identifiants
  internes ne sont pas renvoyés par l'endpoint public de suivi.
- Les valeurs manifestement factices des quatre clés ont été remises à vide ;
  les vraies clés doivent toujours être fournies par le propriétaire.

### Renseigner les périmètres sans inventer les zones

Un fichier local `backend/maps-delivery-areas.local.json` a été préparé à partir
**des quatre zones desservies présentes dans la base locale**. Ses latitudes,
longitudes et rayons sont laissés à `null` jusqu'à validation opérationnelle.
Les noms existants peuvent provenir du seed de démonstration ; ce fichier ne
certifie pas la ville de lancement.

Renseigner `lat`, `lng` et `radiusMeters` (mètres) pour chaque zone, puis depuis backend :

```powershell
node scripts/configure-map-areas.cjs --check
node scripts/configure-map-areas.cjs
```

Le script refuse coordonnées nulles/invalides, zones inconnues/inactives et toute
zone desservie oubliée. Il ne modifie que MAPS_DELIVERY_AREAS dans .env et demande
ensuite une reconstruction/recréation du conteneur API pour charger l'environnement.
Pour régénérer un template dans un nouveau poste : option `--template` ; aucun
fichier existant n'est écrasé.

### Exécution locale de secours

La reconstruction Docker a rencontré des erreurs npm/réseau pendant cette tranche.
Le backend testé peut être exécuté nativement avec les mêmes PostgreSQL/Redis Docker :

```powershell
# Depuis backend, après compilation et arrêt de l'API Docker sur ce port :
./scripts/start-local-api.ps1 -Port 3000
# Pour arrêter cette instance uniquement :
./scripts/stop-local-api.ps1
```

Cette exécution est réservée au développement, liée à 127.0.0.1 et consignée dans
.tmp/local-api.json. Le script d'arrêt vérifie l'exécutable et l'heure de création
pour éviter d'arrêter un autre processus. Les logs locaux sont dans .tmp/local-api.*.log.
Ne pas démarrer l'API Docker et l'API native simultanément sur 3000. Après rétablissement
des téléchargements, arrêter le processus natif puis reconstruire/redémarrer l'image
Docker. Aucun volume PostgreSQL n'est remplacé par cette bascule.

Lancer/arrêter l’API native avec le même compte et les mêmes droits ; les contrôles
d’identité refusent un arrêt lorsque le processus ne peut pas être vérifié.
