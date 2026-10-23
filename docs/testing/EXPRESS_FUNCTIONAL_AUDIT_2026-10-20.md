# Audit fonctionnel de Miadounou Express

Date : 20 octobre 2026. Périmètre : CLIENT, avec lecture ciblée des contrats et du backend commun.

Suivi après audit : [première correction — isolation des comptes](EXPRESS_ACCOUNT_ISOLATION_2026-10-20.md).
Le constat E1 ci-dessous décrit l'état audité avant correction ; la tranche
suivante traite l'isolation et protège aussi les devis contre les réponses
obsolètes. Les corrections locales E2–E8 sont décrites sous chaque constat ; la validation sur appareils et avec fournisseurs reste ouverte. La matrice ci-dessous conserve l’état initial audité.

## Conclusion

Express possède une base commerciale largement raccordée au Core API : catalogue, OTP, adresses, personnalisation, devis, création de commande, paiement externe, historique, assistance et fidélité. Le mode réel est activé par défaut ; les repositories simulés sont sélectionnés explicitement avec `USE_DEMO_DATA=true`.

La présence des écrans ne signifie cependant pas que toutes les fonctions sont opérationnelles. Des incohérences affectent les changements de compte, les créneaux, les instructions de commande et la recommandation d'une ancienne commande. Cake Builder, avis et parrainage ne sont pas utilisables comme services réels ; les groupes, abonnements, planifications et assistants sont partiels.

Cet audit repose sur la lecture du code et les tests locaux, sans recette visuelle exhaustive ni achat fournisseur réel. Les défauts décrits ci-dessous sont établis par les chemins de code ; leur reproduction sur appareil reste à faire. Aucun code applicatif n'a été corrigé dans ce lot.

## Matrice des fonctionnalités

« Raccordé » signifie qu'un parcours et des appels HTTP existent ; cela ne certifie pas le service externe ou son déploiement.

