# Audit cartographie Express / Core API — 2026-10-14

## Mise à jour après corrections du 14 octobre 2026

- API locale 3000 corrigée : cinq routes Maps exposées ; GET sans JWT retourne 401,
  pas 404. Exécution native temporaire sur 127.0.0.1, API Docker ancienne arrêtée.
- Défauts A/B corrigés, avec test widget de sélection périmée et tests de mouvement/
  réaffectation ; identifiants internes non exposés dans le suivi public.
- Clés factices remises à vide ; activation Google toujours en attente de vraies clés.
- Modèle des quatre zones existantes généré, coordonnées/rayons laissés nulls ;
  activation de couverture toujours en attente des périmètres du propriétaire.

Le constat ci-dessous décrit l'audit avant correction. Le journal PROJECT_STATE.md
consigne les résultats finaux du lot correctif.

## Conclusion

Le socle Maps est implémenté dans le code, mais toutes les fonctionnalités ne
peuvent pas être déclarées opérationnelles. L'activation réelle, l'exposition de
l'API locale et deux comportements du parcours nécessitent encore une correction
ou une validation. Aucun code métier, aucune clé et aucun conteneur n'ont été
modifiés pendant cet audit. Les requêtes réseau de contrôle visaient uniquement
l'API locale ; aucun appel Google facturé n'a été exécuté.

## Couverture inspectée

| Fonctionnalité | Code présent | État / preuve |
| --- | --- | --- |
| SDK Google Maps Web/Android/iOS | Oui | loader JS, Gradle/manifeste, AppDelegate/Info.plist/xcconfig ; validation mobile réelle absente |
| Recherche Places New + sessions UUID | Oui | endpoints autocomplete/place, dépôt HTTP, debounce 400 ms ; tests unitaires et contrats |
| Position GPS ponctuelle / permissions | Oui | LocationService, coarse/fine Android, WhenInUse iOS ; appareils non testés |
| Repère par clic/déplacement | Oui | picker GoogleMap, onTap, draggable, onDragEnd ; défaut de sélection périmée ci-dessous |
| Géocodage inverse / adresse | Oui | backend reverse et conservation du point utilisateur ; fallback adresse manuelle |
| Sauvegarde et modification d'adresse GPS | Oui | lat/lng envoyés et lus via les endpoints Address existants |
| Couverture de livraison | Partielle | cercles côté serveur à l'adresse/devis/commande ; zéro cercle configuré à l'audit ; pas de polygones ni éditeur Admin |
| Position du livreur | Oui, périodique | HTTP toutes les 10 secondes ; contrôle propriétaire/statuts/consentement/fraîcheur ; pas de souscription WebSocket Express |
| Itinéraire, distance, durée estimée | Oui | Google Routes depuis les coordonnées serveur ; calcul au plus une fois/minute ; défaut POSITION_CHANGED ci-dessous |
| JWT, rôles, quotas, secrets | Oui | CUSTOMER, DTO, limite Redis 40/min, timeout, no-store, aucune clé serveur dans Flutter |
| Mode sans clé / erreurs SDK | Oui | 7 tests loader : clé vide/mal formée, auth, réseau, timeout, callback et refus tardif |
| E2E Google réel / Android / iOS | Non validé | aucune validation avec Google ou sur appareils pendant l'audit |

## Blocages de configuration et d'exécution

1. **Clés** : les variables GOOGLE_MAPS_ANDROID_API_KEY, GOOGLE_MAPS_IOS_API_KEY,
   GOOGLE_MAPS_WEB_API_KEY et GOOGLE_MAPS_SERVER_API_KEY sont présentes mais ne
   respectent pas le format attendu lors du contrôle local. Aucune valeur n'est
   affichée ni modifiée. Cette vérification ne remplace pas une autorisation
   effective dans Google Cloud. Le précédent InvalidKey n'est pas résolu par
   l'ajout du loader : celui-ci rend seulement l'échec explicite et non bloquant.
2. **API locale** : GET http://localhost:3000/api/v1/delivery/zones retourne 200,
   GET /api/v1/client/maps/coverage?lat=0&lng=0 retourne 404 et /api/v1/docs-json
   retourne 200 sans aucune route /maps/. Le service exécuté n'expose donc pas
   le module présent dans les sources. Reconstruire/redéployer l'API utilisée
   par Express avant de tester les parcours. Un simple redémarrage d'une image
   Docker ancienne ne garantit pas la mise à jour.
3. **Périmètres** : MAPS_DELIVERY_AREAS correspond à zéro cercle. La vérification
   de couverture GPS n'est pas active. assertDeliveryPoint retourne sans contrôle
   pour toute zone sans cercle, conformément au comportement de compatibilité
   documenté ; ne pas qualifier ce mode de validation géographique complète.

## Défauts identifiés dans le code

### A. Ancien repère encore confirmable après une nouvelle recherche

Source : express/lib/features/address/address_map_picker.dart:48–72 et 200–209.
La méthode _query réinitialise les suggestions/erreur/chargement, mais conserve
_place et _coverage. Après avoir sélectionné une adresse A puis saisi une adresse B,
le bouton de confirmation peut encore valider A avant la sélection d'un résultat B,
y compris après une recherche sans résultat. Cela peut enregistrer des coordonnées
ne correspondant pas à la nouvelle adresse recherchée.

Preuve : inspection du flux d'état et de la condition d'activation du bouton ;
pas de test widget reproduisant ce parcours dans la suite actuelle.
Correction recommandée : invalider la sélection confirmable dès la modification
manuelle de la recherche et ne la réactiver qu'après sélection explicite/point validé.

### B. Itinéraire rejeté lorsque le livreur bouge pendant le calcul

Source : backend/src/modules/maps/maps.service.ts:221–226.
Le service compare exactement latitude/longitude avant et après l'appel Google,
puis renvoie available:false / POSITION_CHANGED si elles diffèrent. Un déplacement
normal pendant les six secondes maximales d'appel peut donc faire disparaître
l'itinéraire et l'ETA jusqu'au prochain calcul. Le test Maps existant confirme ce
rejet ; il valide le comportement codé, pas sa pertinence pour un livreur en mouvement.

Correction recommandée : revérifier l'identité de la mission/du livreur et les droits
statuts/consentement, sans traiter tout déplacement normal comme une indisponibilité.
Les données privées nécessaires à cette vérification doivent rester côté serveur.

## Vérifications

- npm test backend : **154 tests, 153 réussis, 0 échec, 1 PostgreSQL optionnel ignoré** ;
  compilation TypeScript comprise ; 11 tests Maps inclus.
- node --test express/test/maps_loader.test.cjs : **7/7 réussis**.
- flutter analyze --no-pub --no-fatal-infos : réussi, aucune erreur ni avertissement ; 16 informations préexistantes hors Maps.
- flutter test --no-pub : **16/16 réussis**.
- Contrôles de configuration effectués sans exposer de clé.
- Vérification HTTP et OpenAPI locale effectuée, avec les résultats ci-dessus.

Non effectués : requêtes réelles Google, parcours visuel sur une carte Google,
permissions sur appareils, builds Android/iOS, E2E multi-applications, nouvelle
compilation Web. La compilation Web précédente ne valide ni les clés ni l'API
actuellement exécutée.

## Prochaine tranche recommandée

Corriger A/B, configurer des clés réelles et les périmètres, reconstruire l'API,
puis exécuter un E2E adresse → devis → commande → mission → suivi/itinéraire sur
Web et appareils. La navigation guidée Dely et un éditeur Admin de polygones ne
font pas partie de l'implémentation Express actuelle.
