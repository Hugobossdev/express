# Cartographie Google Maps — Miadounou

Décision du propriétaire du 2026-11-15 : retirer Mapbox et revenir à Google Maps. Les routes Core API, les contrats clients, les contrôles de zones et de confidentialité sont inchangés. Aucune migration de base de données.

## Choix et portée

Express affiche les tuiles raster de **Map Tiles API** (2D, `roadmap`) avec `flutter_map` et `latlong2`, sur Android/iOS/Web, sans SDK natif ni script Google JavaScript : aucune clé dans `AndroidManifest.xml`, `AppDelegate` ou `index.html`. Ce n'est pas le SDK Google Maps natif : pas de 3D, de Street View ni de navigation guidée.

Le backend utilise :

| Besoin | API Google | Variable d'URL |
| --- | --- | --- |
| Autocomplétion, détail d'un lieu | Places API (New) | `GOOGLE_PLACES_API_BASE_URL` |
| Géocodage inverse | Geocoding API | `GOOGLE_MAPS_API_BASE_URL` |
| Trajet, distance, durée | Routes API (`computeRoutes`) | `GOOGLE_ROUTES_API_BASE_URL` |

## Configuration Google Cloud

Activer la facturation puis ces API dans le projet Google Cloud : Map Tiles API, Places API (New), Geocoding API, Routes API. Maps Static API n'est plus utilisée depuis le 2026-11-15. Créer deux clés distinctes :

- **clé serveur** (`GOOGLE_MAPS_SERVER_API_KEY`) : limitée aux trois API serveur (Places, Geocoding, Routes) et, si possible, aux adresses IP de sortie de l'API. Elle ne quitte jamais Core API et n'apparaît dans aucune erreur ;
- **clé de tuiles** (`GOOGLE_MAPS_API_KEY`, la même dans Express, Dely et Admin) : limitée à Map Tiles API. Ne pas ajouter de restriction « applications Android/iOS » : Express appelle Google en HTTP direct, sans les en-têtes que ces restrictions exigent, et la carte serait refusée. Pour le Web, une clé distincte restreinte par domaine (référent HTTP) est possible. Elle est présente dans l'application distribuée : ne jamais y mettre la clé serveur.

Configurer quotas et alertes de facturation. Ne pas enregistrer de clé dans Git, les journaux ou les captures.

## Variables locales

`express/.env`, et les trois premières lignes dans `dely/.env` et `admin/.env` (ignorés par Git) :

```dotenv
GOOGLE_MAPS_API_KEY=
GOOGLE_MAPS_TILES_BASE_URL=https://tile.googleapis.com
GOOGLE_MAPS_REGION=CI
GOOGLE_MAPS_ATTRIBUTION_URL=https://www.google.com/intl/fr/help/terms_maps/
```

`backend/.env` (ignoré par Git) :

```dotenv
GOOGLE_MAPS_SERVER_API_KEY=
GOOGLE_MAPS_REGION_CODES=
GOOGLE_MAPS_TRAVEL_MODE=DRIVE
GOOGLE_MAPS_API_BASE_URL=https://maps.googleapis.com
GOOGLE_PLACES_API_BASE_URL=https://places.googleapis.com
GOOGLE_ROUTES_API_BASE_URL=https://routes.googleapis.com
MAPS_DELIVERY_AREAS=
MAPS_DELIVERY_AREAS_FILE=
```

Sans clé, la carte et les appels fournisseur sont désactivés (503 côté API) ; les adresses manuelles restent disponibles. Dès que la clé serveur est renseignée, les trois URL sont obligatoires. `GOOGLE_MAPS_REGION_CODES` limite l'autocomplétion (1 à 15 codes ISO alpha-2 séparés par des virgules) ; vide signifie aucune limitation. `GOOGLE_MAPS_TRAVEL_MODE` : `DRIVE` (défaut), `TWO_WHEELER`, `BICYCLE` ou `WALK`. `GOOGLE_MAPS_REGION` (deux lettres majuscules) règle les libellés des tuiles.

Sur Render, les mêmes variables sont déclarées dans `backend/render.yaml` ; `GOOGLE_MAPS_SERVER_API_KEY` se saisit dans le tableau de bord.

Après remplissage, redémarrer l'API puis relancer/recompiler Express avec `--dart-define-from-file=.env` (ou `./express/scripts/run-express.ps1 -Target web|android|ios`). Un changement de Dart defines exige une recompilation.

## Géocodage, sessions et facturation