| Fonction | État observé | Limite ou preuve principale |
|---|---|---|
| Splash, onboarding | Implémentés | Parcours et test petits écrans ; indicateur d'onboarding seulement en mémoire. |
| Langues | Partiel | Français ; sélection anglais sans localisation globale de MaterialApp, Ewe désactivé. |
| Connexion OTP SMS/e-mail | Raccordée | Challenge, normalisation, vérification et refresh ; tests avec doubles, acheminement fournisseur non vérifié ici. |
| Session persistante | Manquante | Access/refresh tokens uniquement en mémoire ; nouvelle authentification après redémarrage. |
| Profil | Raccordé partiellement | Édition du nom ; téléphone/e-mail non éditables selon contrat actuel. |
| Zones | Raccordées, avec défaut de repli | Initialisation depuis DemoCatalog même en mode réel ; réponse vide/erreur ne purge pas ces zones. |
| Adresses et repère | Raccordés | Lecture, création/édition/suppression, instructions et coordonnées. |
| GPS et Mapbox | Intégration présente | Permission, recherche, sélection et itinéraire ; fournisseur et appareils non exercés ici. |
| Accueil et catégories | Raccordés | Catalogue HTTP ; certaines sections utilisent des identifiants fixes et des classements de repli. |
| Recherche et fiche produit | Implémentées | Recherche/catalogue et fiche détaillée ; recette utilisateur complète non effectuée. |
| Favoris | Raccordés | Persistance serveur et rollback d'erreur ; purge intersession à compléter. |
| Food Builder | Raccordé, incomplet par rapport à la cible | Min/max, options disponibles, incompatibilités, allergènes, quantité, notes ; validation et prix serveur. Pas de modèle explicite de dépendances entre options dans le modèle Flutter inspecté. |
| Panier | Raccordé, cycle de session incomplet | Panier invité en mémoire et panier HTTP ; rechargement après connexion et isolation entre comptes à corriger. |
| Promotions/coupons | Raccordés | Validation effective par devis serveur ; avant adresse, coupon seulement candidat. |
| Checkout | Partiel | Adresse et devis serveur ; créneaux statiques et instructions générales non transmis. |
| Paiement | Raccordé, validation fournisseur ouverte | Commande sur devis puis payment-intent, lien HTTPS CinetPay externe ; espèces désactivées en réel. |
| Reprise checkout | Implémentée et testée | Clés persistées par compte/API, reprise explicite, rapprochement serveur ; fermeture physique non testée ici. |
| Commandes et détail | Raccordés | Liste, lien direct, annulation et reprise paiement ; liste limitée à 100 sans pagination utilisateur. |
| Suivi préparation/livraison | Raccordé par polling | Relecture REST toutes les 10 s ; pas de souscription WebSocket Express identifiée. |
| Carte de livraison | Raccordée | Itinéraire et position autorisée ; actualisation d'itinéraire à 30 s, disponibilité fournisseur à valider. |
| Recommander | Défectueux pour une reproduction fidèle | Recherche par nom, sans variantes/modifiers structurés. |
| Assistance/réclamations | Raccordées | Tickets, messages et statut via repository HTTP. |
| Notifications | Raccordées | Centre, compteur non lus, lecture globale, services FCM et routage ; réception réelle native non testée ici. |
| Fidélité/récompenses | Raccordées | Compte, écritures, coupons et échange serveur ; ne pas extrapoler à toutes les récompenses marketing. |
| Préférences notifications | Partiellement raccordées | Promotions/fidélité serveur ; canaux SMS/e-mail désactivés dans l'interface réelle. |
| Préférences alimentaires | Locales | Set en mémoire ; pas de synchronisation profil identifiée. |
| Confidentialité | Raccordée avec portée explicite | Export JSON paginé ; suppression = demande par ticket, pas anonymisation immédiate. |
| Cake Builder | Démonstration interactive | Choix/prix locaux ; soumission réelle bloquée, aucun devis ou panier réel envoyé. |
| Avis | Indisponibles en réel | Aucun avis fictif présenté comme publié ; contrat de publication restant à faire. |
| Parrainage | Indisponible en réel | Pas de parcours opérationnel de récompense. |
| Commande de groupe | Partielle | Création/rejoindre une session et participants ; pas de panier collaboratif raccordé ni checkout partagé. |
| Repas programmés | Partiels | Créneaux persistés ; backend annonce `automaticOrderingAvailable: false`. |
| Abonnements | Partiels | Catalogue et demande `PENDING_PAYMENT`, pause selon statut ; facturation récurrente absente. |
| Assistant culinaire | Filtrage de catalogue | Backend `CATALOG_FILTER`, prix de base ; choix d'humeur non transmis. |
| Commande vocale | Interprétation textuelle partielle | Pas de capture/transcription ; interface ne retient que le premier produit interprété. |

## Constats prioritaires

### E1 — Priorité haute : données privées et panier conservés entre sessions

Preuves : `express/lib/main.dart` crée les contrôleurs au niveau global ; `features/account/account_page.dart:241` appelle seulement `SessionController.signOut()`. Celui-ci nettoie la session et les adresses, mais pas les commandes, le tracking, le panier, les favoris ou l'assistance. `features/orders/orders_page.dart:32` recharge uniquement à l'état `idle`, alors que `OrderController.orders` et son état restent conservés. La connexion OTP recharge favoris/notifications/fidélité mais pas commandes/panier.

Conséquence : après avoir consulté ses commandes puis s'être déconnecté, leur liste peut rester affichable dans le même processus ; un autre compte peut retrouver l'état local antérieur. Une mutation du panier peut ensuite envoyer les articles conservés au nouveau compte. Ce constat porte sur le cache client, pas sur un contournement démontré des autorisations serveur.

Correction recommandée : réinitialiser tous les états privés sur changement d'identité, ignorer les résultats asynchrones d'une session précédente, recharger le panier authentifié avec une politique explicite de fusion du panier invité. Tester A → déconnexion → B et les réponses tardives.

### E2 — Priorité haute : créneau et consignes générales sans effet serveur

Correction locale du 20 octobre : date/heure avec fuseau transmise au devis et revalidée par Core ; consignes figées dans le devis et reprises à la commande, y compris après interruption. Créneaux fictifs limités au mode démo. Pas de calendrier de capacité ni garantie de livraison à une heure précise.

