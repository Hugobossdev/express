# Cartographie Mapbox — Miadounou Express

Décision du propriétaire du 2026-10-14 : remplacer Google Maps. Le backend Core API, les contrats clients, les contrôles de zones et de confidentialité sont conservés. Aucune migration de base de données.

## Choix et portée

Express affiche les tuiles raster Mapbox avec `flutter_map` 8.3.2 (BSD-3-Clause), `latlong2` et `flutter_svg` (MIT). Cette solution fonctionne sur Android/iOS/Web. Initialement retenue avec Flutter 3.35.5/Dart 3.9.2, elle reste en place après la mise à jour commune Flutter 3.47.7/Dart 3.13.5 du 2026-10-14. Ce n'est pas le SDK vectoriel officiel Mapbox : pas de promesse de 3D, de téléchargement hors ligne ou de navigation vocale intégrée. Le minimum Flutter 3.38.1/Dart 3.10 du SDK officiel v3 est désormais dépassé ; son adoption serait un lot distinct de la mise à jour du SDK : https://docs.mapbox.com/flutter/maps/guides/migrate-to-v3/.

Le backend utilise Geocoding v6 (adresses) et Directions v5 (trajets). Search Box n'est pas choisi, sa couverture annoncée étant États-Unis/Canada/Europe : https://docs.mapbox.com/api/search/search-box/. La qualité des adresses dans la zone réelle de lancement reste à vérifier. Aucune recherche POI n'est promise.

## Variables locales

`express/.env` (ignoré par Git) :

```dotenv
MAPBOX_PUBLIC_TOKEN=
MAPBOX_STYLE=mapbox/streets-v12
MAPBOX_API_BASE_URL=https://api.mapbox.com
MAPBOX_ATTRIBUTION_URL=https://www.mapbox.com/about/maps/
OPENSTREETMAP_ATTRIBUTION_URL=https://www.openstreetmap.org/copyright
EXTERNAL_MAPS_SEARCH_URL=https://www.google.com/maps/search/
API_BASE_URL=http://localhost:3000/api/v1
```

`backend/.env` (ignoré par Git) :

```dotenv
MAPBOX_SERVER_TOKEN=
MAPBOX_COUNTRY_CODES=
MAPBOX_DIRECTIONS_PROFILE=driving
MAPS_DELIVERY_AREAS=
```

Les deux jetons sont volontairement vides. Express accepte uniquement un jeton public `pk.` ; ne jamais y placer un secret `sk.`. Le jeton serveur reste dans Core API, n'est jamais envoyé à Express ni affiché dans les erreurs. Utiliser un jeton dédié avec les permissions minimales nécessaires, et des restrictions adaptées à chaque environnement selon Mapbox. Une restriction d'URL Web n'est pas une restriction native Android/iOS.

`MAPBOX_COUNTRY_CODES` peut limiter la recherche (codes ISO alpha-2 séparés par virgules) ; vide signifie aucune limitation inventée. Profil Directions : `driving`, `driving-traffic`, `cycling` ou `walking` ; défaut `driving`. Les coordonnées envoyées à Directions sont longitude,latitude.

Après remplissage, redémarrer l'API puis :

```powershell
./express/scripts/run-express.ps1 -Target web
./express/scripts/run-express.ps1 -Target android -Device <identifiant>
./express/scripts/run-express.ps1 -Target ios -Build
```

La compilation iOS nécessite macOS/Xcode. `-ConfigureOnly` prépare uniquement la configuration publique Firebase depuis `.env` (Python 3 requis) ; `-Build` compile la cible. Un changement de Dart defines nécessite une relance/recompilation Flutter. `configure-maps-web.ps1` reste un alias de compatibilité. Aucun script Google JavaScript n'est chargé.

## Géocodage et stockage

L'autocomplétion appelle Geocoding v6 avec `permanent=false`, après trois caractères et 400 ms de délai. La sélection (`q=mapbox_id`) et le géocodage inverse utilisent `permanent=true` afin de permettre l'enregistrement des adresses. Vérifier l'éligibilité du compte (carte valide/contrat entreprise), les tarifs et les conditions avant activation : https://docs.mapbox.com/api/search/geocoding/. Le serveur ne rétrograde jamais une demande permanente en résultat temporaire destiné à être enregistré.