L'autocomplétion appelle Places `places:autocomplete` après trois caractères et 400 ms de délai, avec le `sessionToken` UUID v4 du client. La sélection appelle Place Details avec le même jeton, ce qui clôt la session de facturation ; Express en génère ensuite un nouveau. Le géocodage inverse utilise Geocoding API. Les suggestions restent en mémoire, sans cache persistant. Les coordonnées du repère choisi sont celles de l'utilisateur, même si l'adresse renvoyée est voisine. Sans adresse trouvée, compléter le formulaire manuellement.

Geocoding API signale un refus (clé invalide, quota) par un HTTP 200 avec un `status` : le backend le traite comme une erreur fournisseur (502), jamais comme une adresse vide.

## Tuiles, session et attribution

Express crée une session de tuiles (`POST /v1/createSession`, valable environ deux semaines) à la première carte et la réutilise ; « Réessayer » en crée une nouvelle. La mention « Google Maps » et le copyright du cadrage affiché (`/tile/v1/viewport`) sont visibles sur la carte, comme l'exigent les règles : https://developers.google.com/maps/documentation/tile/policies. Dely et Admin affichent leurs cartes avec le même mécanisme (`lib/core/maps/google_tile_map.dart`, copie identique dans les deux applications).

## Contrats et protections

Routes existantes `/api/v1/client/maps` conservées : GET `/autocomplete`, `/place`, `/reverse`, `/coverage`, `/orders/:id/route`. Authentification CUSTOMER, ownership commande, quota Redis 40/min/utilisateur, erreurs fournisseur neutralisées, timeout 6 s, redirections interdites et `Cache-Control: no-store`.

Le client ne choisit pas les coordonnées du livreur ni de la destination pour calculer le trajet : celles-ci proviennent du backend. GPS du livreur seulement avec mission active, profil approuvé, consentement et position récente (5 min). Vérification de mission/livreur après retour fournisseur : une réaffectation ou un retrait du consentement invalide la réponse. Un déplacement du même livreur reste autorisé. Distance/ETA indiquées comme estimations ; aucun suivi GPS simulé.

Le GPS client est demandé uniquement par le bouton dédié. Suivi des statuts/GPS par polling serveur existant, pause en arrière-plan ; itinéraire au plus une fois/minute automatiquement. Le pin est sélectionnable au toucher et déplaçable ; la recherche invalide immédiatement une sélection antérieure. Erreurs réseau/tuiles permettent une relance ; sans clé la carte reste désactivée et les adresses manuelles disponibles.

Les périmètres acceptent les cercles historiques dans `MAPS_DELIVERY_AREAS` et
les polygones GeoJSON via `MAPS_DELIVERY_AREAS_FILE`. Le chemin est relatif au
répertoire de démarrage de l’API (`backend/` localement, `/app` dans Docker).
Le fichier est une `FeatureCollection`, avec `properties.zoneIds` (UUID des zones)
et une géométrie `Polygon` ou `MultiPolygon`, en longitude/latitude WGS84.
Le backend refuse les anneaux ouverts, auto-intersections, trous invalides,
coordonnées hors limites et fichiers introuvables. Les contours extérieurs sont
inclus ; les trous et leurs contours sont exclus. Plusieurs polygones peuvent
couvrir une même zone ; la réponse de couverture déduplique ses identifiants.

Configuration locale du 30 octobre 2026 : `data/perimetres-livraison.geojson`,
12 polygones OpenStreetMap rattachés à 15 zones (communes Plateau, Treichville,
Adjamé, Cocody, Marcory, Deux-Plateaux et secteurs Riviera 1/2/3/4/6/Bonoumin).
Les secteurs de Riviera sont confirmés par le propriétaire. Sources OSM, date
de l’extraction et licence ODbL sont incluses dans les données ; ce ne sont pas
des limites officiellement certifiées. Les tracés ne sont ni simplifiés ni élargis.

Depuis `backend/`, après compilation :

```bash
node scripts/configure-delivery-perimeters.cjs          # vérification sans écriture
node scripts/configure-delivery-perimeters.cjs --apply  # configure le fichier local
```

Le script vérifie les rattachements en base et ne modifie que la référence au
fichier dans `.env`. Il conserve les cercles déjà configurés et refuse un conflit
sur une zone ciblée. Le chargement GeoJSON est mis en cache, invalidé lors d’une
modification du fichier ; un changement de variable demande un redémarrage de
l’API. Docker transmet la variable et embarque ce seul GeoJSON depuis `data/`.