Preuves : `features/checkout/checkout_page.dart:16` propose `kDeliverySlots`, liste fixe contenant aujourd'hui/demain et « ~35 min », aussi en mode réel. Le choix est obligatoire dans `canPay`. `core/repositories/http_repositories.dart`, `HttpPricingRepository.quote`, envoie adresse/articles/coupon ; `_submitQuote` envoie seulement `quoteId` et `paymentMethod`. Le paramètre `order` reçu par `createOrder` n'est pas utilisé pour transmettre son créneau. `CartInstructionsField` écrit `CartController.orderInstructions`, sans envoi correspondant dans ces payloads.

Conséquence : l'utilisateur choisit une heure et peut saisir des consignes qui ne sont pas prises en charge par la commande serveur. Les notes par article et instructions d'adresse sont distinctes et sont bien transmises.

Correction recommandée : adopter un contrat de disponibilité/créneau et de consignes générales, ou retirer ces promesses du parcours réel jusqu'à son adoption.

### E3 — Priorité haute : « Recommander » perd la configuration

Correction locale du 20 octobre : en mode réel, Express utilise `POST /orders/:id/reorder`, qui reprend les identifiants/options/notes et recalcule les prix. Le remplacement du panier est annoncé sur le bouton ; erreurs affichées et double clic bloqué. Reconstruction historique conservée uniquement en démo.

Preuve : `features/orders/reorder_page.dart:35` recherche par `productName`, puis crée chaque ligne avec `variant: null`, `modifiers: const []` et les détails comme texte libre.

Conséquence : produit renommé introuvable, ambiguïté entre noms identiques, suppléments exclus du recalcul ou refus de la configuration obligatoire. Les notes ne remplacent pas les identifiants d'options.

Correction recommandée : utiliser les identifiants et snapshots de commande, rapprocher avec le catalogue actuel, faire revalider les options indisponibles et obtenir un nouveau devis serveur.

### E4 — Priorité moyenne : zones de démonstration conservées en mode réel

Correction locale du 20 octobre : aucune zone de démonstration initialisée en mode réel ; rechargement vide/échoué retire les anciennes zones, réponses dépassées écartées, états chargement/vide/erreur et reprise dans le sélecteur. Zone inconnue non desservie ; enregistrement d’adresse bloqué sans zones.

Preuve : `core/state/session_controller.dart:31` et `:34` initialisent les zones depuis DemoCatalog. `loadZones()` ne les remplace que si la réponse n'est pas vide et ne les vide pas sur erreur. `startup/zone_page.dart` liste ces zones sans traiter `zonesError`.

Conséquence : affichage possible de zones/frais/délais de démonstration lors d'un échec ou d'une réponse vide, même si le devis final reste validé par le serveur.

Correction recommandée : état initial vide/chargement en mode réel, erreur avec reprise et état aucune zone distinct.

### E5 — Priorité moyenne : panier fragile en cas d'erreur ou de modifications rapides

Correction locale du 20 octobre : écritures du panier sérialisées, publication après confirmation seulement ; échec conserve les derniers articles confirmés et impose une relecture serveur avant modification/checkout. Les opérations en attente ne traversent pas les comptes ; recommandation intégrée à la même file. Devis invalidé immédiatement et consignes regroupées avec délai de 350 ms. Cette file protège une instance Express, pas les éditions simultanées depuis plusieurs appareils.

Preuve : `core/state/cart_controller.dart`, `addItem/updateQuantity/removeItem`, mutent `_items` avant `save`, sans rollback ni état d'erreur propre à la sauvegarde. `_refreshQuote` n'utilise pas de compteur de requête pour rejeter un ancien devis ; `setAddress` conserve le devis précédent pendant l'attente.

Risque déduit du code : état local divergent après échec ; réponse ancienne susceptible de remplacer le devis courant. Ces courses n'ont pas été reproduites dans cet audit.

Correction recommandée : sérialisation ou version des mutations, signal de sauvegarde, gestion d'échec et invalidation immédiate du devis à chaque changement pertinent.