Geocoding v6 facture par requête. Le champ UUID `sessionToken` reste dans le contrat Core API pour compatibilité/corrélation ; il ne crée pas une session de facturation Mapbox. Les suggestions restent en mémoire, sans cache persistant. Les coordonnées du repère choisi sont celles de l'utilisateur, même si l'adresse renvoyée est voisine. Sans adresse trouvée, compléter le formulaire manuellement.

## Contrats et protections

Routes existantes `/api/v1/client/maps` conservées : GET `/autocomplete`, `/place`, `/reverse`, `/coverage`, `/orders/:id/route`. Authentification CUSTOMER, ownership commande, quota Redis 40/min/utilisateur, erreurs fournisseur neutralisées, timeout 6 s, redirections interdites et `Cache-Control: no-store`.

Le client ne choisit pas les coordonnées du livreur ni de la destination pour calculer le trajet : celles-ci proviennent du backend. GPS du livreur seulement avec mission active, profil approuvé, consentement et position récente (5 min). Vérification de mission/livreur après retour fournisseur : une réaffectation ou un retrait du consentement invalide la réponse. Un déplacement du même livreur reste autorisé. Distance/ETA indiquées comme estimations ; aucun suivi GPS simulé.

Le GPS client est demandé uniquement par le bouton dédié. Suivi des statuts/GPS par polling serveur existant, pause en arrière-plan ; itinéraire au plus une fois/minute automatiquement. Le pin est sélectionnable au toucher et déplaçable ; la recherche invalide immédiatement une sélection antérieure. Erreurs réseau/tuiles permettent une relance ; sans jeton la carte reste désactivée et les adresses manuelles disponibles.

Les périmètres `MAPS_DELIVERY_AREAS` restent à renseigner avec de vraies coordonnées. `backend/maps-delivery-areas.local.json` contient le modèle des zones existantes, sans inventer leurs centres/rayons. `node backend/scripts/configure-map-areas.cjs --check` vérifie le modèle ; le script sans option applique uniquement des périmètres valides. Prix, cuisines et zones desservies restent validés côté backend.

## Attribution et limites de validation

Le composant affiche le wordmark officiel Mapbox et les liens © Mapbox / © OpenStreetMap. Source du logo dans `express/assets/maps/NOTICE.md` ; règles : https://docs.mapbox.com/help/dive-deeper/attribution/. Tuiles/styles : https://docs.mapbox.com/api/maps/static-tiles/. Directions : https://docs.mapbox.com/api/navigation/directions/.

Les tests fournisseur utilisent des doubles explicitement identifiés, sans appel facturable. Les tests réels Mapbox, précision locale des adresses, restrictions des jetons, facturation permanente, rendu natif Android/iOS et parcours complet sur appareil restent à effectuer après configuration.

L'API locale utilise actuellement les scripts `backend/scripts/start-local-api.ps1` et `stop-local-api.ps1` sur 127.0.0.1:3000, avec PostgreSQL/Redis Docker existants. Le build Docker précédent échouait sur les téléchargements npm ; cette limitation d'infrastructure n'est pas résolue par la migration Maps.


## Suivi temps réel (2026-10-28)

L’écran de suivi Express se connecte en Socket.IO avec le token de session, à l’origine de `API_BASE_URL`. Le reverse proxy doit transmettre `/socket.io/` et autoriser les connexions WebSocket ; l’origine Web doit être autorisée dans `CORS_ALLOWED_ORIGINS`. Les événements ne transportent pas de coordonnées : Express recharge les endpoints REST autorisés. Le token est renouvelé via le client HTTP existant ; le socket est recréé avec les nouvelles informations de session.

Une position GPS acceptée déclenche directement une invalidation Redis. Les autres événements métier sont projetés par le worker (`npm run start:worker`, depuis backend après compilation et configuration). Le rafraîchissement REST toutes les dix secondes assure le repli lorsqu’un événement est perdu ou le worker indisponible. Reconnexion, retour au premier plan et changement de commande rechargent l’état courant.

La cartographie conserve les contrôles de fraîcheur, de consentement, d’affectation et de phase de livraison. Les clés Mapbox vides empêchent l’affichage des tuiles et les appels d’itinéraire réels ; ne pas confondre connexion temps réel et configuration du fournisseur de cartes. Après modification du .env Express, reconstruire l’application avec `--dart-define-from-file=.env`.