**Couverture partielle** : 13 zones (Cocody Saint-Jean et les quartiers
Millionnaire, Habitat et Assabou de Yamoussoukro) restent sans périmètre faute de
limites vérifiables ; détail dans `data/perimetres-livraison-etat.json`.
Elles conservent le fonctionnement manuel antérieur et ne sont pas validées
géographiquement. Les huit cuisines ont été activées sur demande explicite le
30 octobre 2026 ; leurs 28 zones sont exposées par l’API. Aucun contour n’est encore dessiné dans l’interface mobile ;
le fichier `data/perimetres-livraison-apercu.svg` fournit un aperçu séparé.
Prix, activation des cuisines et disponibilité des zones restent contrôlés
indépendamment côté backend.

## Routes ajoutées le 2026-11-15

- `GET /client/maps/areas` (CUSTOMER) : `{ areas, zonesWithoutArea }`. Chaque élément de `areas` porte `zoneIds`, `names` et soit `geometry` (GeoJSON `Polygon`/`MultiPolygon`, longitude puis latitude), soit `lat`/`lng`/`radiusMeters`. Une géométrie partagée par plusieurs zones n'est envoyée qu'une fois. `zonesWithoutArea` compte les zones desservies sans périmètre : elles restent commandables mais ne peuvent pas être dessinées. Les tracés viennent d'OpenStreetMap (ODbL) : afficher « © contributeurs OpenStreetMap ».
- `GET /driver/deliveries/:id/route?lat=&lng=` (DRIVER, propriétaire de la livraison) : trajet depuis la position du téléphone vers la cuisine (`ASSIGNED`, `TO_PICKUP`, `AT_PICKUP`, `RETURN_REQUIRED`) ou vers le client (`PICKED_UP`, `TO_DROPOFF`, `ARRIVED`). Réponse `{ available: true, target: "KITCHEN"|"CUSTOMER", distanceMeters, durationSeconds, encodedPolyline, computedAt, estimated }` ou `{ available: false, reason: "NOT_ACTIVE"|"DESTINATION_UNAVAILABLE"|"NO_ROUTE", target? }`. Aucun appel Google sans destination ; quota commun 40/min.
- `GET /driver/deliveries/:id` renvoie désormais `kitchen.latitude` et `kitchen.longitude` (null si la cuisine n'a pas de repère).
- `GET /admin/dispatch/jobs/:id/map` (image Maps Static) est supprimée : la fiche livraison de l'Admin dessine le point renvoyé par `jobs/:id/tracking` sur les tuiles.
- `GET /admin/dispatch/map?kitchenId=` (ADMIN/STAFF, `dispatch.read`, périmètre cuisine) : `{ computedAt, kitchens: [{ id, name, lat, lng }], deliveries: [{ id, orderId, kitchenId, status, destination: { lat, lng } | null, driver: { lat, lng, recordedAt } | null }] }`, 200 livraisons non terminées au plus. `driver` n'est présent que pour le livreur actuel, actif, approuvé, consentant, avec un point de moins de 90 s ; mêmes règles que `jobs/:id/tracking`. Aucun appel Google.

## Limites de validation

Les tests fournisseur utilisent des doubles explicitement identifiés, sans appel facturable. Aucun appel Google réel n'a été exécuté : clés, restrictions, facturation, précision locale des adresses, rendu Android/iOS/Web et parcours complet sur appareil restent à valider après configuration.

L'API locale utilise actuellement les scripts `backend/scripts/start-local-api.ps1` et `stop-local-api.ps1` sur 127.0.0.1:3000, avec PostgreSQL/Redis Docker existants. Le build Docker précédent échouait sur les téléchargements npm ; cette limitation d'infrastructure n'est pas résolue par la migration Maps.


## Suivi temps réel (2026-10-28)

L’écran de suivi Express se connecte en Socket.IO avec le token de session, à l’origine de `API_BASE_URL`. Le reverse proxy doit transmettre `/socket.io/` et autoriser les connexions WebSocket ; l’origine Web doit être autorisée dans `CORS_ALLOWED_ORIGINS`. Les événements ne transportent pas de coordonnées : Express recharge les endpoints REST autorisés. Le token est renouvelé via le client HTTP existant ; le socket est recréé avec les nouvelles informations de session.

Une position GPS acceptée déclenche directement une invalidation Redis. Les autres événements métier sont projetés par le worker (`npm run start:worker`, depuis backend après compilation et configuration). Le rafraîchissement REST toutes les dix secondes assure le repli lorsqu’un événement est perdu ou le worker indisponible. Reconnexion, retour au premier plan et changement de commande rechargent l’état courant.

La cartographie conserve les contrôles de fraîcheur, de consentement, d’affectation et de phase de livraison. Les clés Google Maps vides empêchent l’affichage des tuiles et les appels d’itinéraire réels ; ne pas confondre connexion temps réel et configuration du fournisseur de cartes. Après modification du .env Express, reconstruire l’application avec `--dart-define-from-file=.env`.