### E6 — Priorité moyenne : sessions et préférences non restaurées

Correction locale du 20 octobre : refresh token mobile stocké dans le coffre natif et renouvelé au démarrage ; profil et panier vérifiés avant ouverture des routes ; expiration, panne réseau et effacement durable traités. Langue/onboarding conservés par terminal, préférences alimentaires par compte et environnement. Web volontairement en session mémoire. Voir `EXPRESS_SESSION_RESTORATION_2026-10-20.md` ; tests sur appareil et signature iOS restant à réaliser.

Preuve : tokens en mémoire dans `core/repositories/http_api_client.dart:19` ; onboarding/langue/préférences alimentaires dans `SessionController`. Aucun chargement durable associé n'est présent. Le marqueur de reprise checkout est, lui, persisté.

Correction recommandée : restauration de session avec stockage adapté à la plateforme, persistance des préférences et tests après fermeture/reconnexion.

### E7 — Priorité moyenne : promesses des fonctions avancées à préciser

Correction locale du 20 octobre : limites Cake Builder annoncées dès l’entrée ; groupe présenté comme session avec panier individuel ; assistant explicitement limité au prix de base, choix d’humeur sans effet retiré ; microphone fictif retiré et saisie textuelle annoncée, restitution de tous les articles/quantités, ambiguïtés et éléments non reconnus. Les produits configurables demandent confirmation des options et de la quantité dans le configurateur. Aucun audio, panier partagé ou devis Cake Builder intégré n’est revendiqué.

- Cake Builder affiche un parcours complet avant d'expliquer à la soumission que rien n'est envoyé en réel (`cake_builder_page.dart`, `_submit`).
- Groupe promet un panier partagé, mais les suggestions utilisent l'ajout au panier individuel ; le backend expose `sharedCheckoutAvailable: false`.
- Assistant : les choix d'humeur déclenchent la même requête fondée sur le budget ; ce budget concerne le prix de base du produit, pas tout le repas et les frais.
- Commande vocale : « Parler » change un booléen et affiche l'indisponibilité de la transcription ; l'interprétation textuelle ne présente que `items.firstOrNull`, sans restituer tout le panier et ses quantités.

Correction recommandée : annoncer les limites dès l'entrée et compléter les parcours seulement avec leurs contrats opérationnels.

### E8 — Priorité moyenne : représentation des états métier simplifiée

Correction locale du 20 octobre : 29 valeurs du contrat Core décodées distinctement dans les quatre états, remboursement partiel conservé, aucune annulation de livraison déduite de l’annulation de commande. Le détail et le suivi affichent les quatre états. Historique et annulation s’appuient sur l’état de commande ; valeurs inconnues explicites et actions bloquées si l’état de commande est inconnu. L’affectation d’un coursier ne signifie plus qu’il est en livraison vers le client. Compatibilité des anciens snapshots démo préservée.

Preuves : `core/models/order_models.dart` ne conserve pas d'état de commande indépendant des trois états paiement/production/livraison. `_deliveryStatus` traduit l'annulation de commande en annulation de livraison ; `_paymentStatus` fusionne remboursement total et partiel.

Conséquence : le frontend ne peut pas restituer fidèlement tous les états du contrat et leur distinction. Le backend reste l'autorité ; aucune fusion serveur n'est déduite de ce modèle client.

Correction recommandée : préserver les quatre états adoptés et le remboursement partiel dans le décodeur/modèle, sans inventer de contrat concurrent.

## Qualité et vérification

- Suite Express relancée le 20 octobre : **52 tests réussis, 0 échec**, commande `flutter test --no-pub --concurrency=2 --reporter expanded` via le snapshot du SDK installé.
- Couverture observée : OTP, client HTTP/refresh, repositories, reprise checkout/isolation du marqueur, adresses/Mapbox avec doubles, onboarding responsive, détail/annulation, confidentialité et avis indisponibles.
- L'isolation testée du marqueur checkout ne couvre pas automatiquement celle de tous les contrôleurs privés.
- Pas de test dédié Food Builder, panier concurrent ou recommandation fidèle identifié dans les 12 fichiers de `express/test`.
- Analyse statique relancée : `flutter analyze --no-pub --no-fatal-infos`, sortie 0, **0 erreur, 0 avertissement, 51 informations**, dont deux usages de BuildContext après une attente asynchrone (`food_builder_page.dart:67`, `feature_pages.dart:447`). Les autres informations concernent principalement le style.
- Non exécutés : build Web/Android/iOS dans ce lot, tests backend, `test_live`, recette des écrans, fermeture physique, paiement/remboursement CinetPay, réception OTP/FCM réelle, GPS/Mapbox réel, E2E des trois interfaces, accessibilité complète.
- Incident d'outillage : commande Flutter initiale sans résultat, puis refus d'écriture du verrou SDK dans le sandbox ; relance autorisée via le snapshot Flutter. Les tentatives sans résultat ne comptent pas comme des tests réussis.
- Documentation : `express/AGENTS.md` conserve des paragraphes historiques « demo-only » explicitement remplacés par sa décision d'ouverture ; README et journal contiennent des états datés. Le code actuel prime pour cet audit.

## Ordre de travail recommandé

1. Isoler les états par compte et rétablir le cycle panier invité/authentifié.
2. Fiabiliser les mutations/devis du panier et corriger les créneaux/consignes.
3. Corriger « Recommander » avec options et revalidation serveur.
4. Éliminer les zones fictives de repli, restaurer session/préférences et préserver les états métier.
5. Recetter le parcours catalogue → Food Builder → paiement → cuisine → livraison sur une même commande, puis sur appareils avec fournisseurs configurés.
6. Compléter les fonctions avancées par tranches distinctes selon la priorité du propriétaire.

Conclusion de livraison : socle intégré et testé localement, mais parcours client à fiabiliser avant validation opérationnelle. Aucun pourcentage d'achèvement ni statut « prêt pour la production » attribué.


## Complément E9 — historique des commandes paginé (20 octobre 2026)

Constat de la matrice : la liste s’arrêtait aux 100 commandes les plus récentes, sans accès aux suivantes. Correction locale : utilisation du contrat existant `GET /orders?limit=100&before=<id>` et de `nextCursor`. Bouton « Charger la suite » commun aux deux onglets ; filtre local conservé, état vide annoncé comme partiel lorsque des pages restent à lire. Échec de page : commandes et curseur conservés avec réessai. Doubles clics bloqués, doublons ignorés, curseurs cycliques refusés ; actualisation et changement de compte invalident les réponses en attente. Les anciennes réponses du premier chargement ne remplacent plus un rafraîchissement récent.

Validation : 98 tests Express réussis, dont six nouveaux tests de pagination (plus de 100 commandes, encodage du curseur, dédoublonnage, échec/réessai/cycle, changement de compte/actualisation/double clic, chargements initiaux concurrents et interface sur onglet vide). Backend inchangé ; aucun test live ou appareil dans ce lot. La pagination porte sur l’ensemble des commandes ; un onglet peut nécessiter plusieurs pages avant d’afficher des résultats.


## Complément E10 — soumission Food Builder et changement de compte (20 octobre 2026)

Constat complémentaire : `_addToCart` attendait la validation serveur puis relisait `CartController` via un BuildContext sans contrôle du compte initial ; une déconnexion/reconnexion pendant cette attente pouvait ajouter la configuration au panier du nouveau compte. Plusieurs clics pouvaient aussi lancer plusieurs validations et ajouts. Le contrôle du panier seul ne couvrait pas cette attente antérieure à `addItem`.

Correction : soumission unique portée par FoodBuilderController, configuration capturée avant la validation, contrôle de l’époque du compte avant/après ajout et abandon avant sauvegarde si le contrôleur est détruit. Le provider est indexé par produit. Interface verrouillée avec libellé de progression ; erreur d’ajout explicite et réessai possible. Aucun usage de BuildContext après attente sans vérification mounted. Les opérations déjà envoyées au serveur ne sont pas annulées par une fermeture d’écran ; leurs garanties de persistance restent celles du panier.

Validation : 103/103 tests Express, dont cinq nouveaux tests (double soumission/snapshot, compte changé, fermeture pendant validation, refus/réessai, configuration incomplète). Analyse sortie 0, aucune erreur/avertissement, 50 informations restantes (une information use_build_context_synchronously éliminée). Pas de nouveau contrat API ni dépendance. Recette sur appareil et builds non réalisés pour ce lot ; les dépendances explicites entre options, absentes du modèle client audité, ne sont pas ajoutées par cette correction.


## Complément E11 — règles du Food Builder (20 octobre 2026)

Constats complémentaires : les valeurs par défaut prenaient la première option disponible sans vérifier les incompatibilités entre groupes ; un choix radio pouvait être bloqué par l’option qu’il allait remplacer ; `groupSatisfied` ne contrôlait que le nombre de choix ; `selectedIn` exposait le Set interne mutable.

Correction : défauts compatibles avec les choix déjà sélectionnés, groupe requis laissé incomplet sans option compatible ; vérification de la sélection résultante pour un remplacement radio ; conflits directs/inverses maintenus entre groupes, options étrangères et groupes à maximum zéro bloqués. Validité incluant disponibilité et incompatibilités, ensembles de sélection exposés en lecture seule, retrait de la purge implicite de choix. Produit indisponible signalé dès l’entrée. Prix et allergènes recalculés depuis les seuls choix retenus ; Core reste l’autorité.

Validation : 111/111 tests Express, dont huit nouveaux tests de règles, analyse sortie 0 sans erreur/avertissement et 49 informations restantes. Défauts sans solution laissés à corriger par l’utilisateur : aucun solveur de composition ni contrat de dépendances entre options ajouté. Les recettes sur appareil et avec fournisseurs demeurent ouvertes.


## Complément E12 — accueil fidèle au catalogue (20 octobre 2026)

Constats : rubriques traditionnelles/fast-food/boissons fondées sur des identifiants démo ; premières lignes arbitraires recyclées comme populaires/nouveautés/best-sellers ; tri par préparation présenté comme recommandations fondées sur les commandes ; bannières fictives et liens vers produits démo en mode réel ; « Voir tout » sans filtre de rubrique.

Correction : rubriques basées sur les catégories Core, produits non rattachés accessibles dans « Autres produits », badges/tags explicites sans classement de repli ; tri par temps de préparation annoncé comme indicatif. « Voir tout » transmet le filtre de catégorie encodé ; action retirée des rubriques sans filtre existant. Promotions démo confinées au mode démo ; encart réel neutre à hauteur adaptative. Catalogue vide ne signifie plus cuisine fermée, chargement initial explicite, produits configurables indisponibles exclus du raccourci.

Validation : 116 tests Express réussis, dont cinq nouveaux tests contrôleur/widget (absence de badges inventés, catégories serveur et produits non rattachés, disponibilité, navigation filtrée/contenu réel, largeur 320 et texte agrandi x2). Pas de nouveau contrat ni de classement de ventes calculé. Le catalogue ne fournit pas ici d’indicateur de popularité hebdomadaire par zone.


## Complément E13 — langue réellement disponible (20 octobre 2026)

Constat : sélectionner English ne traduisait pas les écrans, le marqueur « traductions de démonstration » apparaissait en mode réel, et MaterialApp ne configurait pas les composants système en français. Depuis le compte, Continuer relançait le choix de zone.

Correction de cohérence : locale française explicite et délégués Material/Widgets/Cupertino du SDK dans l’application et le bootstrap. Français seul sélectionnable ; anglais/Ewe affichés comme indisponibles. Préférences anciennes ou inconnues normalisées et réenregistrées en français sans supprimer les autres données du terminal. Libellé du compte cohérent ; retour à l’écran précédent depuis le compte et poursuite vers la zone depuis l’entrée initiale. Écran défilant avec bouton accessible et erreurs de sauvegarde visibles.

Validation : 121/121 tests Express, dont cinq nouveaux tests (migration, refus de sélection non traduite, locale Material sur appareil configuré en anglais, retour compte et onboarding sur écran étroit avec texte x2). Analyse sortie 0 sans erreur/avertissement, 49 informations restantes. flutter_localizations fourni par le SDK, pub get réussi.

**Reste ouvert : traductions complètes anglais et Ewe.** Ce lot ne crée pas de catalogue de traductions ni de version multilingue et ne clôture pas cette fonctionnalité. Les libellés métier français et les contenus Core restent français.


## Complément E14 — dépendances entre options (20 octobre 2026)

La lacune « absence de modèle explicite de dépendances » est traitée localement : champ optionnel `requiresOptionIds`, contrôle Core depuis le catalogue, contrat Admin/OpenAPI, édition Admin et indication/validation Express. Les étapes restent accessibles pour choisir un prérequis situé plus loin, mais l’ajout final est refusé si un choix requis manque. Aucun ajout de supplément automatique. Les anciens catalogues sans ce champ restent compatibles.

Voir [contrat et déploiement](../api/MODIFIER_DEPENDENCIES.md). Validation : suite Express 124/124 ; Core ciblé 85 réussis et un test PostgreSQL live ignoré ; test Admin de configuration réussi. Les essais réels sur appareils et serveur déployé restent ouverts.

## Complément E15 — suivi temps réel (20 octobre 2026)

Le suivi Express est raccordé au contrat Socket.IO Core existant : authentification, abonnement à la commande, relecture REST après accusé et state.changed, filtrage/déduplication, reconnexion avec rattrapage. Fermeture en arrière-plan, à la sortie et au changement de compte ; événements et accusés tardifs ignorés. Le rafraîchissement REST de secours continue après une première lecture en échec et pour les commandes terminées ; les lectures concurrentes sont regroupées.

Validation : 129 tests Express réussis, analyse sans erreur/avertissement (49 informations préexistantes), build Web réel réussi. Cinq tests ajoutés utilisent un transport simulé explicite ; aucune recette Core/Redis/proxy ou appareil effectuée. Le diagnostic WebAssembly signale une incompatibilité dans socket_io_common ; Web JavaScript compilé, --wasm non validé.

Portée : écran de suivi uniquement, aucun abonnement ajouté à la liste des commandes, aucune notification push en arrière-plan. Aucun changement de contrat serveur, Admin ou Dely. Détails : docs/api/EXPRESS_LIVE_TRACKING.md. Les autres fonctionnalités ouvertes et validations opérationnelles ne sont pas déclarées corrigées par ce lot.

### E15 — preuve d'intégration Core locale

Le 20 octobre 2026, le scénario `backend/npm run test:express-realtime` a été ajouté et ses composants exécutés : build Core puis `node scripts/test-platform.cjs --express-realtime`. Résultat : 19 tests Node réussis, zéro échec/ignoré, plus un test Flutter live réussi avec le transport Socket.IO de production. Authentification réelle, abonnement, événement Redis, relecture REST, reconnexion, pause/reprise du coordinateur, remise à zéro du compte et refus intercompte/jeton invalide vérifiés sur données synthétiques isolées.

Les événements persistés sont rejoués par le banc via la projection de production ; le worker automatique reste non vérifié. OTP de développement et paiement mock ; aucun fournisseur, téléphone ni proxy déployé validé. Aucun code métier modifié. Détails et commande reproductible dans docs/api/EXPRESS_LIVE_TRACKING.md.

## Complément E16 — fiabilité du worker et chaîne automatique

Correction d'un risque de perte : après commit des notifications puis erreur de mise en file, une nouvelle tentative de l'événement ne reprenait pas les notifications déjà persistées. Le worker les recharge désormais à chaque tentative et réutilise les identifiants BullMQ déterministes.

Validation : 279 tests Core réussis, zéro échec, cinq ignorés ; 19 tests d'intégration réussis et un test Flutter live réussi. Le scénario test:express-worker utilise le vrai balayage outbox, BullMQ, Redis, Core et le client Socket.IO Express. Une erreur de file injectée après commit est suivie d'une reprise réelle et d'un contrôle du travail terminé sans notification dupliquée. Un événement synthétique après remise à zéro du compte est effectivement traité avant de vérifier l'absence de relecture.

Le worker local Docker a retrouvé un état sain après redémarrage ciblé ; le correctif source n'est pas encore dans son image. Réception sur téléphone, FCM/fournisseurs et proxy déployé toujours non validés. Les autres fonctionnalités ouvertes de l'audit restent inchangées. Détails et commande dans docs/api/EXPRESS_LIVE_TRACKING.md.

## Complément E17 — Cake Builder catalogue réel

L'entrée Cake en mode réel ne présente plus les options/prix locaux de la démonstration. Elle utilise les produits Core marqués metadata.cakeBuilder et le configurateur partagé. Message tarifé, limites, panier/rechargement, devis et date obligatoire sont raccordés au contrat existant. Les tailles/décorations nécessitant un devis manuel restent explicitement bloquées ; aucune fausse approbation ou image publique ajoutée.

Validation : compilation Web JavaScript finale réussie en mode réel (WebAssembly non validé), 135 tests Express réussis, analyse sans erreur/avertissement (49 informations préexistantes), 19 tests Core locaux isolés réussis dont un nouveau parcours gâteau → panier → devis → commande idempotente. Paiement mock explicite ; aucun achat fournisseur ni appareil validé. Le Cake Builder avancé complet reste ouvert pour devis manuels, images et capacité.

Les six chantiers demandés (traductions, Cake, avis/parrainage, groupes/paiements partagés, programmation/récurrence, voix) sont suivis dans docs/EXPRESS_ADVANCED_SCOPE.md ; ce lot n'annonce pas leur achèvement global.


## Complément E18 — devis manuels Cake persistés

Demande client, proposition/refus Admin avec permissions catalog.read/catalog.write
et périmètre cuisine, expiration et acceptation du propriétaire sont raccordés à
Core. Prix entier XOF hors livraison, versions, audit/outbox et idempotence ;
isolation des réponses tardives dans les interfaces.

Validation : 140 tests Express, 160 tests Admin, 279 tests Core unitaires réussis
(5 ignorés), 20 tests Core live isolés réussis. Analyses sans erreur/avertissement
(49 informations Express, 1 Admin). Migration validée seulement sur base de test.

ACCEPTED reste une proposition acceptée, sans commande, stock réservé, paiement
ou production. Restent conversion en commande, capacité, recette, image privée,
recette mobile et fournisseurs. Les cinq autres chantiers avancés sont inchangés.
Contrat et retour arrière : docs/api/CAKE_MANUAL_QUOTES.md.

Compilations Web JavaScript Express et Admin réussies ; WebAssembly non validé.
Admin signale une famille de police CupertinoIcons absente des assets ; recette
visuelle complète non effectuée. Aucun déploiement effectué.


## E19 — conversion de devis et images privées (20 octobre 2026)

Corrigé dans les sources : devis accepté avec recette confirmée → checkout serveur
par adresse → commande unique payable via le flux existant. Recette/allergènes
figés, revalidation avant commande, stock produit/ingrédients réservé atomiquement,
capacité de commandes ouvertes contrôlée, reprise checkout depuis Mes devis.
Images privées PNG/JPEG (3 × 5 MiB), copie validée immuable, propriétaire et Admin
avec permissions/cuisine, liens 120 s, routes publiques/génériques refusées.

Preuves : Core 279 réussis/5 ignorés ; intégration HTTP/PostgreSQL/Redis/S3 22/22 ;
Express 144/144 ; Admin 160/160 ; builds Web JavaScript réussis. Recette modifiée,
pénurie, concurrence capacité, rollback et accès privés couverts. Paiement mock
explicitement identifié. Détails et limites dans PROJECT_STATE.md, lot E19.

Reste : déploiement/migration sur environnement exploité, recette interactive,
Android/iOS et paiement fournisseur réel ; calendrier de capacité par créneau
futur non implémenté. Les anciens devis sans snapshot nécessitent une nouvelle
proposition. Les cinq autres chantiers avancés ne sont pas clôturés par ce lot.
