> Référence actuelle — 17 octobre 2026 : Admin officiel Flutter Web/Dart dans admin/, Core API NestJS commun. admin-web/ est retiré ; les mentions antérieures de prototype Flutter et de cible Next.js sont historiques et remplacées par ADR 0002. Voir docs/testing/ADMIN_FLUTTER_CONNECTION_2026-10-17.md pour le raccordement actuel.

# Compose ton plat — 2027-01-02

- Date : 2027-01-02.
- Périmètre : Express CLIENT, branche locale `feat/compose-ton-plat`. Commit local seulement : rien n'est poussé ni publié.
- Objectif du lot : composer son assiette en voyant son contenu et son budget.
- Fonctionnalités réellement terminées : aperçu de l'assiette, portions, budget et conseils d'économie, remplacement d'un choix épuisé avec l'écart de prix, choix masqué expliqué et annulable, « Dupliquer et modifier », lignes identiques regroupées, brouillon conservé sur le téléphone, page « Mange selon ton budget », accès « Mes créations » depuis l'accueil.
- Fichiers modifiés : `features/builder/`, `features/budget/`, `core/state/builder_drafts.dart`, `core/repositories/budget_repository.dart`, modèles de catalogue et de panier, panier, accueil, navigation, `shared/widgets/product_widgets.dart` et `motion.dart`, tests `compose_plate_*`.
- API / tables / événements modifiés : utilise `/catalog/budget` et les nouveaux champs du catalogue ; un catalogue sans eux reste lisible.
- Tests effectués et résultats : `flutter test` 906 réussis, 5 ignorés, 0 échec ; analyse sans erreur ni avertissement (notes d'obsolescence dues à Flutter 3.50, le projet demande 3.47.7). Captures à 320, 390 et 430 px dans `docs/testing/evidence/compose-ton-plat-20270102/`, données synthétiques.
- Tests non effectués : téléphone réel, navigateur, serveur réel, lecteur d'écran réel.
- Décisions prises : deux tests adaptés à un changement voulu (regroupement de deux plats identiques, nom du choix retiré) ; tant qu'une photo manque, l'assiette affiche le nom ; un seul brouillon à la fois.
- Incohérences / risques connus : aucune image détourée n'existe. À publier après le serveur.
- Prochaine tâche recommandée : dérouler `docs/testing/RECETTE_COMPOSE_TON_PLAT.md` du dossier principal sur un téléphone.

# Planning de repas, abonnements et commandes automatiques — 2027-01-02

- Date : 2027-01-02.
- Périmètre : Express CLIENT, branche locale `feat/lot4-planning-abonnements-recurrentes`. Rien n'est poussé ni publié.
- Objectif du lot : organiser sa semaine, s'abonner et laisser partir les repas couverts.
- Fonctionnalités réellement terminées : « Ma semaine » (ajouter, déplacer, sauter, suspendre, copier, commander) ; « Mon abonnement » (choisir, payer, suivre, mettre en pause, renouveler, résilier) ; repas inclus dans le panier et le paiement, avec le reste à payer ; accord de commande automatique, séparé de l'achat ; « Repas inclus » et « Commande automatique » sur le reçu ; export des nouvelles données.
- Fichiers modifiés : `lib/features/meals/`, écrans d'abonnement, modèles, dépôts et contrôleurs associés (nouveaux), panier, paiement, commandes, compte, navigation, tests.
- API / tables / événements modifiés : utilise `/schedules`, `/subscriptions`, `includedMeals` et `coveredAmount` du Core API.
- Tests effectués et résultats : `flutter test` 857 réussis, 4 ignorés ; analyse sans erreur ni avertissement.
- Tests non effectués : téléphone réel, navigateur, API en ligne, lecteur d'écran.
- Décisions prises : les repas inclus s'appliquent d'office au maximum, le client peut en retirer ; un code promo les remplace. Délais et prix viennent du serveur.
- Incohérences / risques connus : à publier après le backend, car le devis envoie `includedMeals: "auto"`. Le choix d'une autre cuisine affiche des totaux sans les repas inclus.
- Prochaine tâche recommandée : dérouler la recette `docs/testing/RECETTE_LOT4_PLANNING_ABONNEMENTS_RECURRENTES.md` du dossier principal sur un téléphone.

# Commandes de groupe et panier partagé — 2027-01-01

- Date : 2027-01-01.
- Périmètre : Express CLIENT, branche locale `feat/lot3-commandes-de-groupe`. Rien n'est poussé ni publié.
- Objectif du lot : commander à plusieurs depuis plusieurs téléphones et payer une fois.
- Fonctionnalités réellement terminées : créer un groupe depuis le panier ; inviter par lien, WhatsApp ou code ; rejoindre ; ajouter, composer et modifier ses plats ; suivre les ajouts en direct ; verrouiller, choisir la plage, entrer un coupon, payer ; rouvrir ou reprendre ; prénoms dans le détail de la commande. Le panier personnel n'est jamais modifié.
- Fichiers modifiés : `lib/features/groups/`, `group_order.dart`, `groups_repository.dart`, `group_*.dart` de `core/state` (nouveaux), constructeur, ajout rapide, panier, compte, paiement, suivi, navigation, tests.
- API / tables / événements modifiés : utilise `/group-orders` et l'événement de groupe du Core API.
- Tests effectués et résultats : `flutter test` 779 réussis, 4 ignorés ; analyse sans erreur ni avertissement.
- Tests non effectués : téléphone réel, navigateur, API en ligne, lecteur d'écran.
- Décisions prises : « Mes compositions » est masqué dans un groupe ; l'heure limite se choisit en durée.
- Incohérences / risques connus : à publier après le backend. Ouvrir directement l'adresse de commande d'un groupe ouvert le verrouille sans avertir.
- Prochaine tâche recommandée : dérouler la recette `docs/testing/RECETTE_LOT3_COMMANDES_DE_GROUPE.md` du dossier principal sur trois téléphones.

# Notes par plat, compositions sauvegardées et coupons en % — 2026-12-31

- Date : 2026-12-31.
- Périmètre : Express CLIENT, branche locale `feat/lot2-notes-compositions-coupons`. Rien n'est poussé ni publié.
- Objectif du lot : noter chaque plat livré, retrouver ses compositions, confirmer une commande à 0 F.
- Fonctionnalités réellement terminées : « Noter ce plat » sur une commande livrée ; étoiles et avis sur la fiche ; « Enregistrer ma composition » au récapitulatif ; « Mes compositions » dans le compte et depuis le constructeur ; réouverture qui nomme tout ce qui a disparu et ne remplace rien ; « sans … » disparu à confirmer avant l'ajout ; choix d'un invité retrouvés après connexion ; « Confirmer ma commande » à 0 F.
- Fichiers modifiés : `compositions_repository.dart`, `compositions_page.dart`, `save_composition_button.dart`, `composition_name_dialog.dart`, `dish_review_sheet.dart`, `dish_reviews_sheet.dart`, `rating_stars.dart` (nouveaux), constructeur, commandes, paiement, navigation, session, tests.
- API / tables / événements modifiés : utilise les notes par plat, `/me/compositions`, `rating` et le moyen de paiement `free` du Core API.
- Tests effectués et résultats : `flutter test` 715 réussis, 4 ignorés ; analyse sans erreur ni avertissement.
- Tests non effectués : téléphone réel, navigateur, API en ligne, lecteur d'écran.
- Décisions prises : le bouton d'enregistrement est absent quand on modifie un article du panier ; pas de fusion si la composition a changé sur un autre appareil.
- Incohérences / risques connus : à publier après le backend. Une commande à 0 F ne se confirme pas si la liste des moyens de paiement ne charge pas.
- Prochaine tâche recommandée : dérouler la recette `docs/testing/RECETTE_LOT2_NOTES_COMPOSITIONS_COUPONS.md` du dossier principal sur un téléphone.

# Créneaux selon la capacité et choix de la cuisine — 2026-12-29

- Date : 2026-12-29.
- Périmètre : Express CLIENT, branche locale `feat/lot1-creneaux-cuisine`.
- Objectif du lot : montrer les plages réellement possibles et proposer une autre cuisine avec son nouveau total.
- Fonctionnalités réellement terminées : « Dès que possible » ou plage de 30 minutes, aux heures de la cuisine ; plages relues à l'ouverture, au retour dans l'app, au devis expiré et après un refus ; carte « autre cuisine » avec prix, frais, écart, total et allergènes ; accord du client obligatoire.
- Fichiers modifiés : `availability.dart`, `cart_controller.dart`, `slot_picker.dart` (nouveau), commande, panier, paiement, tests.
- API / tables / événements modifiés : utilise `POST /checkout/availability`, `slot` et `kitchenId` du devis, `slotLabel` des commandes.
- Tests effectués et résultats : `flutter test` 679 réussis, 4 ignorés ; analyse sans erreur ni avertissement.
- Tests non effectués : téléphone réel, API en ligne, lecteur d'écran.
- Décisions prises : le panier garde les plats de la cuisine de l'adresse, le serveur traduit les lignes.
- Incohérences / risques connus : à publier après le backend. À 320 px et texte à 200 %, la carte d'adresse et les lignes d'articles débordent (défaut antérieur).
- Prochaine tâche recommandée : dérouler la recette `docs/testing/RECETTE_LOT1_CRENEAUX_CUISINE.md` du dossier principal sur un téléphone.

# Panier, adresse, paiement et devis — 2026-12-28

- Date : 2026-12-28.
- Périmètre : Express CLIENT.
- Objectif du lot : corriger les défauts de la recette du 20 décembre et de l’audit du 28.
- Fonctionnalités réellement terminées : un seul devis par choix d’adresse ; adresse gardée après une coupure ; retour au paiement ; minimum et devis expiré expliqués ; reprise d’une commande sans réponse ; erreurs en français près du champ.
- Fichiers modifiés : panier, catalogue, session, adresses, code de connexion, constructeurs, paiement, suivi, navigation et leurs tests.
- API / tables / événements modifiés : lecture du minimum de paiement renvoyé par le Core API.
- Tests effectués et résultats : `flutter test` 653 réussis, 4 ignorés ; analyse sans erreur ni avertissement ; builds web et APK de test réussis.
- Tests non effectués : téléphone réel, API en ligne.
- Décisions prises : commande bloquée tant que la zone n’est pas vérifiée, sans perdre l’adresse.
- Incohérences / risques connus : le minimum n’est annoncé qu’après le déploiement du backend.
- Prochaine tâche recommandée : déployer après le backend, puis rejouer la commande standard.

# Accueil et barre de navigation alignés sur la maquette du propriétaire — 2026-12-03

- Périmètre : Express CLIENT (accueil, barre d'onglets). Aucun backend ni contrat modifié.
- Fait : en-tête avec pastille orange (sac), « Miadounou » orange 22 px et slogan « Bon goût, partout avec vous ! » ; ville à droite sans la légende « Livraison à » (frais et délai restent dans le libellé lecteur d'écran et la feuille de zone). Bannière : titre 20 px sur une ligne, bouton « Commander » plein encre d'action, texte blanc (5,9:1). Catégories de l'accueil en icônes orange sur disque pêche (`CategoryBubble(asIcon: true)`, icône déduite du slug/nom ; la recherche garde les photos). Barre d'onglets en capsule blanche flottante, panier central en disque orange surélevé avec badge rouge.
- Points de pagination rétablis à la demande du propriétaire (03/12) : la photo reste fixe, le texte défile (jusqu'à 3 plats composables, nom du plat sous le titre, « Commander » ouvre ce plat), points centrés en bas, pager ajustable au lecteur d'écran.
- Écarts volontaires avec la maquette : pas de note ★ sur les cartes (aucune note dans les données, rien d'inventé) ; pas de violet (hors palette) ; dégradé de bannière en orange profond sous le texte (blanc illisible sur l'orange vif de la maquette).
- Tests : `flutter test --no-pub` 443 réussis, 4 ignorés ; `flutter analyze lib` sans erreur ni avertissement. Captures comparées à la maquette à 390 px et 320 px ×1,3.
- Non vérifié : appareil réel, accueil branché sur l'API.

# Bannière d'accueil « Compose ton repas » : photo du poulet — 2026-12-03

- Périmètre : Express CLIENT (accueil). Aucun backend ni contrat modifié. Demande du propriétaire : mettre sa photo retouchée dans la bannière ; choix « bannière fixe ».
- Fait : nouvel asset `assets/images/compose-banner-chicken.webp` (carte seule, 1546×617, coins comblés) ; constante `AppImages.composeBanner`. La bannière n'est plus un carrousel de 3 plats (photo ronde, points, swipe) : photo fixe en fond, bol à 60 % de la largeur qui déborde à droite, orange profond `primaryDeep` plein sous toute la colonne de texte (blanc à 4,54:1 mesuré), « Composer » ouvre le premier plat composable. La colonne de texte s'élargit avec le texte agrandi (min. 130 dp × échelle, max. 75 %).
- Tests : `test/all_screens_smoke_test.dart` et tests accueil/a11y réussis ; captures de rendu à 375 px, 320 px ×1,3 et ×2,0, 768 px (bouton entier à 320 px ×1,3, aucune exception à ×2,0).
- Non vérifié : appareil réel et accueil branché sur l'API (backend non lancé pendant ce lot).

# Vérification de tous les écrans — 2026-12-02

- Périmètre : Express CLIENT (navigation, tous les écrans). Aucun backend ni contrat modifié.
- Inventaire : 40 routes nommées dans `lib/nav.dart`, toutes avec un écran (plus `/paiement-demo`, redirection historique vers `/paiement`) ; les écrans de devis gâteau s'ouvrent depuis `/cake-builder`. Chaque écran a un point d'entrée dans l'app, sauf `/langue` : l'app est en français seul et la langue reste masquée du Compte (décision antérieure, test « account hides features that are not ready for launch »). La production branche uniquement les dépôts HTTP réels (`main.dart`) ; aucune donnée de démonstration dans `lib/`.
- Nouveau test `test/all_screens_smoke_test.dart` : 39 routes ouvertes par le vrai routeur, client connecté, données de test, à 390 px et à 320 px avec texte 130 % (78 cas). Contrôles : aucune exception ni débordement, pas de « Page introuvable », pas de redirection inattendue.
- Corrigé : accueil, bannière « Compose ton repas » à 320 px et texte 130 % : le bouton « Composer » débordait de 2 px (titre sur 2 lignes et sous-titre sur 2 lignes). Le sous-titre tient désormais sur une ligne (`lib/features/home/home_page.dart`).
- Limites : test de rendu, pas de parcours bout en bout ; les écrans qui appellent l'API directement (avis, carte) y affichent leur état d'erreur, faute de serveur ; non vérifié sur appareil réel ni contre l'API hébergée.

# Compte client : changement de téléphone/e-mail et photo de profil — 2026-12-02

- Périmètre : Express CLIENT (profil, compte) ; Core API (nouveaux endpoints, voir `../backend/docs/PROJECT_STATE.md`). Demande du propriétaire du 02/12 (« Both »).
- Fait :
  - Profil : téléphone et e-mail avec « Modifier », ou « Ajouter » s'ils manquent. Nouvel écran `ContactChangePage` (`/profil/contact?canal=email|sms`, route protégée) : saisie du nouveau contact, code envoyé à celui-ci, compte à rebours (`expiresIn`), « Encore n essais » puis blocage après 5, renvoi après 30 s, autre coordonnée. Rien n'est enregistré avant la confirmation (`POST /me/contact/otp/request` puis `/verify`). Une coordonnée déjà utilisée affiche le message du serveur.
  - Photo de profil : « Ajouter / Changer la photo » (galerie, 1024 px, JPEG/PNG) et « Retirer » sur le profil ; `UserAvatar` affiche la photo par lien signé court sur le profil et l'en-tête du compte, ou les initiales à défaut ou en cas d'erreur. Rien n'est mis en cache par l'app.
  - En-tête du compte : l'e-mail s'affiche quand le compte n'a pas de téléphone (la ligne était vide).
  - `HttpAuthRepository` : lecture du profil unifiée (`_profile`), `avatarFileId` lu partout ; `uploadCustomerPhoto(bytes, kind:)`.
- Fichiers modifiés : lib/core/models/order_models.dart, lib/core/repositories/{repositories,http_repositories,http_api_client}.dart, lib/core/state/session_controller.dart, lib/features/account/{settings_pages,account_page}.dart, lib/nav.dart, test/fixtures/mock_repositories.dart, test/account_security_test.dart, docs/API.md. Créés : lib/features/account/{contact_change_page,user_avatar}.dart.
- Tests : `flutter test --no-pub` 360 réussis, 4 ignorés (nouveaux : endpoints et corps du changement de contact et de la photo, parcours complet du changement d'e-mail avec essai faux, actions du profil, retrait de la photo, écran de changement à 320 px et texte 130 %) ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : sélecteur de photos sur appareil réel, affichage d'une vraie photo depuis le stockage, appels réels à l'API hébergée (migration à déployer d'abord).

# Compte client : déconnexion, inscription reprise, profil, OTP, appareils connectés — 2026-12-02

- Périmètre : Express CLIENT (auth, profil, compte, sécurité). Aucun backend, contrat API ni dépendance modifié ; `GET /me/sessions` et `DELETE /me/sessions/:id` existaient et sont désormais utilisés. Design : `docs/superpowers/specs/2026-12-02-compte-client-design.md` (approche A choisie par le propriétaire).
- Fait :
  - Déconnexion : l'appareil push (`DELETE /devices/current`) est supprimé avant la révocation de session, avec le jeton d'accès (avant, la requête partait sans jeton et était refusée en 401 ; seule la suppression locale du jeton FCM coupait les push). Attente plafonnée à 5 s ; les données sont masquées immédiatement.
  - Inscription abandonnée après l'OTP : au lancement, un compte connecté sans nom reprend sur `/inscription` (`SessionController.launchLocation`).
  - Profil : nom validé comme à l'inscription (2 à 100 caractères, comme le serveur) ; téléphone et e-mail affichés comme identifiants vérifiés en lecture seule, seulement s'ils existent (plus de champ « E-mail (optionnel) » ni de téléphone vide) ; enregistrer sans changement ne fait pas d'appel ; l'erreur affiche la cause. `updateProfile` n'accepte plus que le nom.
  - OTP : `expiresIn` du serveur conservé (`otpExpiresAt`) et affiché en compte à rebours ; une fois expiré, « Vérifier » est désactivé et « Renvoyer le code » ouvert. Les 5 essais par code du serveur sont reflétés : « Encore n essais », puis « Trop d’essais pour ce code » et saisie bloquée jusqu'au renvoi. Les règles serveur ne changent pas.
  - Nouvel écran « Appareils connectés » (`/confidentialite/appareils`, route protégée), accessible depuis Confidentialité : liste des sessions actives, badge « Cet appareil », déconnexion d'un autre appareil confirmée, déconnexion de celui-ci par le parcours normal, états chargement, erreur avec « Réessayer », tirer pour rafraîchir, double tap bloqué.
  - Journaux : les messages d'erreur de session, stockage, adresses, zones et push ne s'affichent plus qu'en mode debug (`kDebugMode`).
  - Code mort retiré : interrupteur SMS local jamais enregistré (le backend annonce `sms: false`), `notifSms`, `notifEmail`, `setNotificationPrefs`, `shareUsageData` (et la phrase de Confidentialité qui renvoyait à ce réglage inexistant), extension `FirstOrNullExt` (fournie par Dart 3).
- Fichiers modifiés : lib/core/state/session_controller.dart, lib/core/session/session_persistence.dart, lib/core/repositories/{repositories,http_repositories}.dart, lib/core/models/order_models.dart, lib/features/account/settings_pages.dart, lib/features/auth/otp_page.dart, lib/features/startup/splash_page.dart, lib/features/catalog/product_detail_page.dart (import inutile), lib/nav.dart, test/fixtures/mock_repositories.dart, test/{auth_flow,auth_lifecycle,push_notifications}_test.dart. Créés : lib/features/account/sessions_page.dart, test/account_security_test.dart, docs/superpowers/specs/2026-12-02-compte-client-design.md.
- Tests : `flutter test --no-pub` 355 réussis, 4 ignorés (15 nouveaux : déconnexion authentifiée, reprise d'inscription, validité OTP, OTP expiré, limite de 5 essais, profil, appareils connectés en liste/déconnexion/hors ligne/endpoints/route protégée, profil/appareils/code à 320 px et texte 130 %) ; `flutter analyze` sans erreur ni avertissement.
- Non fait (besoins backend, à valider) : avatar (`avatarFileId` + `PATCH /me` + URL signée) ; changement de téléphone/e-mail (OTP sur le nouveau contact, unicité, audit) ; nom d'appareil dans les sessions (le backend ne stocke que les dates).
- Non vérifié : rendu sur appareil réel, appel réel à l'API hébergée, VoiceOver/TalkBack.

# Food Builder : refonte de l'interface — 2026-12-01

- Périmètre : Express CLIENT (Food Builder). Moteur conservé : `FoodBuilderController`, `ModifierChoices`, modèles, panier et appels API ne sont pas modifiés ; aucun backend, contrat, route ni dépendance changé.
- Fait :
  - Vue découpée en widgets `lib/features/builder/widgets/` : progression segmentée (les segments terminés ramènent à l'étape, la légende annonce l'étape suivante), hero du plat (photo, nom, description, prix de départ, temps, badge ; sans photo, pas de faux visuel), bandeau de composition sur les étapes intermédiaires (vignettes réelles des choix) qui ouvre un panneau « Ta composition ».
  - Rendu selon la forme des données : options avec photo en cartes (grille 2 colonnes, 3 au-delà de 560 px), choix multiples sans photo en chips légères (raisons de blocage et allergènes écrits sous le groupe), extras multiples en lignes avec − n + et total de l'extra. Ligne de règle par groupe (Obligatoire/Facultatif, min/max réels, « Encore n », « n restants », « Maximum atteint »).
  - Étape finale : retraits, niveau de piment segmenté, préférences, instructions (160 caractères, compteur visible), puis « Vérifie ta composition » avec liens « Modifier » par groupe ; allergènes déclarés sans garantie d'absence de traces.
  - Barre d'action : total indicatif animé, « n × prix unitaire », CTA qui guide vers le choix manquant (étape puis défilement) au lieu de rester grisé ; désactivé seulement pendant l'envoi, produit indisponible ou commande impossible. Mode édition signalé (« Modifier ton plat », « Tu modifies l'article de ton panier »).
- Tests : `test/food_builder_premium_ui_test.dart` (6 tests : cartes, indisponible, chips/limite/incompatibilité, guidage du CTA, panneau, liens Modifier, progression, panier, allergènes, 360×640 à 100 % et 140 %). Suite complète : 341 réussis, 4 ignorés ; tests existants du builder inchangés et verts. `flutter analyze` : aucune erreur ni avertissement.
- Non fait / limites : pas d'image composite du repas (aucun asset ne le permet, choix assumé) ; titres d'étapes = titres du catalogue (« Personnalisation » quand une étape regroupe plusieurs groupes) ; les widgets d'option écoutent tout le contrôleur (listes courtes, à cibler avec `select` si un catalogue a des dizaines d'options).
- Non vérifié : rendu sur appareil réel, TalkBack/VoiceOver, clavier physique sur le web.

# Revue HIG : onglets, démarrage, contraste de la bannière — 2026-11-27

- Périmètre : Express CLIENT (navigation, démarrage, accueil). Aucun backend, contrat API ni dépendance modifié ; chemins de routes inchangés.
- Fait :
  - Onglets en `StatefulShellRoute.indexedStack` : chaque onglet garde sa pile et son défilement ; `/catalogue` et `/recherche` appartiennent à Explorer, la barre d'onglets reste visible en parcourant la carte ; toucher l'onglet actif ramène à sa racine.
  - Démarrage : un client qui revient entre dès la session lue (plus de 1,6 s imposées) ; l'animation complète reste au premier lancement. Délai max 6 s par minuteur annulable.
  - Bannière « Compose ton repas » : orange profond `#D93D12` sous toute la colonne de texte (blanc 4,54:1 au lieu de 3,48:1 sur `#F45116`).
  - Onglets : ternaire de graisse mort retiré.
- Tests : `flutter test` 335 réussis, 4 ignorés (nouveau test dans `navigation_test.dart` : pile conservée par onglet, retour à la racine) ; `flutter analyze` sans erreur ni avertissement.
- Non fait : mode sombre (décision « interface toujours claire » maintenue) ; disque du Panier et libellés d'onglets à 11 pt (points moyens de la revue) ; fiche produit et tunnel de commande restent plein écran sans barre d'onglets (choix volontaire).
- Non vérifié : rendu sur appareil, retour par balayage iOS dans les piles d'onglets.

# Release Android signée, accessibilité du parcours d'achat, recette de lancement — 2026-11-26

- Périmètre : Express CLIENT (Android, widgets partagés, connexion). Audit : `../docs/audit-complet/` (T06, T12, T05/T11).
- Fait :
  - Release Android refusée sans `android/key.properties` (plus de repli silencieux sur la clé de debug) ; builds debug inchangés. Procédure : `docs/RELEASE_ANDROID.md`.
  - `test/a11y_purchase_flow_test.dart` : accueil, explorer, catalogue, recherche, fiche produit, panier, connexion et zone passent les règles Flutter de cible tactile (48 dp), de libellé et de contraste.
  - Corrections trouvées par ce test : bouton « Ajouter » des cartes produit et sélecteur SMS/e-mail de la connexion passés de 44 à 48 dp (zone tactile seulement, dessin inchangé) ; mot « EXPRESS » du logo en corail sombre `AppColors.action` (3,1:1 → 6,1:1 sur le fond crème).
  - Liste de recette à cocher : `docs/testing/RECETTE_LANCEMENT.md`.
- Limite du test : sur l'écran de connexion, l'échantillonneur de contraste de Flutter mesure ~1,3:1 sur le mot « EXPRESS » quelle que soit sa couleur ; ce contrôle y est remplacé par un calcul exact des couleurs du logo.
- Tests : `flutter test` 314 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement ; `./gradlew :app:assembleRelease --dry-run` échoue avec le message attendu sans `key.properties`, `assembleDebug --dry-run` réussit.
- Non fait : clé de publication (à créer par le propriétaire) ; écrans checkout, paiement et suivi non couverts par le test d'accessibilité (dépendances HTTP) ; TalkBack et texte à 200 % sur appareil (liste de recette).

# Rappels et abonnements retirés, délai de suppression — 2026-11-26

- Périmètre : Express CLIENT (compte, navigation, confidentialité). Audit : `../docs/audit-complet/` (T07, T08, T09). Décisions du propriétaire du 26/11.
- Fait : entrées « Abonnements repas » et « Rappels repas » retirées du compte, routes `/repas-programmes` et `/abonnements` supprimées (page introuvable), pages et widgets privés associés supprimés de `feature_pages.dart`. Le dialogue de suppression du compte annonce « traitée sous 30 jours ».
- Conservé : contrôleur, dépôt, modèles et doublures de test des repas programmés et abonnements (code mort côté écran, à retirer dans un lot dédié) ; endpoints et données backend.
- Tests : `navigation_test` (entrées absentes ; retour d'une page de fonction testé sur l'assistant budget), `privacy_test` (délai affiché) ; `flutter analyze` sans erreur ni avertissement ; suite complète (voir PR).
- Non vérifié : rendu à l'écran.

# Passe « unslop » : graisses, accent et libellés — 2026-11-25

- Date : 2026-11-25.
- Périmètre : Express CLIENT, interface. Aucun backend, contrat API, route ni dépendance modifié.
- Objectif du lot : finition ciblée après audit des captures (palette, police et mise en page conservées).
- Fonctionnalités réellement terminées :
  - Graisses : 700/800 ramenées à 600 dans `theme.dart` et les écrans (titres, boutons, puces, onglets) ; `titleMedium` sans espacement négatif.
  - Badges produit (Populaire, Nouveau, Best-seller, Offre) dans un seul style encre ; le vert « succès » n'est plus détourné.
  - Corail réservé à l'action principale et à l'état en cours : « Composable » des cartes, icônes des lignes du compte (`AppMenuTile`, sans carré pêche par défaut), suppléments du Food Builder, « Modifier » et « Vider » du panier passent en texte ou gris secondaire.
  - Compte : cartes de stats sans icône décorative (libellé + chiffre).
  - Libellés : « Voir tout » partout, recherche « Rechercher un plat », statut « En cours » sans points de suspension.
  - Suivi : pastille de statut en double retirée de l'en-tête « Progression ».
- Fichiers modifiés : lib/theme.dart, lib/shared/widgets/{product_widgets,brand_widgets,app_state_views}.dart, lib/features/account/account_page.dart, lib/features/cart/cart_page.dart, lib/features/builder/food_builder_page.dart, lib/features/home/home_page.dart, lib/features/orders/order_tracking_page.dart, et les écrans dont seule la graisse a changé ; `dart format` a aussi reformaté sans changement de code lib/core/maps/maps_repository.dart, lib/core/repositories/http_api_client.dart, lib/core/state/{order,session}_controller.dart, lib/shared/widgets/choice_tile.dart.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : `flutter test --no-pub` +305 ~4, tous réussis ; `flutter analyze` sans erreur ni warning ; 63 captures sans exception ni débordement, comparées avant/après (accueil, catalogue, compte, suivi, panier, builder).
- Tests non effectués : appareil réel, texte agrandi, lecteur d'écran.
- Décisions prises : couleurs AGENTS.md et Manrope conservées ; corail = action principale ou étape en cours.
- Incohérences / risques connus : les puces de filtre sélectionnées restent en corail plein.
- Correctif (25/11) : la note client du panier passe en gris secondaire.
- Prochaine tâche recommandée : relecture sur appareil.

# Allergènes facultatifs — 2026-11-24

- Date : 2026-11-24.
- Périmètre : Express CLIENT (fiche produit, ajout rapide, cartes, notes de provenance) ; règle commune AGENTS.md.
- Objectif du lot : décision du propriétaire du 24/11 — information facultative, aucune mention quand rien n'est déclaré.
- Fonctionnalités réellement terminées : fiche produit et ajout rapide n'affichent un encadré « Allergènes » (liste seule) que si des allergènes sont déclarés ; plus de « Allergènes à confirmer », « non vérifiés », « non renseignées » ni phrase sur les traces ; ligne allergènes retirée des cartes et des notes de provenance (la ligne « Stock TEST » reste).
- Fichiers modifiés : lib/features/catalog/product_detail_page.dart, lib/features/cart/quick_add_sheet.dart, lib/shared/widgets/data_notices.dart, lib/core/models/data_provenance.dart, test/allergen_display_test.dart (nouveau), test/customer_wording_test.dart, test/traceability_states_ui_test.dart, test/data_traceability_test.dart, AGENTS.md, ce journal.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : nouveaux et anciens tests vus en échec puis verts (4 fichiers, 29 tests) ; suite complète `flutter test --no-pub` : +301 ~4, tous réussis ; `flutter analyze` sans erreur ni avertissement.
- Tests non effectués : appareil réel ; vérification visuelle.
- Décisions prises : cette entrée n'est pas commitée (le fichier porte l'entrée non enregistrée du lot « Premium Cream » du 21/11).
- Incohérences / risques connus : obligation légale éventuelle non vérifiée pour la Côte d'Ivoire, risque accepté par le propriétaire.
- Correctif de relecture (24/11) : la phrase sur les traces retirée du récapitulatif du Food Builder et de la fiche « Allergènes » des réglages (« Les allergènes déclarés par la cuisine sont indiqués sur chaque plat. ») ; test `test/allergen_wording_test.dart` qui interdit ces phrases dans `lib/` ; `flutter test` +302 ~4 tous réussis, analyze propre.
- Prochaine tâche recommandée : enregistrer le lot « Premium Cream » en attente.

# Finition des états et des écrans non capturés (Premium Cream, lot 2) — 2026-11-21

- Date : 2026-11-21.
- Périmètre : Express CLIENT, interface. Aucun backend, contrat API ni dépendance modifié.
- Objectif du lot : passe de finition (impeccable polish) sur les états vide, chargement, erreur, et sur 16 écrans jamais capturés.
- Fonctionnalités réellement terminées :
  - Panier : avant la première réponse, la page était vide ; elle montre maintenant des cartes de chargement. Erreur de synchronisation en encadré.
  - Devis gâteau : erreur en encadré, état vide et invité en message d'état, pagination masquée quand il n'y a qu'une page, texte d'introduction en gris secondaire.
  - Avis : erreur de chargement en encadré.
  - Profil à compléter (invité) : message d'explication + bouton, au lieu d'un bouton seul collé aux bords.
  - `AppStateMessage` : bouton d'action au moins 220 px de large, s'élargit au lieu de couper son libellé sur deux lignes (« Choisir une autre zone »).
  - `AppNotice` (ton info) : fond crème au lieu d'un voile gris.
  - Champs : le libellé flottant n'est en corail que pendant la saisie, en rouge en cas d'erreur (régression du lot du 20/11 corrigée).
  - Nouvelle adresse : espace entre le bouton de carte désactivé et sa phrase d'aide.
  - Bug : `ProfileSetupPage` créait ses contrôleurs dans `dispose()` si la page était fermée avant son premier affichage (lecture d'un contexte détruit) ; création déplacée dans `initState`.
- Fichiers modifiés : lib/theme.dart, lib/shared/widgets/app_state_views.dart, lib/features/cart/cart_sync_panel.dart, lib/features/builder/cake_quotes_page.dart, lib/features/support/reviews_page.dart, lib/features/auth/profile_setup_page.dart, lib/features/address/addresses_page.dart, test/redesign_capture_test.dart (16 captures ajoutées, fournisseurs `SupportController` et `HttpApiClient` hors ligne).
- Tests effectués et résultats : `flutter test` 297 réussis, 4 ignorés, 0 échec ; `flutter analyze` sans erreur ni warning ; 63 captures sans exception ni débordement.
- Tests non effectués : appareil réel, texte agrandi, lecteur d'écran ; liste de devis gâteau remplie et formulaire de devis non capturés (pas de serveur dans les captures).
- Prochaine tâche recommandée : relecture sur appareil ; écrans du parcours de devis gâteau avec des données.

# Montée en gamme visuelle « Premium Cream » (système de design) — 2026-11-20

- Date : 2026-11-20.
- Périmètre : Express CLIENT, interface. Aucun backend, contrat API, route ni dépendance modifié.
- Objectif du lot : audit des 47 écrans capturés (grille Apple HIG) et corrections centralisées.
- Fonctionnalités réellement terminées :
  - `lib/theme.dart` : échelle typographique explicite et documentée (titre de page 26, section 20, carte 17, corps 15–16, légende 13, libellé ≥ 12) au lieu des tailles Material par défaut ; espacement des lettres neutre sur le texte courant (les légendes paraissaient espacées) ; boutons pleins, contour et `FilledButton` à la même hauteur (54) et même forme ; zone tactile 44×44 minimum pour les boutons texte et icône ; thèmes centraux ajoutés : radio, case, interrupteur, `ListTile`, menu, dialogue (titre/texte), sélecteurs date/heure, champs (libellé flottant, aide, erreur, icônes) ; ombre « raised » adoucie (10 % → 8 %).
  - Icônes : variantes `_rounded` remplacées par la famille standard/outlined déjà majoritaire (39 usages).
  - Heures : un seul format « 22h48 » partout (`Formatters.time`) ; le suivi affichait « 10:48 PM » dans certains contextes.
  - Fidélité : cercle décoratif retiré de la carte de points.
- Fichiers modifiés : lib/theme.dart, lib/features/account/rewards_page.dart, lib/features/orders/{order_tracking_page,delivery_map,delivery_proof_card}.dart, lib/shared/widgets/data_notices.dart, ~20 fichiers pour le nom des icônes, test/redesign_capture_test.dart (dossier de sortie configurable `CAPTURE_DIR`), test/catalog_builder_fixes_test.dart, test/catalog_operations_test.dart (icônes), test/payment_channels_test.dart (attente du réajustement de liste avant le tap).
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : `flutter test` 297 réussis, 4 ignorés, 0 échec ; `flutter analyze` sans erreur ni warning (infos de dépréciation préexistantes) ; 47 captures avant/après (320, 390, 768 px) sans exception ni débordement.
- Tests non effectués : appareil Android/iOS réel, texte système agrandi, lecteur d'écran ; constructeur de gâteau, assistance et avis non capturés.
- Décisions prises : couleurs AGENTS.md conservées (fond #FFF9F5) ; « Premium Cream » appliqué par la typographie, les composants et la retenue plutôt que par une nouvelle palette.
- Incohérences / risques connus : texte courant passé de 14 à 15 et légendes de 12 à 13 : les écrans non capturés peuvent couper un texte plus tôt.
- Prochaine tâche recommandée : relecture sur appareil avec texte agrandi ; captures du constructeur de gâteau et de l'assistance.

# Correction « bottom overflowed » du squelette de chargement — 2026-11-20

- Date : 2026-11-20.
- Périmètre : Express CLIENT, interface.
- Objectif du lot : supprimer l'erreur « A RenderFlex overflowed … on the bottom » relevée dans la console Flutter Web (105 à 198 px).
- Fonctionnalités réellement terminées : `CatalogSkeleton` (13 usages) ne déborde plus quand la hauteur disponible est courte : les cartes en trop sont rognées (`SingleChildScrollView` non défilable) ; dans une liste il garde sa hauteur naturelle.
- Fichiers modifiés : lib/shared/widgets/app_state_views.dart, test/catalog_skeleton_overflow_test.dart (nouveau), ce journal.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : nouveau test vu en échec sans le correctif (débordement de 336 px) puis en succès ; `flutter test` 297 réussis, 4 ignorés, 0 échec ; `flutter analyze lib` sans erreur ni warning.
- Tests non effectués : contrôle visuel après correctif dans le navigateur (volet fermé pendant la vérification) ; autres débordements éventuels sur d'autres écrans non recherchés.
- Décisions prises : correction dans le widget partagé plutôt qu'à chaque écran appelant.
- Incohérences / risques connus : aucun connu.
- Prochaine tâche recommandée : parcourir les écrans en petite hauteur (paysage, clavier ouvert) pour repérer d'autres débordements.

# Motion et micro-interactions Express — 2026-11-20

- Date : 2026-11-20.
- Périmètre : Express CLIENT, interface uniquement (aucune logique métier, route ou API touchée).
- Objectif du lot : compléter le système d'animations existant (`lib/shared/widgets/motion.dart`) sans le dupliquer.
- Déjà en place avant ce lot et conservé : jetons `AppMotion`, apparitions en cascade `EntranceGroup`/`EntranceItem` (11 écrans), `PressableScale` sur les cartes, squelettes pulsés `SkeletonBox`, cœur favori animé, pilule d'onglet animée, `AnimatedSwitcher` des quantités ; transitions natives (prédictif/fade-forwards Android, Cupertino iOS) pour les routes poussées.
- Fonctionnalités réellement terminées :
  - `PopIn` (nouveau, motion.dart) : petit rebond d'apparition, rejoué à chaque changement de clé.
  - Barre d'onglets : l'icône sélectionnée et le compteur du panier « popent » à chaque changement.
  - Transitions : onglets en fade-through (fondu + zoom 0,98→1) ; fiche produit et configurateur en fondu + montée légère (axe vertical), sortie accélérée.
  - `AppStateMessage` (36 usages : vides, erreurs, hors ligne) apparaît en cascade au lieu de surgir.
  - Toutes ces animations respectent « réduire les animations » du système.
- Fichiers modifiés : lib/shared/widgets/motion.dart, lib/shared/widgets/app_state_views.dart, lib/features/shell/app_shell.dart, lib/nav.dart, ce journal.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : `flutter analyze` 0 erreur/0 warning (84 infos de dépréciation préexistantes, identique avant/après) ; `flutter test` 295 réussis, 4 ignorés, 0 échec.
- Tests non effectués : aucun essai visuel sur appareil ou émulateur ; fluidité (60 fps) non mesurée.
- Décisions prises : pas de `flutter_animate` ni `lottie` (les API natives suffisent, aucune dépendance ajoutée) ; pas de Hero produit→fiche dans ce lot (cartes et fiche à aligner d'abord, non évalué) ; snackbars, bottom sheets et erreurs de champs gardent les animations Material natives. Le skill figma-use-motion ne s'applique qu'à des fichiers Figma, pas au code Flutter.
- Incohérences / risques connus : aucun connu.
- Prochaine tâche recommandée : vérifier sur appareil, puis si souhaité un vrai shimmer en balayage pour `SkeletonBox` et un fondu loading→contenu sur l'accueil.

# Correction des 6 constats de l'audit Express — 2026-11-20

- Date : 2026-11-20.
- Périmètre : Express CLIENT (branche `fix/audit-express-20261120`, 5 commits, non fusionnée ni poussée).
- Objectif du lot : corriger les constats de l'audit du même jour.
- Fonctionnalités réellement terminées :
  - « Idées selon mon budget » : « Ajouter » passe par `QuickAddSheet.show` (épuisé, gâteau, configurateur, choix obligatoire, tailles).
  - Page Préférences alimentaires retirée (route `/preferences-alimentaires`, page, état en mémoire) : jamais reliée ni stockée, et sans champ backend.
  - Commande de groupe, commande vocale et parrainage retirés d'Express (pages, routes `/commande-groupe`, `/commande-vocale`, `/parrainage`, méthodes de dépôt, modèles, faux dépôts, test) : ~765 lignes. Décision explicite du propriétaire, malgré la règle « ne pas supprimer un module » : les endpoints backend `/group-orders` et `/assistant/interpret` restent en place. Les anciens liens affichent désormais « Page introuvable » au lieu de rediriger vers le compte.
  - `DemoOrder` renommé `CustomerOrder` ; `CustomerOrder.fromJson` tolère un statut paiement/production/livraison inconnu (`unknown`) au lieu de planter.
  - Les commentaires qui citaient `docs/audits/EXPRESS_UI_TEST_20261117.md` (absent) ont disparu avec les routes retirées.
  - iOS : identifiant `com.mycompany.CounterApp` → `com.miadounou.express` (aligné sur Android) ; nom affiché « Dreamflow » → « Miadounou Express » ; procédure `GoogleService-Info.plist` documentée dans docs/FCM_SETUP.md.
- Fichiers modifiés : lib/nav.dart, lib/features/upcoming/feature_pages.dart, lib/features/account/{settings_pages,rewards_page}.dart, lib/core/state/{session_controller,engagement_controller}.dart, lib/core/models/{engagement_models,order_models}.dart, lib/core/repositories/{repositories,http_repositories}.dart et 12 fichiers renommage, test/{navigation,http_api_repositories,paydunya}_test.dart, test/fixtures/mock_repositories.dart, ios/Runner.xcodeproj/project.pbxproj, ios/Runner/Info.plist, docs/FCM_SETUP.md, docs/superpowers/{specs,plans}/2026-11-20-ajout-panier-budget*.md.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : nouveaux tests vus en échec puis en succès (fenêtre de choix des idées budget ; statuts inconnus). `flutter analyze` 0 erreur/0 warning (84 infos de dépréciation préexistantes) ; `flutter test` 295 réussis, 4 ignorés, 0 échec.
- Tests non effectués : aucune compilation iOS (pas de Xcode ici) ni Android ; aucun essai sur appareil ; push iOS non testable tant que le fichier Firebase manque.
- Décisions prises : retrait plutôt que branchement des préférences alimentaires ; suppression côté Express seulement du code groupe/vocal/parrainage ; nom `CustomerOrder`.
- Incohérences / risques connus : changer l'identifiant iOS impose une app iOS Firebase et un profil de signature Apple pour `com.miadounou.express` ; un `GoogleService-Info.plist` ajouté dans Xcode sera référencé par le projet alors qu'il est ignoré par Git (chaque poste devra le fournir).
- Prochaine tâche recommandée : fournir `GoogleService-Info.plist`, compiler sur iPhone, puis fusionner la branche.

# Audit du code Express (analyse seule) — 2026-11-20

- Date : 2026-11-20.
- Périmètre : Express CLIENT, lecture du code uniquement (anciens rapports ignorés à la demande du propriétaire).
- Objectif du lot : repérer bugs, écrans incomplets ou non reliés, fonctions inachevées.
- Fonctionnalités réellement terminées : aucune (analyse, aucun code modifié).
- Fichiers modifiés : ce journal uniquement.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : flutter analyze 0 erreur/0 warning (84 infos de dépréciation `package:flutter/material.dart` → `material_ui`) ; flutter test 294 réussis, 4 ignorés (captures opt-in, tests live), 0 échec. Comparaison des 61+ appels HTTP d'Express avec les routes NestJS : tous existent côté backend.
- Tests non effectués : aucun lancement sur appareil, aucun appel réel à l'API, iOS non construit.
- Constats principaux : (1) « Idées selon mon budget » (`_addProduct`, lib/features/upcoming/feature_pages.dart) ajoute un produit sans taille, sans vérifier disponibilité, gâteau ni choix obligatoire — contrairement à `QuickAddSheet.show` ; (2) `DietPreferencesPage` (route /preferences-alimentaires) n'est reliée à aucun écran et ses choix restent en mémoire, jamais envoyés ni utilisés ; (3) commande de groupe, commande vocale et parrainage redirigés vers le compte : ~400 lignes et méthodes de dépôt mortes ; (4) iOS sans GoogleService-Info.plist : pas de notifications push sur iPhone ; (5) `DemoOrder` nomme les vraies commandes et `DemoOrder.fromJson` (servi seulement par un test) plante sur un statut inconnu ; (6) nav.dart cite docs/audits/EXPRESS_UI_TEST_20261117.md, absent du dépôt.
- Décisions prises : aucune.
- Incohérences / risques connus : voir constats.
- Prochaine tâche recommandée : corriger le constat (1), puis trancher le sort des préférences alimentaires et du code mort.

# Personnalisation des plats — mise en production et données — 2026-11-17

- Date : 2026-11-17.
- Périmètre : TRANSVERSE (Core API, Express, Admin) — exploitation, aucun code modifié dans ce lot.
- Objectif du lot : rendre cohérents le code déployé, la base de production et le catalogue après le chantier « personnalisation des plats ».
- Fonctionnalités réellement terminées :
  - Branches `feat/personnalisation-plats` fusionnées (avance rapide) dans `main` des dépôts backend (389b12e), express (19680c7) et admin (3d37167), poussées sur GitHub ; branches locales supprimées. Le `main` backend embarque aussi le commit 2a7bff2 (script de retrait de l'étiquette stock-test) qui n'avait jamais été poussé.
  - Migration `202611160001_removable_ingredients` appliquée sur la base Render (`prisma migrate deploy`) : colonne `products."removableIngredients" JSONB NOT NULL DEFAULT '[]'`.
  - API redéployée automatiquement par Render (déploiement dep-dbua2ku1egvs739gkcf0, live) ; le catalogue public expose `removableIngredients`.
  - Ingrédients à retirer renseignés pour 28 plats d'après leur description (écriture directe en base, avant le déploiement : pas d'entrée d'audit ni de nouvelle version pour ces 28). Liste : `docs/catalogue/ingredients-retirables-2026-11-17.json` (racine du projet).
  - 15 plats dont le groupe « Personnalisation » contenait des options « Sans … » convertis via l'API admin (PATCH configuration, motif « Conversion des options « Sans … » en ingrédients à retirer », 15 entrées d'audit, version 2 → 3) : les « Sans X » deviennent l'ingrédient retirable « X » ; « Sauce à part » reste une option ; groupe supprimé s'il devient vide. Total : 43 plats avec ingrédients à retirer, plus aucune option « Sans … » en doublon (hors niveau de piment et « Sans sauce »).
- Fichiers modifiés : ce journal uniquement.
- API / tables / événements modifiés : table `products` (colonne ajoutée et données) ; aucun changement de contrat dans ce lot.
- Tests effectués et résultats : suites complètes sur l'état fusionné — backend 617 tests (608 réussis, 0 échec, 9 ignorés), Express 276 réussis, Admin 312 réussis ; vérifications en production : colonne présente, 85 plats, 43 avec liste, 15 entrées d'audit, API `/health/ready` 200.
- Tests non effectués : aucune commande de bout en bout passée en production avec quantité/retrait ; nouvelles versions d'Express (mobile) et d'Admin (Flutter Web) non reconstruites ni publiées ; aucun contrôle visuel sur appareil réel.
- Décisions prises : les 15 plats à « Personnalisation » n'ont pas reçu de liste avant le déploiement (éviter les doublons et ne pas retirer la fonction au code alors en ligne) ; conversion faite après déploiement, via l'API pour l'audit. Les listes sont déduites des descriptions et doivent être relues par la cuisine.
- Incohérences / risques connus : paniers en cours contenant une ancienne option « Sans … » convertie peuvent être refusés au paiement (le client devra recomposer le plat) ; les 28 listes écrites directement n'ont pas de trace d'audit ; les 15 plats convertis restent « prix à valider / allergènes non vérifiés » comme avant la conversion.
- Prochaine tâche recommandée : reconstruire et publier l'admin Flutter Web et l'application Express, puis passer une commande réelle avec quantité, retrait et groupe conditionnel ; faire relire les listes d'ingrédients par la cuisine.

# Personnalisation des plats, correctifs de revue finale (Express) — 2026-11-17

- Date : 2026-11-17.
- Périmètre : Express CLIENT, branche feat/personnalisation-plats, constats 1 et 4 de la revue finale.
- Fonctionnalités réellement terminées : un plat avec ingrédients retirables mais sans groupe est « personnalisable » (décodeur) et s'ouvre dans le configurateur (ajout rapide, fiche, `_addProduct`) ; le transfert vers une autre cuisine refuse une ligne avec retraits ; un modificateur ou retrait historique malformé est ignoré au lieu de casser la commande.
- Fichiers modifiés : lib/core/repositories/catalog_decoder.dart, lib/core/state/cart_controller.dart, lib/core/models/order_models.dart, lib/features/builder/food_builder_page.dart ; tests : personnalisation_models_test, cart_zone_fixes_test, food_builder_personnalisation_test.
- Tests effectués et résultats : flutter analyze 0 erreur/0 warning (infos de dépréciation préexistantes) ; flutter test 0 échec.
- Prochaine tâche recommandée : fusion de la branche après relecture.

# Personnalisation des plats, lot Express — 2026-11-17

- Date : 2026-11-17.
- Périmètre : Express CLIENT uniquement (branche feat/personnalisation-plats, tâches 6 à 9, commits f973a1c..HEAD).
- Objectif du lot : permettre au client de composer un plat avec quantités par option, groupes conditionnels et ingrédients retirables, et afficher ces choix dans le panier, la commande et l'historique.
- Fonctionnalités réellement terminées : modèles quantités/conditions/ingrédients retirables et décodage du catalogue ; moteur de choix (compteurs, visibilité conditionnelle, réapplication des défauts des groupes révélés) ; configurateur avec compteurs, groupes conditionnels, retraits, ajout rapide et récapitulatif ; fonction partagée modifierLabel ("2× Fromage" / "Fromage") utilisée par le récapitulatif et le panier ; CartItem.summaryLine affiche quantités et "Sans X" ; OrderItem décode modifiers (quantity, lineDelta) et removals, les instantanés anciens (sans quantity/removals) donnent quantité 1, aucun retrait, affichage inchangé.
- Fichiers modifiés : lib/core/models/{cart_models,catalog_models,modifier_choices,order_models}.dart ; lib/core/repositories/{catalog_decoder,http_repositories}.dart ; lib/features/builder/{food_builder_controller,food_builder_page}.dart ; lib/features/cart/quick_add_sheet.dart ; test/{personnalisation_models,modifier_choices_quantities,food_builder_personnalisation,personnalisation_display}_test.dart.
- API / tables / événements modifiés : aucun côté Express ; consomme les champs quantity/lineDelta/removals des lignes de commande exposés par le Core API (lot backend de la même branche).
- Tests effectués et résultats : flutter analyze 0 erreur/0 warning (82 infos de dépréciation préexistantes) ; flutter test 272 réussis, 4 ignorés, 0 échec ; personnalisation_display_test 5/5 (rouge constaté avant implémentation).
- Tests non effectués : aucune vérification visuelle ni sur appareil ; aucun test de bout en bout contre un Core API en marche.
- Décisions prises : format monétaire existant de l'app conservé ("+ 1 000 FCFA"). Le texte de détail d'une commande reste celui fourni par le serveur (déjà formaté avec "2×" et "Sans"), les listes structurées sont décodées en plus.
- Incohérences / risques connus : Admin pas encore mis à jour ; migration backend non appliquée à aucune base de données.
- Prochaine tâche recommandée : lot Admin (admin/) puis application de la migration et test de bout en bout sur un environnement de test.

# Vérification des builds Android — 2026-10-14 (en cours)

- Date : 2026-10-14 (Africa/Lagos).
- Périmètre : Express/Dely Android ; Admin prototype Web sans dossier android.
- Objectif du lot : vérifier la compilation native après Flutter 3.47.7 et corriger les prérequis bloquants constatés.
- Fonctionnalités réellement terminées : wrappers Express/Dely passés de Gradle 8.13 à 8.14.3, minimum Flutter 8.14.0 respecté ; AGP 8.11.1/Kotlin 2.2.20/Java 17 conservés (minimums compatibles). Support coreLibraryDesugaring et desugar_jdk_libs 2.1.4 ajouté dans Express selon le README du plugin flutter_local_notifications 19.5.0. Permission Internet ajoutée au manifeste principal Dely pour l'API en release. Limites Gradle adaptées à la machine de 8 Go : heap 3 Go, metaspace 1 Go, code cache 256 Mo, 2 workers, parallel=false, daemon Kotlin 768 Mo. Flags de compatibilité DSL/Kotlin générés par Flutter conservés.
- Fichiers modifiés : express/android/gradle/wrapper/gradle-wrapper.properties, dely/android/gradle/wrapper/gradle-wrapper.properties ; express/android/gradle.properties, dely/android/gradle.properties ; express/android/app/build.gradle ; dely/android/app/src/main/AndroidManifest.xml. Wrapper Dely régénéré automatiquement par Flutter si manquant. Journal verbose local ignoré : express/.dart_tool/android-debug-build.log.
- API / tables / événements modifiés : aucun ; Dart et backend inchangés.
- Tests effectués et résultats : flutter doctor -v confirme SDK Android 36.1.0, NDK 27.0.12077973 disponible, JDK 17.0.16, Flutter 3.47.7. Première tentative Dely échouée sur un conflit d'écriture du plugin SDK Gradle (builds lancés en parallèle) ; première Express échouée sur Gradle 8.13 inférieur au minimum 8.14.0. Après correction, plugin Gradle Flutter compilé/réutilisé, validation versions et configuration Android Express franchies ; build debug Express encore en cours, aucun APK déclaré réussi à ce stade.
- Diagnostic local : Windows indique 8 073 Mo de RAM, 520 Mo disponibles / charge 93 % lors du diagnostic ; ancien Gradle autorisait heap 8 Go + metaspace 4 Go. Tentatives silencieuses interrompues, daemons arrêtés, relance verbose avec limites mémoire et compilation en série. Ne pas lancer simultanément les deux premiers builds utilisant C:\flutter pour éviter le conflit sur le plugin partagé.
- Tests non effectués : APK debug final validé, release, signature d'artefact, installation/lancement sur appareil, E2E backend/Mapbox. Aucun appareil Android connecté ; Admin n'a pas de cible Android et n'en reçoit pas une implicitement.
- Décisions prises : corrections minimales, aucune désactivation des contrôles de compatibilité. Pas de migration AGP 9/Kotlin 2.3 imposée malgré les avertissements de support futur. Pas de modification des applicationId ni d'ajout de secrets. Keystores de production non présents dans les emplacements attendus ; aucune publication prévue.
- Incohérences / risques connus : compilation finale toujours en cours, aucune réussite native inventée. Doctor signale des licences Android partiellement non acceptées et deux adb ; les composants nécessaires déjà installés sont utilisés. Jetons Mapbox vides ; valeurs API locales ne valent pas configuration serveur pour téléphone réel. Identité Android Dely historique com.mycompany.CounterApp conservée.
- Prochaine étape : finir Express debug, compiler Dely seule, vérifier les APK produits et consigner les résultats ; tester release si la chaîne debug aboutit.

# Mise à jour Flutter des trois projets — 2026-10-14

- Date : 2026-10-14 (Africa/Lagos).
- Périmètre : TRANSVERSE outillage Flutter — Express CLIENT, Dely LIVREUR, Admin prototype Flutter Web.
- Objectif du lot : mettre à jour le SDK commun et aligner les trois applications, en conservant leurs fonctionnalités et le backend central.
- Fonctionnalités réellement terminées : SDK Windows C:\flutter passé de Flutter 3.35.5/Dart 3.9.2 à Flutter 3.47.7 stable/Dart 3.13.5 (révision abaf9c523780a608bd46686fd5e53740a07077f8). Suivi origin/stable du dépôt officiel rétabli ; identité de cache « unknown source » sauvegardée puis régénérée. Trois .fvmrc fixés à 3.47.7 ; trois pubspec exigent Dart ^3.13.5 et Flutter >=3.47.7 ; dépendances résolues et lockfiles valides.
- Corrections nécessaires constatées pendant la validation : Dely avait un lockfile de 16 103 octets entièrement nuls (sauvegardé dans dely/.dart_tool/pubspec.lock.corrupt.pre-upgrade.bak puis régénéré). Fonctions privées de conversion Dely rendues accessibles aux modèles du même fichier ; argument authenticated:false ajouté au refresh public ; parenthèse manquante sur les gains et const ListView invalide des missions corrigés ; variable inutilisée supprimée. Express/Dely attendent le décodage du stream HTTP dans le try pour convertir ses erreurs réseau en erreurs métier lisibles, avec tests de régression. Pas de changement de comportement métier intentionnel, de contrat API ni de provider Maps.
- Fichiers modifiés : express/dely/admin : pubspec.yaml, pubspec.lock, .fvmrc et README.md ; admin/analysis_options.yaml (migration Flutter des exclusions générées) ; express/lib/core/repositories/http_api_client.dart et test/http_api_client_test.dart ; dely/lib/core/dely_api.dart, features/earnings/pages/earnings_page.dart, missions/pages/missions_page.dart, activity/pages/activity_page.dart et test/dely_api_test.dart ; .gitignore, docs/FLUTTER_TOOLCHAIN.md, docs/api/MAPBOX.md et ce journal.
- API / tables / événements modifiés : aucun. Backend NestJS inchangé ; Admin production reste la cible Next.js, le projet Flutter existant conserve son rôle de prototype.
- Tests effectués et résultats : flutter upgrade réussi et flutter doctor exécuté ; flutter pub get réussi dans les trois apps ; flutter analyze --no-pub --no-fatal-infos réussi dans les trois apps après corrections (0 erreur/warning ; 23 infos Express, 18 Dely, 4 Admin). Express : suite existante 18/18 + nouveau test HTTP ciblé 1/1, soit 19 tests distincts réussis ; Dely : 4/4 ; Admin : 17/17, soit 40 tests distincts au total. Tests HTTP avec doubles explicitement identifiés, pas d'appel réel Mapbox. Pinning et absence d'octets nuls dans les lockfiles vérifiés. git diff --check réussi sur les fichiers suivis du dépôt parent, dont le suivi reste limité par les exclusions préexistantes.
- Compilations Web : trois réussites avec flutter build web --no-pub --no-wasm-dry-run : Admin (171 s), Dely (138 s), Express (161 s, avec maps.defines.json local). La compilation Admin a émis un message non bloquant sur une famille CupertinoIcons absente (aucun usage CupertinoIcons direct dans admin/lib), et a produit build/web.
- Tests non effectués : builds Android/iOS, appareils physiques, E2E des trois apps, appels Mapbox réels, nouvelle suite backend (aucun code backend modifié).
- Décisions prises : même version stable exacte documentée dans chaque .fvmrc ; FVM facultatif, non installé par ce lot. Pas de mise à jour majeure imposée des packages applicatifs. Express/Admin conservent leurs versions applicatives verrouillées ; six dépendances SDK/test ajustées par pub get. Dely résout de nouveau ses packages dans les contraintes existantes, l'ancien lockfile étant illisible. Rendu Mapbox flutter_map conservé malgré le SDK plus récent.
- Incohérences / risques connus : Flutter Doctor détecte Android SDK 36.1.0 mais licences partiellement non acceptées et deux adb (Android/Sdk/platform-tools et C:\platform-tools). Visual Studio/C++ absent pour Windows Desktop, hors cible demandée. Informations lint restantes documentées, aucun succès natif inventé. Jetons Mapbox et périmètres toujours à renseigner par le propriétaire.
- Prochaine tâche recommandée : relancer les sessions Flutter/IDE pour charger le nouveau SDK ; valider la chaîne Android (licences/adb), puis builds et tests sur appareils ; renseigner et tester Mapbox séparément.

# Migration Mapbox — 2026-10-14

- Date : 2026-10-14 (Africa/Lagos).
- Périmètre : CLIENT Express + BACKEND Core API ; contrats communs préservés pour Admin/Dely.
- Objectif du lot : remplacer Google Maps à la demande explicite du propriétaire, sans reconstruire les apps et en laissant les jetons vides.
- Fonctionnalités réellement terminées : cartes d'adresses et de suivi remplacées par les tuiles Mapbox via flutter_map ; recherche Geocoding v6, sélection permanente d'adresse, reverse permanent conservant le pin exact ; Directions v5, distance/ETA estimées ; quotas, ownership, revalidation de mission/consentement et couverture serveur conservés. Google Maps SDK/loader/config natifs retirés, permissions GPS ponctuelles conservées. Attribution officielle Mapbox/OSM visible. Aucun jeton ajouté.
- Fichiers modifiés : backend/src/modules/maps/maps.service.ts, maps.dto.ts, src/config/env.validation.ts, docker-compose.yml, .env.example et .env local ; backend/test/maps.test.cjs ; express/pubspec.yaml+lock, lib/core/maps/*, address_map_picker.dart, addresses_page.dart, delivery_map.dart (remplace google_delivery_map.dart), order_tracking_page.dart, tests Maps, scripts Maps, configuration Android/iOS/Web et assets/maps ; docs/api/MAPBOX.md, ancien guide Google marqué historique, express/README.md, express/AGENTS.md, .gitignore.
- API / tables / événements modifiés : mêmes cinq routes /api/v1/client/maps, mêmes formats publics ; sessionToken UUID conservé pour compatibilité, sans facturation par session v6 ; placeId accepte les identifiants Mapbox encodés. Aucun changement de table, migration ou événement.
- Tests effectués et résultats : npm test : 156 tests, 155 réussis, 1 intégration PostgreSQL optionnelle ignorée ; flutter test : 18 réussis ; flutter analyze --no-fatal-infos : aucune erreur/warning, 16 infos préexistantes hors Maps ; npm run lint réussi ; Prettier vérifié ; script ConfigureOnly réussi et rejet explicite d'un secret sk. dans le frontend vérifié ; git diff --check réussi sur les fichiers suivis du dépôt parent (preuve limitée car certains dossiers sont ignorés).
- Tests non effectués : appels Mapbox réels/facturables, qualité géocodage dans la ville réelle, restrictions des jetons, rendu Android/iOS sur appareil et E2E commande-livraison. Compilation Web réussie (flutter build web --no-wasm-dry-run --dart-define-from-file=maps.defines.json). Smoke HTTP local : /api/v1/docs-json 200 avec cinq routes Maps, delivery/zones 200, coverage sans authentification 401.
- Décisions prises : rendu raster Mapbox multiplateforme avec Flutter existant (3.35.5) ; SDK officiel v3 exigeant une mise à niveau Flutter différé. Pas de 3D/offline/navigation vocale promis. Geocoding v6 plutôt que Search Box ; permanent=true pour résultats enregistrables, compte éligible et facturation à vérifier avant activation. Deux jetons dédiés, public Express et serveur Core API ; pays/style/profil configurables.
- Incohérences / risques connus : jetons Mapbox volontairement vides, périmètres réels toujours non renseignés ; aucun territoire inventé. Premier redémarrage API a échoué car Docker Desktop était arrêté ; Docker relancé, services PostgreSQL/Redis/MinIO rétablis avec volumes existants, API native relancée sur 127.0.0.1:3000 et smoke HTTP réussi. Build Docker historique non résolu (erreurs réseau npm), aucun déploiement production annoncé.
- Prochaine tâche recommandée : renseigner les jetons et périmètres réels, tester adresses locales et trajet réel avec consentement sur Android/iOS, puis valider restrictions et coûts Mapbox.

# MIADOUNOU EXPRESS — ÉTAT RÉEL DU PROJET

## Correctifs des cinq points Maps — 2026-10-14
- Date : 2026-10-14.
- Périmètre : CLIENT Express / Core API Maps / exécution locale.
- Objectif du lot : corriger les défauts de sélection et de routage, remettre les routes dans l'API exécutée et préparer une configuration réelle sans inventer de clés ou de périmètres.
- Fonctionnalités réellement terminées : nouvelle recherche invalidant immédiatement l'ancien repère et sa couverture ; résultat Places tardif ignoré ; itinéraire conservé si le même livreur bouge, invalidé si mission/livreur changent ou si consentement/statuts/GPS ne l'autorisent plus ; contexte de routage interne distinct du suivi public ; cinq routes Maps effectivement exposées sur 127.0.0.1:3000 ; clés factices remises à vide ; modèle des quatre zones desservies existantes et script de validation/application des périmètres.
- Fichiers modifiés : express/lib/features/address/address_map_picker.dart ; express/test/address_map_picker_test.dart ; express/pubspec.yaml et pubspec.lock ; express/.env.maps et fichiers locaux de configuration Web/Dart régénérés ; backend/src/modules/maps/maps.service.ts ; backend/src/modules/commerce/commerce.service.ts ; backend/src/main.ts ; backend/test/maps.test.cjs ; backend/test/commerce.test.cjs ; backend/scripts/configure-map-areas.cjs ; backend/scripts/start-local-api.ps1 ; backend/scripts/stop-local-api.ps1 ; backend/maps-delivery-areas.local.json ; backend/.env (clé Maps factice seulement) ; backend/Dockerfile ; .gitignore ; docs/api/GOOGLE_MAPS.md ; docs/testing/GOOGLE_MAPS_AUDIT_2026-10-14.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun endpoint, table, migration ou événement ajouté ; cinq endpoints Maps existants désormais exécutés localement. La méthode interne routingTracking fournit une identité mission/livreur qui n'apparaît pas dans le contrat public tracking. API_BIND_ADDRESS permet de limiter l'instance native à 127.0.0.1 ; valeur Docker par défaut conservée.
- Tests effectués et résultats : suite backend complète pendant le lot : 155 tests, 154 réussis, 0 échec, 1 PostgreSQL optionnel ignoré. Après les derniers ajustements, build TypeScript et lint réussis ; suites Commerce + Maps : 51/51 réussis, dont 12 Maps et une assertion de confidentialité du suivi public. Flutter : 17/17 réussis, dont le nouveau test widget avec SDK explicitement doublé ; analyze --no-pub --no-fatal-infos réussi, 0 erreur/avertissement et 16 informations préexistantes. Bootstrap Web : 7/7 réussis. Génération du modèle de quatre zones réussie ; modèle incomplet correctement refusé par --check avant toute écriture d'environnement. Scripts PowerShell validés ; identité du processus natif vérifiée avec les droits du lancement. HTTP final : delivery/zones 200 ; client/maps/coverage sans JWT 401 ; docs-json 200 avec cinq routes Maps. git diff --check réussi, sous la limite de provenance Git du dépôt parent déjà documentée.
- Tests non effectués : appels Google réels, cartographie visuelle avec une clé valide, couverture sur de vrais périmètres, E2E multi-applications, nouvelle compilation Web et builds Android/iOS. La suite backend complète n'a pas été répétée après l'ajout du bind local ; compilation, lint, suites ciblées et démarrage HTTP réel ont été vérifiés après cet ajout.
- Décisions prises : le propriétaire n'a pas fourni de clés valides ni de coordonnées/rayons (réponse « ok »). Les valeurs factices ont été retirées conformément à sa préférence initiale de laisser les variables vides. Les quatre zones du modèle proviennent de la base locale et peuvent être des zones du seed : aucun territoire de lancement ni rayon réel n'est déduit. Le script applique uniquement des périmètres complets, explicitement renseignés et correspondant à des zones desservies avec cuisine active.
- État d'exécution locale : deux constructions Docker ont échoué (ECONNRESET puis erreur npm « Exit handler never called »). La dépendance firebase-admin manque dans l'ancienne image, donc aucun mélange de fichiers nouveaux et dépendances anciennes n'a été effectué. Après vérification sur 3002, l'API Docker ancienne a été arrêtée et remplacée sur 3000 par le backend natif compilé/testé, lancé en fenêtre cachée et lié à 127.0.0.1. PostgreSQL/Redis et leurs données sont conservés. Le processus est enregistré dans backend/.tmp/local-api.json ; arrêt par scripts/stop-local-api.ps1, relance par scripts/start-local-api.ps1. La sonde temporaire 3002 a été arrêtée. Le retour à Docker demande l'arrêt du processus natif et une reconstruction réussie de l'image.
- Incohérences / risques connus : trois points fonctionnels sont corrigés (API, sélection, itinéraire). Les deux points d'activation restent en attente de vraies clés Google et de coordonnées/rayons validés ; un modèle et des variables vides ne constituent pas une couverture ou une intégration Google activée. Le cache npm Docker et ses retries sont améliorés, mais la reconstruction Docker n'a pas abouti. L'exécution native est un mode de développement temporaire, pas une validation de production.
- Prochaine tâche recommandée : remplir les clés dans backend/.env et express/.env.maps, compléter backend/maps-delivery-areas.local.json puis lancer configure-map-areas.cjs --check et configure-map-areas.cjs ; redémarrer l'API native pour charger l'environnement ; tester les parcours Google réels et sur appareils. Quand les téléchargements sont rétablis, reconstruire l'image Docker et revenir au lancement Compose documenté.

> Journal de progression destiné aux agents IA. **Ne pas confondre une fonctionnalité spécifiée avec une fonctionnalité implémentée.** Renseigner les états seulement après inspection du dépôt et tests.

## Architecture de référence
- Application client : Miadounou Express / Flutter.
- Application livreur : Miadounou Dely / Flutter.
- Administration : Miadounou Admin / Next.js en production ; Flutter Web possible pour une maquette Dreamflow.
- Backend mutualisé : NestJS / PostgreSQL + PostGIS / Redis / BullMQ.

## État à vérifier dans le code
| Domaine | État actuel | Commentaire / preuve |
|---|---|---|
| Client Flutter | À auditer | Pas de résultat de test établi ici |
| Dely Flutter | À auditer | Pas de résultat de test établi ici |
| Admin Web | À auditer | Pas de résultat de test établi ici |
| Backend NestJS | À auditer | Pas de résultat de test établi ici |
| Modèle PostgreSQL | À auditer | Pas de résultat de migration établi ici |
| Paiements réels | À auditer | Ne pas présumer activés |
| Géolocalisation réelle | À auditer | Ne pas présumer activée |
| Flux complet E2E | À auditer | Pas de validation de production établie ici |

## Dernier lot vérifié
- Date : 2026-10-10
- Périmètre : ADMIN / frontend Flutter Web de démonstration
- Objectif : livrer le Lot 6, audit, paramètres, permissions, états d’erreur et responsive.
- Réalisé : journal d’audit local pour les actions sensibles ; écran « Audit & sécurité » ; paramètres de notifications, actualisation et accessibilité ; simulation d’état hors ligne avec reprise ; affichage explicite des permissions limitées et du rôle/périmètre courant ; navigation et états vérifiés sur desktop et tablette.
- Fichiers modifiés : `admin/lib/main.dart`, `admin/test/widget_test.dart`, `docs/PROJECT_STATE.md`
- API/tables/événements : aucun changement ; les données restent des mocks locaux identifiés et synchronisés par `AdminStore`.
- Tests exécutés : `flutter --version` réussi (Flutter 3.35.5 / Dart 3.9.2), `dart format`, `flutter analyze --no-pub` sans problème, `flutter test --no-pub` avec 7 tests passants dont le parcours audit/permissions/erreurs, `flutter build web --no-pub` réussi, `git diff --check` réussi.
- Tests non effectués : aucun test backend, API réelle, paiement réel, WebSocket ou E2E multi-application ; hors périmètre de ce lot de prototype.
- Décisions validées : le frontend Admin reste une application Flutter Web de prototype dans `admin/`, avec une cible de production Next.js documentée par `AGENTS.md`. Le SDK Flutter est exécuté avec une configuration Git sûre temporaire pour `C:/flutter`, sans modification globale persistante.
- Risques / blocages : le build Web signale un avertissement non bloquant sur une police Cupertino non incluse et un dry-run WASM informatif ; aucune erreur de compilation. L’audit, les permissions, la reconnexion et les préférences restent simulés jusqu’à l’intégration du Core API/IAM.
- Prochaine tâche : audit de cohérence transverse et préparation de l’intégration API, sans présenter les mocks comme des événements réels.

## Dernière vérification backend
- Date : 2026-10-11
- Périmètre : BACKEND / NestJS, Prisma, Docker, worker et temps réel.
- Objectif : vérifier la chaîne d’infrastructure réellement démarrée et la couverture PostgreSQL concurrente avant de poursuivre l’intégration API.
- Réalisé : reconstruction et démarrage des services `migrate`, `api` et `worker` ; PostgreSQL, Redis et MinIO conservés ; migrations exécutées ; API et worker déclarés sains par Compose.
- Réalisé aussi : exécution du scénario PostgreSQL isolé sur la base `miadounou_test` au port local 5435, avec affectations, acceptations, remise OTP et retraits concurrents.
- Fichiers modifiés : `backend/docs/verification.md`, `docs/PROJECT_STATE.md`.
- API / tables / événements modifiés : aucun ; cette tranche est une vérification d’exécution.
- Tests exécutés : `npm run lint` réussi ; `npm test` avec 138 réussites et 1 test PostgreSQL optionnel ignoré ; `npm run test:infrastructure` avec 3 tests réussis ; `docker compose ps` avec API, worker, PostgreSQL, Redis et MinIO sains ; `powershell -ExecutionPolicy Bypass -File .\scripts\verify-native.ps1 -DatabaseOnly` avec 1 test PostgreSQL réussi, 0 échec, 0 ignoré.
- Tests non effectués : pas de prestataire de paiement réel, OTP/SMS réel, push réel ou cartographie réelle ; aucun E2E multi-application complet.
- Décisions : ne pas recréer de routes Admin déjà présentes ; poursuivre par une tranche d’intégration API typée et authentifiée.
- Risques : les conteneurs locaux sont démarrés ; les intégrations externes de paiement, OTP, push et cartographie restent non validées.
- Prochaine tâche : intégrer un premier client HTTP authentifié dans un frontend, après validation du contrat d’API et du fournisseur externe ciblé.

## Audit backend
- Date : 2026-10-12
- Périmètre : BACKEND / NestJS, Prisma, paiements, notifications, worker et infrastructure.
- Objectif du lot : établir l’état réel de préparation à la production, sans modifier le code métier.
- Fonctionnalités réellement terminées : audit statique et vérifications locales de compilation, tests, migrations, configuration et surface de déploiement.
- Fichiers modifiés : `docs/PROJECT_STATE.md` uniquement.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : `npm test` validé précédemment avec 142 tests, 141 réussis, 0 échec et 1 ignoré ; build et lint validés ; `npm ci --dry-run` à jour ; `npx prisma migrate status` exécuté sur PostgreSQL local ; audit npm bloqué par l’indisponibilité de l’endpoint advisory réseau.
- Tests non effectués : paiement/remboursement CinetPay réel, OTP/SMS Twilio réel, FCM réel, E2E Express–Dely–Admin en environnement staging, charge/concurrence PostgreSQL complète, restauration de sauvegarde et déploiement production.
- Décisions prises : le backend est classé **risqué / non prêt pour une production publique**. Le score d’audit est estimé à **58/100**.
- Incohérences / risques connus :
  - le remboursement réel est appelé avant la transaction d’idempotence dans `backend/src/modules/commerce/payments.ts`, ce qui expose à des appels externes doublés ou concurrents ;
  - l’annulation d’une commande déjà payée passe par un remboursement local `PENDING` sans appel fournisseur externe ;
  - les livraisons push bloquées en `PROCESSING` ne disposent pas d’un reaper/rejeu périodique visible ;
  - `NODE_ENV` n’accepte pas `staging`, et aucun pipeline CI/CD, TLS, sauvegarde/restauration, supervision ou antivirus n’est présent dans ce dépôt ;
  - le backend est ignoré par le dépôt Git parent (`.gitignore`), tandis que ce dépôt parent contient des changements non liés : la provenance et la reproductibilité d’une release ne sont pas fiables ;
  - `docs/verification.md` et le journal d’état ne reflètent pas encore toutes les intégrations ajoutées récemment (CinetPay, Twilio, FCM).
- Prochaine tâche recommandée : corriger le workflow de remboursement avec réservation/idempotence locale avant appel fournisseur, ajouter la reprise des livraisons push, puis établir un dépôt/pipeline de release isolé et un staging avec tests fournisseurs sandbox, sauvegarde/restauration et observabilité.

## Corrections de l’audit backend
- Date : 2026-10-12
- Périmètre : BACKEND / paiements, worker, notifications, stockage, configuration et CI.
- Objectif du lot : appliquer les corrections prioritaires de l’audit sans présenter les services externes comme validés.
- Fonctionnalités réellement terminées : remboursement réel persisté avant appel fournisseur et traité par queue idempotente ; reprise des remboursements et push bloqués ; migration `202610120006_refund_recovery` ; mode `staging` durci ; Swagger désactivable et interdit en déploiement ; scan antivirus HTTPS obligatoire hors développement ; workflow CI backend ; runbook de production.
- Fichiers modifiés : `backend/src/modules/commerce/payments.ts`, `backend/src/modules/commerce/commerce.service.ts`, `backend/src/infrastructure/queue/queue.service.ts`, `backend/worker/main.ts`, `backend/src/modules/notifications/notification.processor.ts`, `backend/src/modules/storage/storage.module.ts`, `backend/src/config/env.validation.ts`, `backend/src/main.ts`, `backend/docker/check-environment.cjs`, `backend/docker-compose.yml`, `backend/.env.example`, `backend/prisma/schema.prisma`, migration `backend/prisma/migrations/202610120006_refund_recovery/migration.sql`, documentation et `.github/workflows/backend.yml`.
- API / tables / événements modifiés : colonnes `Refund.attempt_count`, `Refund.last_error`, `Refund.updatedAt` et index de reprise ; queues BullMQ `payments` et reprise push ; aucun changement de route publique.
- Tests effectués et résultats : migration Prisma appliquée et base locale à jour ; build et lint réussis ; suite complète principale : 143 tests déclarés, code de sortie 0 ; suite commerce : 39 réussis ; identité + notifications : 26 réussis ; intégration HTTP/PostgreSQL/Redis : 14 réussis ; vérification de staging de configuration réussie.
- Tests non effectués : appel CinetPay/Twilio/FCM réel, scanner antivirus réel, E2E multi-applications staging, TLS, sauvegarde/restauration et supervision de production.
- Décisions prises : un remboursement externe est asynchrone et reste `PENDING` tant que le fournisseur n’a pas confirmé ; la clé fournisseur est dérivée de l’identifiant Refund et reste stable lors des retries.
- Incohérences / risques connus : la provenance Git du dossier reste à isoler du dépôt parent ; la CI est écrite mais n’est pas confirmée par une exécution distante ; le runbook ne provisionne pas l’infrastructure TLS/backup/monitoring.
- Prochaine tâche recommandée : configurer un staging réel avec secrets gérés, scanner antivirus, ingress TLS, sauvegardes restaurées et tests sandbox CinetPay/Twilio/Firebase ; puis exécuter la CI et l’E2E multi-applications.

## Dernière tranche Express
- Date : 2026-10-11
- Périmètre : EXPRESS / Flutter, suppression des données locales présentées comme opérationnelles.
- Objectif : raccorder les fonctions client couvertes par le Core API et rendre explicites les capacités non disponibles.
- Fonctionnalités réellement terminées : client HTTP partagé ; OTP/refresh ; zones/adresses ; panier/devis ; support ; lecture/actualisation des commandes ; favoris persistés ; notifications serveur et marquage lu ; compte fidélité, écritures et coupons personnels ; échange idempotent de `FREE_DELIVERY` ; profil limité au nom réellement éditable.
- Fichiers modifiés : repositories, modèles et contrôleurs Express, écrans compte/favoris/notifications, OTP, profil, README et journal projet.
- API / tables / événements modifiés : aucun backend ; consommation supplémentaire de `me/favorites`, `me/notifications`, `me/coupons`, `loyalty/account`, `loyalty/entries` et `loyalty/redeem`.
- Tests effectués : suite Flutter Express complète : 7 tests réussis, 0 échec ; `flutter analyze --no-pub` sans erreur (7 informations de style préexistantes) ; compilation Web `USE_DEMO_DATA=false` réussie après les nouveaux contrôleurs et modèles.
- Tests non effectués : paiement réel, création de commande payée, remboursements, push FCM réel, GPS/cartographie, stockage sécurisé des tokens et E2E Express ↔ API avec PostgreSQL réel.
- Décisions : le mode démonstration reste opt-in via `USE_DEMO_DATA=true` ; aucun ordre payé, paiement, parrainage, suppression/anonymisation ou récompense indisponible n’est simulé en mode réel ; l’e-mail/téléphone restent en lecture seule tant que le contrat Identity ne les autorise pas.
- Incohérences / risques : le fournisseur de paiement réel n’est pas choisi ; le parrainage, avis, groupes avec paiement partagé, abonnements facturés et commandes récurrentes n’ont pas de contrat opérationnel ; les préférences push/SMS/e-mail restent locales jusqu’à l’adaptateur de notifications et la persistance Identity.
- Prochaine tâche : choisir le fournisseur de paiement réel, puis implémenter `payment-intent → confirmation webhook → création de commande` et les E2E client/API.

## Journal des modifications
| Date | Lot | Livrable | Tests | Prochaine étape |
|---|---|---|---|---|
| — | Initialisation du journal | Modèle de suivi créé | Aucun test de code déclaré | Examiner les dossiers existants |
| 2026-10-10 | ADMIN Lot 1 | Shell responsive, sélecteur de cuisine, mode démo et header adaptatif | Formatage et diff statique réussis ; Flutter bloqué sans sortie | Rétablir Flutter puis vérifier dashboard sur desktop/tablette |
| 2026-10-10 | ADMIN Lot 2 | Commandes et KDS reliés par un store de démonstration partagé | Analyse, 3 tests widget et build Web réussis | Lot 3 : catalogue, Food Builder administratif, recettes et stocks |
| 2026-10-10 | ADMIN Lot 3 | Catalogue conservé, Food Builder administratif, recettes et stocks synchronisés | Analyse, 4 tests widget et build Web réussis | Lot 4 : livreurs, dispatch et finances |
| 2026-10-10 | ADMIN Lot 4 | Livreurs/conformité, dispatch affectable et finances transactionnelles reliés par le store partagé | Analyse, 5 tests widget et build Web réussis | Lot 5 : CRM, marketing, personnel et rapports |
| 2026-10-10 | ADMIN Lot 5 | CRM, campagnes marketing, personnel et rapports reliés au store partagé | Analyse, 6 tests widget et build Web réussis | Lot 6 : audit, paramètres, états d’erreur/permission et responsive |
| 2026-10-10 | ADMIN Lot 6 | Audit, paramètres, permissions explicites, état hors ligne récupérable et responsive vérifiés | Analyse, 7 tests widget et build Web réussis | Audit transverse et préparation de l’intégration API |
| 2026-10-11 | BACKEND Vérification infrastructure | API, worker, migrations, documents privés, outbox/temps réel et révocation vérifiés sur Docker local | Lint OK, 138 tests OK + 1 skip optionnel, 3 tests live OK | Intégration API typée ou couverture PostgreSQL concurrente |
| 2026-10-11 | BACKEND PostgreSQL concurrence | Affectations, offres, remise OTP et retraits concurrents exécutés sur PostgreSQL isolé | `verify-native.ps1 -DatabaseOnly` : 1 réussi, 0 échec, 0 ignoré | Intégration HTTP authentifiée d’un frontend |
| 2026-10-11 | EXPRESS HTTP tranche 1 | OTP, refresh, zones, adresses, panier, devis, support et lecture des commandes reliés au Core API | Suite Flutter Express : 6 réussis, 0 échec ; build Web OK | Fournisseur de paiement réel et confirmation serveur |
| 2026-10-11 | EXPRESS suppression des démos restantes | Favoris, notifications, fidélité/coupons et profils explicitement reliés ou bloqués selon le contrat backend | Suite Flutter Express : 7 réussis, 0 échec ; analyse sans erreur ; build Web `USE_DEMO_DATA=false` OK | Paiement réel, notifications push et E2E multi-applications |
| 2026-10-11 | TRANSVERSE intégrations réelles — tranche 1 | Adaptateur CinetPay checkout/vérification, remboursement via endpoint fournisseur configuré, Twilio OTP, stockage des tokens push + worker FCM HTTP v1, tracking Express `/orders/:id/tracking` et ouverture Maps pour une position GPS autorisée | Backend `npm test` : 138 réussites, 1 test PostgreSQL optionnel ignoré ; `npm run build` réussi ; génération Prisma réussie ; vérification Flutter après ajout de `url_launcher` interrompue sans diagnostic exploitable par le processus Flutter | Fournir les secrets de staging, URL webhook HTTPS, projet Firebase/service account, clés Twilio et endpoint de remboursement approuvé ; brancher le flux GPS réel Dely et effectuer les E2E multi-applications |
| 2026-10-11 | EXPRESS FCM client | Services Firebase Core/Messaging, permissions contextuelles, token par installation avec refresh/logout, handler foreground/background/terminated, routage sécurisé, centre unread/read-all et payloads worker normalisés | `flutter pub get` réussi ; `dart format` réussi ; `flutter analyze --no-pub` : 0 erreur, 15 informations ; `flutter test --no-pub` : 7 tests réussis ; build Web interrompu après dry-run WASM réussi, sans erreur de compilation retournée | Ajouter les configurations Firebase natives par environnement, VAPID Web si nécessaire et exécuter les tests foreground/background/terminated sur appareils réels |

## Dernier lot — FCM client (2026-10-11)

Date : 2026-10-11  
Périmètre : CLIENT / Flutter Express + Core API + worker  
Objectif du lot : appliquer le prompt architectural FCM sans créer de système d’envoi indépendant.

Fonctionnalités réellement terminées : modules `lib/core/notifications/` (`notification_service`, parser, router, permissions, local service, token service, modèles/constants) ; Firebase initialisation avec handler background et flux foreground/opened/initial ; synchronisation device après authentification, refresh token et déconnexion ; actions contextuelles dans l’écran Notifications ; unread count et read-all côté API et interface ; payloads worker standardisés et dépourvus de secrets.

API / tables / événements : `PushToken` enrichi (`installationId`, `app`, `deviceName`, `appVersion`, `locale`) ; migration `202610110004_fcm_device_contract` ; `POST /devices/register`, `PUT /devices/token`, `DELETE /devices/current`, `GET /notifications/unread-count`, `PATCH /notifications/read-all` ; événements worker convertis en codes FCM (`ORDER_CONFIRMED`, `ORDER_READY`, `DRIVER_ASSIGNED`, etc.).

Fichiers modifiés : `express/pubspec.yaml`, `express/pubspec.lock`, `express/lib/core/notifications/*`, `express/lib/main.dart`, session/repositories/controllers/écran Notifications, backend customers/schema/migration et `backend/worker/main.ts`. Guide : `express/docs/FCM_SETUP.md`.

Décisions : les credentials Firebase Admin restent côté worker ; les credentials Firebase client natifs/VAPID sont fournis par environnement et ne sont pas inventés dans le dépôt ; les notifications transactionnelles restent distinctes des préférences marketing ; FCM ne transporte pas le GPS continu.

Incohérences / risques : sans `google-services.json`, `GoogleService-Info.plist` ou options Web du projet Firebase, l’initialisation échoue proprement et FCM reste désactivé ; le build Web complet a été interrompu après une compilation très longue, tandis que l’analyse et les tests passent ; tests sur appareils physiques, permission refusée, background et terminated restent à exécuter.

## Dernier lot — intégrations externes réelles (2026-10-11)

Date : 2026-10-11  
Périmètre : TRANSVERSE — Core API, worker, Express  
Objectif du lot : remplacer les points de démonstration paiement/SMS/push et exposer le suivi GPS autorisé sans présenter de données fictives comme réelles.

Fonctionnalités réellement terminées :
- CinetPay : création d’un checkout XOF, URL HTTPS renvoyée au client, vérification serveur de la transaction, webhook idempotent, contrôle montant/devise et transition atomique commande/stock/production/ledger.
- Remboursement : appel obligatoire à `CINETPAY_REFUND_URL` en environnement réel, avec idempotency key ; absence de configuration ou réponse non réussie = échec fermé / remboursement `PENDING`, jamais un succès local inventé.
- SMS OTP : adaptateur Twilio configurable, avec conservation du webhook HTTPS générique pour les environnements qui l’utilisent.
- FCM : modèle `push_tokens`, endpoints d’enregistrement/suppression, authentification OAuth service account sans secret dans le dépôt, envoi worker et suppression des tokens invalides.
- GPS/cartographie : lecture Core API du point du coursier avec consentement, mission active et fraîcheur de cinq minutes ; Express affiche l’état et propose l’ouverture de la position autorisée dans Google Maps. Le backend Dely possède déjà l’endpoint de remontée GPS protégé par consentement.

Fichiers modifiés : `backend/src/modules/commerce/payment-provider.ts`, `backend/src/modules/commerce/payments.ts`, `backend/src/modules/commerce/commerce.service.ts`, `backend/src/modules/commerce/commerce.controller.ts`, `backend/src/modules/identity/otp-delivery.ts`, `backend/src/infrastructure/notifications/*`, `backend/worker/main.ts`, `backend/src/config/env.validation.ts`, `backend/prisma/schema.prisma`, migration `backend/prisma/migrations/202610110003_real_integrations/migration.sql`, `backend/docker-compose.yml`, repositories/modèles/écrans Express et `backend/src/modules/commerce/README.md`.

API / tables / événements modifiés : `PaymentIntent.checkout_url`, `PaymentIntent.provider_payload`, table `push_tokens`, `POST /payments/webhooks/cinetpay`, `POST /me/push-tokens`, `DELETE /me/push-tokens`, création de commande avec `paymentMethod: cinetpay`.

Tests effectués et résultats : `npx prisma generate` réussi ; `npm run build` réussi ; `npm run lint` réussi ; `npm test` réussi avec 138 tests, 1 test PostgreSQL optionnel ignoré ; `npx prisma migrate deploy` réussi sur la base locale ; `flutter pub get` réussi et `dart format` réussi sur les fichiers Express modifiés. La suite Flutter Express précédente reste à 7 tests réussis.  
Tests non effectués : appel CinetPay/Twilio/FCM réel faute de secrets et comptes fournis ; application de la migration sur une base staging ; webhook HTTPS public ; E2E Express ↔ backend ↔ prestataire ↔ worker ↔ Dely ; `flutter analyze`/build final, l’analyse est restée bloquée sur « Analyzing express... » puis a été interrompue. La migration a été appliquée uniquement à la base locale configurée sur `127.0.0.1:5434`.

Décisions prises : CinetPay est l’adaptateur XOF retenu pour cette tranche ; les secrets sont uniquement des variables d’environnement ; le remboursement reste un contrat fournisseur explicite car un transfert sortant n’est pas automatiquement équivalent à une annulation de paiement ; le mode mock demeure disponible uniquement en développement/test.

Incohérences / risques connus : Firebase mobile n’est pas encore initialisé dans les deux applications Flutter, donc aucun token FCM réel n’est actuellement enregistré par les apps ; Dely reste majoritairement en interface locale et doit brancher son GPS natif sur `POST /driver/deliveries/:id/location` avec un identifiant de mission réel ; `CINETPAY_REFUND_URL` doit être fourni et audité par l’opérateur ; le test de concurrence PostgreSQL dépend toujours d’un environnement disponible.

Prochaine tâche recommandée : appliquer la migration sur staging, fournir les secrets non persistés, connecter Firebase/Twilio/CinetPay en sandbox, puis réaliser l’E2E de paiement confirmé → KDS → dispatch → remontée GPS → suivi Express → remboursement.

## Dernier lot — socle backend FCM Phase 1 (2026-10-12)

Date : 2026-10-12  
Périmètre : BACKEND uniquement — Core API, Prisma, Redis/BullMQ et worker  
Objectif du lot : construire le socle FCM central sans modifier les frontends.

Fonctionnalités réellement terminées : registre multi-appareils réassignable depuis le JWT ; migration du stockage `push_tokens` vers `device_registrations` ; enums `AppType`, `DevicePlatform`, priorité, canal et statut de delivery ; notification idempotente ; `NotificationDelivery` par appareil ; queue BullMQ `notifications` ; processor avec claim atomique, retry, erreurs permanentes/temporaires et désactivation des tokens invalides ; provider abstrait `PushProvider` ; `FirebasePushProvider` basé sur le SDK officiel `firebase-admin` et ADC ; endpoints appareils/centre de notifications/broadcast Admin ; réutilisation des préférences JSON existantes et de l’audit RBAC existant.

Fichiers principaux : `backend/prisma/schema.prisma`, migration `backend/prisma/migrations/202610110005_notification_foundation/migration.sql`, `backend/src/modules/notifications/*`, `backend/src/infrastructure/notifications/firebase/firebase-push.provider.ts`, `backend/src/infrastructure/queue/queue.service.ts`, `backend/worker/main.ts`, `backend/package.json`, `backend/package-lock.json`, `backend/test/notifications.test.cjs`, `backend/src/modules/notifications/README.md`.

API / tables / événements modifiés : table `device_registrations`, `Notification` enrichie, table `NotificationDelivery`, queue Redis `notifications`, routes `/devices/*`, `/notifications/*`, `/admin/notifications/broadcast`. Les alias `/me/notifications` et `/me/push-tokens` sont conservés.

Tests effectués et résultats : migration locale `202610110005_notification_foundation` déployée avec succès ; `npm run build` réussi ; `npm test` réussi avec 141 tests, 0 échec et 1 test PostgreSQL optionnel ignoré ; tests Phase 1 dédiés : 3 réussis ; installation de `firebase-admin` réussie, audit npm sans vulnérabilité signalée.

Tests non effectués : envoi Firebase réel sans credentials de staging/prod ; test de concurrence PostgreSQL spécifique aux devices/deliveries ; broadcast HTTP authentifié avec un vrai compte Admin ; E2E multi-applications.

Décisions prises : conservation des routes historiques ; aucune seconde solution RBAC ; les préférences de notification existantes sur `User` sont réutilisées ; le SDK Admin et les credentials restent strictement dans l’infrastructure backend ; FCM reste un canal et WebSocket reste responsable du temps réel opérationnel.

Incohérences / risques connus : le test PostgreSQL concurrent existant est toujours optionnel ; les credentials Firebase, le projet par environnement et les permissions IAM doivent être fournis hors dépôt ; l’obtention d’un succès Firebase ne garantit pas l’affichage sur l’appareil ; les handlers métier spécialisés pour tous les événements de la Phase 2 ne sont pas encore branchés.

Prochaine tâche recommandée : configurer Firebase par environnement, exécuter les tests d’intégration devices/deliveries sur PostgreSQL et Redis, puis brancher progressivement les handlers `OrderConfirmed`, `PaymentSuccess`, `DriverAssigned` et `DeliveryCompleted` sur le routing multi-app.

## Mise à jour de vérification — FCM client (2026-10-11)

Tests effectués et résultats : la suite backend finale reste à `138` réussites, `0` échec et `1` test PostgreSQL optionnel ignoré ; `flutter analyze --no-pub` sur Express termine avec `0` erreur et `15` informations de style ; `flutter test --no-pub` termine avec `7` tests réussis ; `flutter pub get` et `dart format` réussissent. Le build Web complet a été interrompu après le dry-run WASM, sans diagnostic de compilation retourné.

État réel : le contrat FCM, l’enregistrement multi-appareils, le refresh/suppression des tokens, les parcours foreground/background/terminated et le routage sécurisé sont implémentés. La livraison FCM réelle reste conditionnée à la configuration Firebase de chaque environnement (`google-services.json`, `GoogleService-Info.plist`, VAPID Web si utilisé), aux secrets Admin côté worker et à des essais sur appareils physiques.

## Vérification fonctionnelle — Express (2026-10-12)

Date : 2026-10-12  
Périmètre : CLIENT / `express/` Flutter  
Objectif : vérifier l’implémentation et l’opérationnalité réelle des fonctionnalités Express, sans modifier le code applicatif.

Fonctionnalités effectivement raccordées au Core API en mode `USE_DEMO_DATA=false` : catalogue public, recherche, OTP/refresh, profil limité au nom/e-mail autorisé, zones, adresses, panier serveur authentifié, devis checkout, favoris, notifications/read-all, fidélité/coupons, support, lecture des commandes, actualisation du statut et tracking GPS autorisé, création de commande suivie d’un payment-intent CinetPay.

Fonctionnalités partielles ou non opérationnelles :
- le paiement réel est codé côté client mais non validé en environnement fournisseur ; l’interface garde des libellés `simulation`/`DemoDataBadge` même en mode réel et le parcours dépend d’un backend/staging CinetPay configuré ;
- le Food Builder ne reçoit pas les `modifierGroups` depuis `HttpCatalogRepository` (ils sont forcés à une liste vide) ; le configurateur réel ne couvre donc pas la personnalisation serveur complète ;
- le Cake Builder est local et affiche une demande de devis de démonstration, sans endpoint ; les avis sont également locaux ;
- groupe avec paiement partagé, repas programmés, abonnements, assistant IA et commande vocale sont des écrans locaux ; ils ne consomment pas les contrats backend existants ;
- les préférences push/SMS/e-mail, le parrainage, l’anonymisation/suppression et l’export ne sont pas persistés par contrat client ;
- FCM est intégré dans le code mais désactivé sans configurations Firebase natives/VAPID ; aucun fichier `google-services.json` ou `GoogleService-Info.plist` n’est présent et aucun appareil réel n’a été testé ;
- les coordonnées GPS d’une adresse sont modélisées mais ne sont pas remappées par `HttpDeliveryRepository._addressFromJson`; seule la position de coursier du tracking est exploitée ;
- onboarding, langue, zone, session et panier invité sont en mémoire/local UI ; les tokens d’accès/refresh ne sont pas conservés dans un stockage sécurisé et la session ne survit pas au redémarrage.

Fichiers inspectés : `express/lib/main.dart`, `express/lib/core/config/app_environment.dart`, `express/lib/core/repositories/http_api_client.dart`, `express/lib/core/repositories/http_repositories.dart`, contrôleurs d’état, écrans checkout/builder/orders/support/account, configuration FCM et plateformes Android/iOS.

Tests effectués et résultats : inventaire statique, analyse des routes et contrats backend, scan des démos/points bloqués ; 2 fichiers de tests Flutter contenant 7 tests repository. `flutter analyze --no-pub`, `flutter test --no-pub`, `dart format --output=none --set-exit-if-changed` et `flutter --version` ont été lancés mais le processus Flutter/Dart est resté silencieux et a été interrompu après plus d’une minute ; aucun résultat vert ne doit donc être déclaré pour cette session. Aucun serveur Core API n’écoutait sur le port local 3000 au moment du contrôle.

Tests non effectués : tests widget/integration/E2E, build Web/Android/iOS de cette session, paiement CinetPay réel, FCM sur appareils physiques, GPS Dely→Core→Express, parcours réseau faible/hors-ligne et vérification de chaque plateforme native.

État : Express n’est pas entièrement opérationnel. Le socle commerce HTTP est avancé, mais l’application reste un mélange de fonctionnalités réelles, de fonctionnalités partielles et de démonstrations explicites. Aucun fichier frontend Express n’a été modifié pendant cet audit.

Prochaine tâche recommandée : corriger le contrat de personnalisation produit (`modifierGroups`/validation `/customizations/validate`), remplacer les écrans P2/P3 locaux par les endpoints Engagement déjà disponibles, retirer les libellés de simulation du chemin réel, puis exécuter un E2E staging avec Firebase, CinetPay et Dely configurés.

## Dernier lot — contrat Food Builder et raccordement P2/P3 Express (2026-10-12)

Date : 2026-10-12  
Périmètre : CLIENT / `express/` + contrats Core API existants  
Objectif du lot : corriger la personnalisation Food Builder, raccorder les écrans P2/P3 au dépôt HTTP central et ne plus présenter des données locales comme réelles.

Fonctionnalités réellement terminées :
- `HttpCatalogRepository` mappe désormais `modifierGroups`, contraintes min/max, options, disponibilités, prix delta, allergènes et incompatibilités renvoyés par le catalogue Core API.
- Le Food Builder appelle `POST /customizations/validate` en mode réel avant l’ajout au panier ; le prix affiché reste explicitement indicatif jusqu’au devis serveur.
- Les groupes, repas programmés, recommandations, abonnements et interprétation de commande utilisent `EngagementController` et `HttpEngagementRepository` en mode réel : `/group-orders`, `/schedules`, `/subscriptions`, `/assistant/recommendations` et `/assistant/interpret`.
- Les écrans affichent les capacités réelles du contrat (`sharedCheckoutAvailable=false`, `automaticOrderingAvailable=false`, `paymentIntegrationAvailable=false`) au lieu de promettre un paiement partagé/récurrent non livré.
- Les libellés `simulation`, `démo` et les badges de données fictives sont désormais conditionnels au mode `USE_DEMO_DATA=true` dans panier, checkout, paiement, commandes, suivi, support, profil et Cake Builder. Le Cake Builder réel est bloqué explicitement sans créer de panier local non conforme au contrat serveur.
- Des tests HTTP mockés couvrent le mapping des groupes de modificateurs et les contrats P2/P3.

Fichiers modifiés : `express/lib/core/models/engagement_models.dart`, `express/lib/core/repositories/repositories.dart`, `express/lib/core/repositories/http_repositories.dart`, `express/lib/core/repositories/mock_repositories.dart`, `express/lib/core/state/engagement_controller.dart`, `express/lib/features/builder/food_builder_page.dart`, `express/lib/features/builder/cake_builder_page.dart`, `express/lib/features/upcoming/feature_pages.dart`, écrans panier/checkout/paiement/commandes/support/profil, `express/test/http_api_repositories_test.dart`, `express/test/http_catalog_repository_test.dart`.

API / tables / événements modifiés : aucun changement backend dans ce lot ; consommation des contrats existants `POST /customizations/validate`, `POST/GET/PATCH/DELETE /group-orders`, `/schedules`, `/subscriptions`, `/assistant/recommendations` et `/assistant/interpret`.

Tests effectués et résultats : `npm test` dans `backend/` réussi — build TypeScript réussi, 142 tests réussis, 0 échec, 1 test PostgreSQL concurrent optionnel ignoré. Les tests Flutter et `flutter analyze --no-pub` ont été lancés mais le processus est resté silencieux plus d’une minute et a été interrompu ; aucun résultat Flutter vert n’est déclaré.

Tests non effectués : E2E staging multi-applications, paiement CinetPay réel, livraison FCM Firebase réelle, GPS Dely→Core→Express, tests widget/intégration Flutter et build natif/Web final.

Décisions prises : le mode réel reste le chemin par défaut ; les capacités non activées par le backend sont affichées comme indisponibles et non simulées ; les préférences d’envie de l’assistant ne sont pas envoyées comme tags tant qu’un vocabulaire partagé n’existe pas, seul le filtre budget est appliqué par le contrat actuel.

Incohérences / risques connus : l’E2E staging ne peut pas être exécuté dans cet environnement : aucune variable staging/CinetPay/Firebase n’est présente, les clés correspondantes de `backend/.env` sont absentes, aucun runner E2E dédié n’est présent et aucun fichier Firebase natif n’est fourni. Le Cake Builder doit encore être migré vers le payload serveur `cake` + IDs de groupes/options + upload d’image avant activation réelle.

Prochaine tâche recommandée : fournir les secrets et URLs de staging via le gestionnaire d’environnement, configurer Firebase natif/worker et CinetPay sandbox, puis ajouter/exécuter le scénario E2E commande → paiement confirmé → notification FCM → préparation → dispatch GPS → suivi Express.

## Préparation configuration FCM — Express (2026-10-12)

Date : 2026-10-12  
Périmètre : CLIENT / Express Flutter — Android  
Objectif du lot : préparer la configuration FCM native sans introduire de secrets dans le dépôt.

Fonctionnalités réellement terminées : ajout des permissions Android `POST_NOTIFICATIONS` et `VIBRATE`. Les services Firebase Flutter, l’enregistrement des tokens et le contrat Core API existaient déjà.

Tests effectués et résultats : inventaire des services FCM, des contrats backend, des plateformes et des fichiers de configuration ; aucun `google-services.json`, `GoogleService-Info.plist` ou configuration Web Firebase n’est présent. La CLI Firebase rencontre une erreur de permission `EPERM` sur son fichier de configuration utilisateur ; aucune connexion ni projet Firebase n’a été modifié.

Blocage actuel : il faut choisir/ouvrir le projet Firebase de staging et confirmer les identifiants Android/iOS avant de générer `firebase_options.dart`, `google-services.json` et `GoogleService-Info.plist`. Les credentials Firebase Admin du worker restent séparés des fichiers clients.

Mise à jour : le projet Firebase `miadounou-staging` et l’application Android `com.miadounou.express` ont été confirmés. `google-services.json` a été copié dans `express/android/app/`; l’`applicationId`, le namespace, le package de `MainActivity`, le nom Android et le plugin `com.google.gms.google-services` ont été alignés. `flutter build apk --debug` a été lancé mais est resté silencieux plus d’une minute puis a été interrompu ; aucun build réussi n’est déclaré.

## Configuration credential FCM backend — Express/Core API (2026-10-12)

Date : 2026-10-12  
Périmètre : BACKEND / Core API + worker de notifications Firebase  
Objectif du lot : connecter localement Firebase Admin au projet de staging sans exposer la clé privée dans le dépôt.

Fonctionnalités réellement terminées : le credential Firebase Admin du projet `miadounou-staging` a été trouvé hors dépôt et son métadonnée projet a été vérifiée sans afficher la clé privée. `backend/.env` contient désormais `GOOGLE_APPLICATION_CREDENTIALS` vers ce fichier local et `FIREBASE_PROJECT_ID=miadounou-staging`. Le provider existant utilise `applicationDefault()` lorsque ce mode est configuré ; le worker NestJS charge le même environnement via `ConfigModule.forRoot`.

Fichiers modifiés : `backend/.env`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun.

Tests effectués et résultats : initialisation locale Firebase Admin avec `applicationDefault()` réussie sans envoi de notification ; build TypeScript backend `npm run build` réussi. Le fichier de credential reste hors dépôt et `.env` est ignoré par Git.

Tests non effectués : envoi FCM réel vers un token d’appareil, démarrage complet du worker avec PostgreSQL/Redis, build Docker staging, E2E multi-applications et validation sur appareil Android physique. L’affichage `projectId: null` d’un objet Firebase initialisé n’est pas retenu comme preuve d’un mauvais projet ; le projet a été vérifié dans le credential et configuré explicitement par `FIREBASE_PROJECT_ID`.

Décisions prises : aucun credential n’est copié dans `backend/`, aucune clé privée n’est ajoutée à `docker-compose.yml`, et aucun chemin Windows local n’est injecté dans un conteneur Linux. Pour staging/Docker, le fichier devra être monté comme secret vers un chemin de conteneur, ou remplacé par les variables secrètes Firebase du gestionnaire d’environnement.

Incohérences / risques connus : le fichier est encore placé dans `Downloads`, emplacement pratique pour le poste local mais à déplacer vers un coffre/secret manager avant staging ou production. La livraison réelle ne sera déclarée qu’après enregistrement d’un token Android et envoi contrôlé d’une notification.

Prochaine tâche recommandée : démarrer le Core API et le worker avec PostgreSQL/Redis, lancer Express sur un appareil ou émulateur Android Google Play, enregistrer le token FCM, puis exécuter un test de notification contrôlé et vérifier le traitement foreground/background/terminated.

## Suivi commande et GPS réel — Express (2026-10-12)

Date : 2026-10-12  
Périmètre : CLIENT / Express Flutter + contrat Core API de tracking  
Objectif du lot : remplacer la carte illustrative par une visualisation GPS réelle du dernier kilomètre et fiabiliser l’actualisation du suivi.

Fonctionnalités réellement terminées :
- la page de suivi Express interroge le statut serveur et le tracking toutes les 10 secondes en mode réel ; elle ne fait plus progresser localement une commande réelle ;
- une carte OpenStreetMap réelle affiche le coursier lorsque `courierPosition` est fourni par le Core API et affiche la destination si l’adresse contient `lat`/`lng` ; aucun itinéraire fictif n’est dessiné ;
- les coordonnées sont validées côté interface avant affichage ; l’absence de position affiche un état explicite au lieu d’une position inventée ;
- le dépôt HTTP Express conserve les coordonnées d’adresse, les envoie à `POST/PATCH /me/addresses` et les remappe depuis les réponses ; l’écran d’édition ne les perd plus ;
- la permission Android `INTERNET` est ajoutée au manifeste principal afin que les builds release puissent appeler le Core API et les tuiles cartographiques.

Fichiers modifiés : `express/pubspec.yaml`, `express/pubspec.lock`, `express/lib/features/orders/order_tracking_page.dart`, `express/lib/core/models/order_models.dart`, `express/lib/core/repositories/http_repositories.dart`, `express/lib/features/address/addresses_page.dart`, `express/test/http_api_repositories_test.dart`, `express/android/app/src/main/AndroidManifest.xml`.

API / tables / événements modifiés : aucun changement backend ; consommation de `GET /orders/:id/tracking` et conservation du contrat `courierPosition` autorisé. Le GPS continu reste produit par Dely et accepté par `POST /driver/deliveries/:id/location` ; Express ne demande pas la localisation en arrière-plan.

Dépendances : `flutter_map ^8.3.2` et `latlong2 ^0.10.1`, versions compatibles avec le SDK Dart du projet ; attribution OpenStreetMap affichée dans la carte.

Tests effectués et résultats : `flutter pub get` réussi et lockfile mis à jour ; le test HTTP de mapping GPS a été ajouté. `flutter test --no-pub` et le formatage Dart ont été lancés mais le runtime Dart local est resté silencieux et a laissé des processus orphelins ; ils ont été interrompus. Aucun résultat vert Flutter n’est déclaré.

Tests non effectués : build Android/Web final, rendu de tuiles sur appareil réel, déplacement d’un coursier Dely en staging, test GPS avec consentement révoqué, test réseau faible et E2E Express → Core API → Dely → Express.

Décisions prises : OpenStreetMap est utilisé pour cette tranche car aucune clé cartographique Google n’est encore configurée ; la carte affiche des marqueurs mais pas de route calculée, afin de ne pas présenter une estimation géographique comme un trajet réel. La position du coursier reste soumise aux contrôles d’autorisation et de fraîcheur du Core API.

Incohérences / risques connus : les coordonnées peuvent rester absentes pour les anciennes adresses ; aucun écran de capture de coordonnées GPS utilisateur n’a encore été ajouté. Le fournisseur de tuiles doit être confirmé pour la charge staging/production et surveillé selon sa politique d’utilisation.

Prochaine tâche recommandée : ajouter une saisie GPS d’adresse explicite avec consentement utilisateur, puis exécuter le scénario staging complet avec un vrai point Dely, une carte visible et les cas de retrait de consentement/expiration de position.

## Correction démarrage Flutter Web — Firebase et Core API (2026-10-12)

Date : 2026-10-12  
Périmètre : CLIENT / Express Flutter Web + dépendances Core API  
Objectif : corriger le log DDC qui signalait l’échec Firebase Web et distinguer le démarrage frontend du démarrage backend.

Correction réellement terminée : `NotificationService` ne tente plus `Firebase.initializeApp()` sur Web lorsque seules les credentials Android (`google-services.json`) sont présentes. FCM Web est désactivé explicitement et sans exception jusqu’à la fourniture de `FirebaseOptions` Web ; FCM Android conserve son initialisation native.

Fichier modifié : `express/lib/core/notifications/notification_service.dart`.

Diagnostic confirmé : les lignes `DDC is about to load`, `Starting application` et `This app is linked to the debug service` sont informatives. L’erreur fonctionnelle était `FirebaseOptions cannot be null when creating the default app`. Le `GET http://localhost:3000/api/v1/delivery/zones net::ERR_CONNECTION_REFUSED` vient de l’absence du Core API local : aucun service n’écoutait sur les ports `3000`, `5434` et `6380` au contrôle.

Tests effectués et résultats : le fichier corrigé a été parsé et formaté par le SDK Dart ; le processus retourne encore un code non nul uniquement à cause du refus d’accès au fichier de télémétrie utilisateur Dart. Aucun test Flutter Web complet n’est déclaré vert.

Tests non effectués : démarrage Docker/PostgreSQL/Redis, appel réel de `delivery/zones`, Firebase Web avec une application Web configurée, FCM Web et build Web final.

Prochaine tâche recommandée : démarrer les services backend locaux (`backend/docker-compose.yml`) avant `flutter run -d chrome`, puis fournir la configuration Firebase Web si les notifications navigateur sont requises.

## Correction CORS Flutter Web — Core API (2026-10-12)

Date : 2026-10-12  
Périmètre : BACKEND / Core API HTTP + Express Flutter Web  
Objectif : autoriser le port dynamique utilisé par le serveur de développement Flutter Web sans ouvrir CORS en staging/production.

Diagnostic : l’API répondait, mais le navigateur bloquait les pré-requêtes et réponses parce que l’origine `http://localhost:57787` n’était pas dans `CORS_ALLOWED_ORIGINS` (`3001` et `8080` seulement). Les lignes `ERR_FAILED 200 (OK)` indiquaient bien un refus CORS, pas une route métier absente.

Correction réellement terminée : `backend/src/main.ts` accepte désormais, uniquement en `development`/`test`, les origines HTTP/HTTPS dont l’hôte est `localhost` ou `127.0.0.1`, quel que soit le port. En `staging`/`production`, seules les origines explicites validées par `CORS_ALLOWED_ORIGINS` restent autorisées.

Fichier modifié : `backend/src/main.ts`.

Tests effectués et résultats : `npm run build` backend réussi avec code de sortie 0. Pré-requête réelle `OPTIONS /api/v1/delivery/zones` depuis `http://localhost:57787` réussie en `204` avec `Access-Control-Allow-Origin`, credentials, méthodes et en-têtes autorisés. Requête réelle `GET /api/v1/delivery/zones` réussie en `200` avec l’en-tête CORS attendu.

Tests non effectués : hot restart du navigateur Flutter déjà ouvert, E2E complet Express Web → Core API, CORS Socket.IO et validation staging HTTPS.

Prochaine tâche recommandée : démarrer `backend/docker-compose.yml`, relancer l’API, puis faire un hot restart Flutter Web ; le navigateur devrait alors accepter `/delivery/zones`, `/catalog/categories` et `/catalog/products`.

## Correction favoris invités — Express Flutter Web (2026-10-13)

Date : 2026-10-13  
Périmètre : CLIENT / Express Flutter + Core API HTTP  
Objectif : supprimer la requête protégée `/me/favorites` exécutée avant l’authentification.

Fonctionnalité réellement terminée : `HttpEngagementRepository` retourne une collection vide pour une session invitée lorsque l’access token est absent. Le catalogue peut donc être chargé publiquement sans générer un `401` parasite ; les appels favoris effectués après connexion restent authentifiés et leurs erreurs sont conservées.

Fichiers modifiés : `express/lib/core/repositories/http_repositories.dart`, `express/test/http_api_repositories_test.dart`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun contrat backend modifié.

Tests effectués et résultats : un test de non-régression a été ajouté pour vérifier que le dépôt invité ne contacte pas `/me/favorites`. L’exécution ciblée `flutter test --no-pub test/http_api_repositories_test.dart` est restée silencieuse et a été interrompue après attente ; aucun résultat vert n’est déclaré.

Tests non effectués : hot restart Flutter Web, parcours OTP puis favoris sur navigateur, build Web final.

Décision prise : ne pas masquer un `401` après connexion ; seul l’appel initial sans token est court-circuité.

Incohérences / risques connus : FCM Web reste explicitement désactivé tant qu’une configuration Firebase Web n’est pas fournie ; les lignes DDC restent informatives.

Prochaine tâche recommandée : relancer Flutter Web, vérifier la disparition de `GET /me/favorites ... 401`, puis tester connexion → ajout/retrait favori.

## Configuration FCM Web — Express (2026-10-13)

Date : 2026-10-13  
Périmètre : CLIENT / Express Flutter Web + Firebase staging  
Objectif : activer l’initialisation Firebase Web et la réception FCM en arrière-plan.

Fonctionnalités réellement terminées : création de l’application Web `Miadounou Express Web` dans le projet Firebase `miadounou-staging`, ajout des `FirebaseOptions` Web publiques, initialisation Firebase avec options sur Web, conservation de l’initialisation native Android, ajout du service worker `firebase-messaging-sw.js` et suppression du court-circuit qui désactivait systématiquement FCM Web. La clé publique VAPID de staging fournie par le propriétaire est configurée comme valeur par défaut publique et reste surchargeable au build.

Fichiers modifiés : `express/lib/firebase_options.dart`, `express/lib/core/notifications/notification_service.dart`, `express/lib/core/notifications/notification_token_service.dart`, `express/web/firebase-messaging-sw.js`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun contrat Core API modifié ; le token est envoyé par le contrat existant `POST /devices/register` avec `platform=web`.

Tests effectués et résultats : projet Firebase actif vérifié, application Android existante vérifiée, application Web créée et SDK config récupérée. La clé VAPID publique a été reçue et intégrée. Le service worker passe `node --check`. `flutter build web --no-pub --release` a été lancé mais est resté silencieux et a été interrompu ; aucun build vert n’est déclaré. Aucun envoi FCM réel ni permission navigateur confirmé à ce stade.

Tests non effectués : compilation Flutter Web, autorisation navigateur, génération de token Web, réception foreground/background et envoi réel depuis Firebase Admin.

Décisions prises : la configuration Web Firebase est publique et peut être versionnée ; la clé privée Admin reste hors dépôt. La clé VAPID publique est fournie avec `--dart-define=FCM_WEB_VAPID_KEY=...` sans l’écrire dans le code, conformément à la documentation FCM Web.

Incohérences / risques connus : aucun token Web n’a encore été observé en staging et la permission navigateur n’a pas encore été validée. La clé VAPID est publique, mais elle reste spécifique au projet staging ; la production doit fournir une valeur distincte via `--dart-define`. Les permissions de notifications restent soumises au consentement de l’utilisateur.

Prochaine tâche recommandée : lancer `flutter run -d chrome`, autoriser les notifications, se connecter, vérifier l’appel `POST /devices/register`, puis envoyer une notification contrôlée depuis le backend staging.

## Première tranche Core API — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web prototype + Core API identité et dashboard  
Objectif du lot : remplacer l’entrée locale non authentifiée par une connexion administrative réelle et charger le dashboard depuis le backend.

Fonctionnalités réellement terminées :
- écran de connexion Admin avec email, mot de passe et TOTP six chiffres ;
- client HTTP typé pour l’enveloppe `{data, meta}` du Core API ;
- gestion des access/refresh tokens en mémoire et rotation unique après `401` ;
- appel `POST /admin/auth/login`, `GET /me` et `GET /admin/dashboard` ;
- affichage des chiffres, alertes de stock/production et commandes récentes issus du dashboard réel ;
- mode démonstration conservé uniquement par `MiadounouAdminApp(demo: true)` pour les tests et maquettes existantes ;
- badge `API CORE` sur le dashboard réel et `MODULE DÉMO` pour les écrans non encore connectés.

Fichiers modifiés : `admin/pubspec.yaml`, `admin/pubspec.lock`, `admin/README.md`, `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/test/widget_test.dart`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats existants `admin/auth/login`, `auth/refresh`, `me` et `admin/dashboard`.

Tests effectués et résultats : `flutter pub get` réussi après autorisation réseau ; le service client et le mapping dashboard ont des tests ajoutés. `flutter test --no-pub test/admin_api_test.dart`, `dart analyze` et `dart format` sont restés silencieux sur le runtime local et ont été interrompus ; aucun résultat vert Flutter n’est déclaré.

Tests non effectués : connexion avec un compte ADMIN réel/TOTP réel, dashboard contre PostgreSQL staging, refresh après expiration, build Web final et E2E navigateur.

Décisions prises : ne pas afficher le dashboard réel sans authentification ; aucun mot de passe, TOTP ou token n’est stocké dans le dépôt. Les autres modules Admin gardent leur maquette locale mais sont explicitement marqués `MODULE DÉMO`.

Incohérences / risques connus : le runtime Flutter de ce poste bloque régulièrement sans sortie pendant analyse, formatage et tests ; la tranche dashboard reste donc non validée visuellement. Les endpoints Admin exigent un compte ADMIN/STAFF provisionné avec mot de passe et MFA/TOTP.

Prochaine tâche recommandée : provisionner ou utiliser un compte Admin staging, lancer Admin avec `flutter run -d chrome`, valider la connexion et poursuivre par la liste réelle des commandes puis le KDS.

## Tranches Commandes et KDS réels — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web prototype + Core API commandes et production  
Objectif du lot : connecter les écrans Commandes et Kitchen Display System aux données et transitions du Core API.

Fonctionnalités réellement terminées :
- modèles typés pour les pages paginées de commandes et tickets KDS ;
- chargement authentifié de `GET /admin/orders?page=1&limit=100` ;
- chargement authentifié de `GET /admin/kds/tickets?page=1&limit=100` ;
- états explicites chargement, erreur, vide et actualisation ;
- filtres et recherche locale sur les commandes déjà chargées depuis le serveur ;
- affichage des statuts commande, paiement, production, zone, instructions et total provenant de l’API ;
- action idempotente `POST /admin/kds/tickets/:id/start` ;
- action idempotente `POST /admin/kds/tickets/:id/complete` ;
- séparation stricte du parcours réel : aucun faux export, remboursement ou changement de statut local dans ces écrans ;
- écrans locaux conservés uniquement lorsque `MiadounouAdminApp(demo: true)` est utilisé.

Fichiers modifiés : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats existants `admin/orders`, `admin/kds/tickets` et transitions KDS avec l’en-tête `Idempotency-Key`.

Tests effectués et résultats : tests unitaires de mapping commandes et contrat d’idempotence KDS ajoutés ; formatage Dart lancé. `flutter analyze --no-pub` a été lancé mais le runtime local est resté silencieux et a été interrompu après attente ; aucun résultat vert n’est déclaré.

Tests non effectués : compte ADMIN/TOTP staging, appels HTTP contre PostgreSQL staging, clics KDS dans navigateur, tests de conflit de transition, build Web final et E2E Express → Core API → Admin → Dely.

Décisions prises : limiter la première tranche à la lecture réelle des commandes et aux transitions de production déjà exposées par le backend ; les annulations, remboursements et détails enrichis restent une tranche séparée pour ne pas réintroduire de simulation.

Incohérences / risques connus : la page charge au maximum 100 commandes/tickets et n’expose pas encore la pagination suivante ; la recherche est locale après ce chargement. Le runtime Dart local bloque encore les vérifications automatiques longues.

Prochaine tâche recommandée : connecter le détail de commande, l’annulation et les remboursements aux endpoints Admin réels avec confirmation, permissions ADMIN et clés d’idempotence, puis exécuter le parcours staging.

## Audit opérationnel Admin — état réel (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / application Flutter Web actuelle  
Objectif : vérifier si les fonctionnalités visibles sont réellement implémentées, branchées au Core API et opérationnelles.

Verdict : 42/100 — BLOQUÉ pour une mise en production complète ; exploitable uniquement comme prototype partiellement connecté.

Fonctionnalités réellement connectées :
- authentification Admin avec email, mot de passe et TOTP ;
- profil courant, refresh token et déconnexion ;
- dashboard alimenté par `GET /admin/dashboard` ;
- liste Commandes alimentée par `GET /admin/orders` ;
- tickets KDS alimentés par `GET /admin/kds/tickets` ;
- démarrage et fin de préparation via les endpoints KDS idempotents.

Fonctionnalités seulement locales ou de démonstration :
- Catalogue et Food Builder ;
- Stocks, recettes et fournisseurs ;
- Cuisines, réseau, Dispatch et carte ;
- Livreurs et conformité ;
- Finances, paiements et remboursements ;
- Clients/CRM, marketing et campagnes ;
- Personnel, rôles et permissions ;
- Rapports et exports ;
- Audit et sécurité ;
- Paramètres ;
- Assistant IA.

Limites des modules partiellement connectés : le détail commande, l’annulation, les remboursements et la pagination complète ne sont pas branchés ; le KDS n’a pas encore de WebSocket, de rattrapage temps réel ni d’actualisation automatique.

Preuves vérifiées : `admin/lib/core/admin_api.dart` ne contient que les clients Auth, Dashboard, Commandes et KDS ; les autres écrans utilisent `AdminStore` dans `admin/lib/main.dart`. Les libellés `simulé`, `en démo` et les méthodes `simulate*` sont présents dans les actions locales. `admin/pubspec.yaml` décrit encore un prototype Flutter Web, tandis que la cible de production documentée est Next.js.

Tests et runtime : `GET http://localhost:3000/api/v1/health/ready` a répondu `200` avec PostgreSQL et Redis `up`. Les routes Admin sans jeton ont répondu `401`, confirmant la protection HTTP. `flutter test --no-pub` et `flutter build web --no-pub --release` sont restés silencieux et ont été interrompus ; aucun résultat vert n’est déclaré. Le workflow CI existant vérifie uniquement `backend/`, pas `admin/`.

Blocages avant production : connecter les écrans locaux aux endpoints Admin correspondants, supprimer les mutations locales des parcours réels, ajouter tests unitaires/integration/E2E Admin, intégrer Admin dans CI, valider la cible de production (Next.js ou décision explicite Flutter Web), puis réaliser un E2E staging avec un compte Admin réel.

Prochaine tâche recommandée : tranche Catalogue + Stocks réels, avec `GET/POST/PUT/PATCH/DELETE /admin/catalog/*`, `GET/POST/PUT /admin/ingredients`, ajustements idempotents et tests de permissions ADMIN/STAFF.

## Tranche prioritaire Catalogue + Stocks réels — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web + Core API catalogue et stocks  
Objectif du lot : remplacer les écrans Catalogue et Stocks locaux par des lectures et mutations Core API vérifiables.

Fonctionnalités réellement terminées :
- lecture des produits via `GET /admin/catalog/products` ;
- création et modification d’article via `POST/PUT /admin/catalog/products` ;
- activation/désactivation via `PATCH /admin/catalog/products/:id/availability` ;
- archivage avec motif via `DELETE /admin/catalog/products/:id` ;
- lecture des ingrédients via `GET /admin/ingredients` ;
- création et modification d’ingrédient via `POST/PUT /admin/ingredients` ;
- ajustement stock avec motif et clé idempotente via `POST /admin/ingredients/:id/adjustments` ;
- lecture des mouvements via `GET /admin/stock-movements` ;
- états chargement, erreur, vide, actualisation et permission cuisine ;
- données locales masquées dans le mode réel pour éviter de confondre démonstration et production.

Fichiers modifiés : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/README.md`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats Admin produits, ingrédients et mouvements existants. Le dashboard expose désormais les identifiants de cuisines nécessaires aux mutations.

Tests effectués et résultats : tests de contrat HTTP ajoutés pour disponibilité catalogue et ajustement stock idempotent. `flutter test --no-pub test/admin_api_test.dart`, le formatage et l’analyse Dart ont été lancés mais le runtime local est resté silencieux et a été interrompu ; aucun résultat vert n’est déclaré.

Tests non effectués : compte ADMIN/TOTP staging, mutations contre PostgreSQL staging, permissions STAFF par cuisine, build Web final, tests widget des dialogues et E2E catalogue → stock → commande.

Décisions prises : la première cuisine renvoyée par le dashboard est utilisée comme contexte de mutation ; si aucune cuisine n’est autorisée, les mutations sont désactivées. Les recettes ne sont pas affichées en mode réel dans ce lot, car leur contrat d’édition et la validation des lignes d’ingrédients doivent encore être raccordés.

Incohérences / risques connus : pagination limitée aux 100 premiers produits/ingrédients/mouvements ; sélection multi-cuisine Admin non finalisée ; le runtime Flutter de développement bloque encore les vérifications longues.

Prochaine tâche recommandée : connecter les recettes et catégories, puis ajouter une sélection de cuisine Admin explicite avant la tranche paiements/remboursements.

## Tranche Catégories + Recettes réelles — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web + Core API catalogue, stocks et production  
Objectif du lot : connecter les catégories et les recettes de production aux contrats Admin existants, avec validation des lignes d’ingrédients et contexte de cuisine.

Fonctionnalités réellement terminées :
- lecture paginée des catégories via `GET /admin/catalog/categories` ;
- création et modification de catégorie via `POST/PUT /admin/catalog/categories` ;
- suppression motivée d’une catégorie via `DELETE /admin/catalog/categories/:id` ;
- affichage des catégories dans les filtres et le formulaire produit ;
- lecture paginée des recettes via `GET /admin/recipes` ;
- création et modification de recette via `POST/PUT /admin/recipes` ;
- suppression motivée de recette via `DELETE /admin/recipes/:id` ;
- sélection d’un produit, saisie des instructions et gestion des lignes ingrédient/quantité ;
- filtrage des produits, ingrédients, mouvements et recettes par la cuisine autorisée lorsqu’elle est connue ;
- validation côté interface des champs obligatoires, puis validation métier définitive par le Core API ;
- aucune donnée locale de recette ou de catégorie affichée dans le mode réel.

Fichiers modifiés : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/README.md`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats existants `admin/catalog/categories`, `admin/recipes`, `admin/catalog/products`, `admin/ingredients` et `admin/stock-movements`. Les requêtes de lecture transmettent désormais `kitchenId` quand le dashboard en fournit un.

Tests effectués et résultats : tests de contrat HTTP ajoutés pour le mapping catégories/recettes et la création de recette. `git diff --check` n’a pas pu être exécuté car Git a refusé le dépôt pour cause de `safe.directory`. `flutter test --no-pub test/admin_api_test.dart` et `dart analyze` sont restés silencieux et ont été interrompus après attente ; aucun résultat vert n’est déclaré.

Tests non effectués : compte ADMIN/TOTP staging, permissions STAFF/ADMIN sur catégories, mutations contre PostgreSQL staging, tests widget des dialogues, build Web final et E2E catalogue → recette → KDS.

Décisions prises : la recette reste rattachée à une cuisine et à un produit immuables côté backend ; l’interface réutilise la première cuisine renvoyée par le dashboard pour le contexte actuel. Les recettes utilisées par des réservations en attente restent supprimables uniquement si le Core API l’autorise.

Incohérences / risques connus : la sélection multi-cuisine Admin n’est pas encore une interaction dédiée ; les listes restent limitées aux 100 premiers éléments ; le runtime Dart local bloque encore les vérifications automatiques longues.

Prochaine tâche recommandée : connecter le détail/annulation/remboursement des commandes, puis brancher les paiements et remboursements réels avec permissions, idempotence et audit avant l’E2E staging.

## Tranche Détail commandes + annulation/remboursement — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web + Core API commerce et paiements  
Objectif du lot : rendre opérationnelle la consultation détaillée des commandes et les mutations d’annulation/remboursement déjà exposées par le backend.

Fonctionnalités réellement terminées :
- consultation authentifiée de `GET /admin/orders/:id` ;
- affichage du client, téléphone, zone, instructions, états commande/paiement/production/livraison, totaux, paiements, remboursements et événements ;
- annulation avec motif obligatoire via `POST /admin/orders/:id/cancel` ;
- remboursement partiel avec montant borné au solde payé non remboursé via `POST /admin/orders/:id/refunds` ;
- remboursement proposé dans l’interface uniquement au rôle `ADMIN` ;
- autorisation et périmètre de cuisine laissés au Core API, qui reste l’autorité finale ;
- rechargement du détail et de la liste après mutation ;
- remplacement des clés d’idempotence non conformes par des UUID v4 pour KDS, stock, catalogue, annulation et remboursement.

Fichiers modifiés : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/README.md`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats existants `admin/orders/:id`, `admin/orders/:id/cancel` et `admin/orders/:id/refunds`. Les effets financiers, remboursements asynchrones, écritures et audits restent exécutés par Commerce/Core API.

Tests effectués et résultats : test de mapping détail commande, contrats annulation/remboursement et format UUID v4 ajoutés. `flutter test --no-pub test/admin_api_test.dart` et `dart analyze` restent silencieux dans le runtime local et ont déjà été interrompus après attente ; aucun résultat vert n’est déclaré.

Tests non effectués : compte ADMIN/TOTP staging, remboursement contre un fournisseur réel, vérification du worker de remboursement, conflit d’idempotence en base, tests widget des dialogues, build Web final et E2E paiement → annulation/remboursement.

Décisions prises : l’interface ne calcule jamais un remboursement autorisé à la place du backend ; elle limite seulement la saisie au montant payé restant pour réduire les erreurs. Un compte STAFF peut annuler si le Core API l’autorise mais ne voit pas l’action de remboursement ADMIN.

Incohérences / risques connus : les filtres de commandes restent limités aux 100 premiers éléments et la sélection multi-cuisine Admin n’est pas encore une interaction dédiée. La réussite réelle d’un remboursement dépend du fournisseur configuré et de son worker/webhook.

Prochaine tâche recommandée : connecter le module Finances aux endpoints paiements/remboursements/réconciliation, puis exécuter un E2E staging avec CinetPay ou le fournisseur effectivement configuré.

## Tranche Finances en lecture + réconciliation — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web + Core API paiements, remboursements et finance  
Objectif du lot : remplacer la vue financière locale par les synthèses et écritures de lecture du Core API.

Fonctionnalités réellement terminées :
- synthèse réelle encaissé brut, remboursé, net et remboursements en attente via `GET /admin/finance` ;
- liste paginée des paiements via `GET /admin/payments` ;
- liste paginée des remboursements via `GET /admin/refunds` ;
- réconciliation des paiements, remboursements et écritures via `GET /admin/finance/reconciliation` ;
- affichage des anomalies de réconciliation et de leurs codes ;
- filtre `kitchenId` transmis aux quatre endpoints lorsqu’une cuisine est connue ;
- accès réservé au rôle `ADMIN`, conformément au contrôleur backend ;
- suppression des opérations locales « payer », « valider » et export de démonstration dans le mode réel ;
- module explicitement en lecture seule : aucune écriture financière parallèle au Core API.

Fichiers modifiés : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/README.md`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats existants `admin/payments`, `admin/refunds`, `admin/finance` et `admin/finance/reconciliation`, alimentés par `PaymentIntent`, `Refund` et `LedgerEntry` côté Core API.

Tests effectués et résultats : tests de mapping des quatre réponses financières et de transmission du filtre cuisine ajoutés. Le runtime Flutter local reste silencieux pendant `flutter test` et `dart analyze` ; ces commandes sont interrompues après attente et aucun résultat vert n’est déclaré.

Tests non effectués : compte ADMIN/TOTP staging, vérification PostgreSQL des agrégats, worker de remboursement fournisseur, E2E CinetPay, build Web final et tests widget de la page Finance.

Décisions prises : le module Finance ne recalcule ni ne modifie le registre financier ; il présente uniquement les montants et anomalies retournés par le backend. Les règlements livreurs, exports et actions de rapprochement correctif restent une tranche séparée.

Incohérences / risques connus : la période affichée utilise la période par défaut du Core API (30 jours) et n’a pas encore de sélecteur de dates ; les listes sont limitées aux 100 premiers éléments ; la réussite fournisseur et la supervision des remboursements ne sont pas prouvées en staging.

Prochaine tâche recommandée : ajouter le sélecteur de période et le détail financier par commande, puis réaliser l’E2E staging avec le fournisseur de paiement configuré.

## Tranche Période + détail financier — Admin (2026-10-13)

Date : 2026-10-13  
Périmètre : ADMIN / Flutter Web + Core API finance  
Objectif du lot : compléter la lecture financière avant l’E2E staging.

Fonctionnalités réellement terminées :
- sélecteur de périodes 7, 30 et 90 jours dans Finance ;
- transmission `from`/`to` ISO 8601 aux quatre endpoints financiers ;
- ouverture du détail de commande depuis un paiement ou un remboursement ;
- consultation des statuts, montants et opérations financières rattachées à la commande ;
- aucune mutation financière ajoutée en dehors des routes Commerce déjà autorisées.

Fichiers modifiés : `admin/lib/core/admin_api.dart`, `admin/lib/main.dart`, `admin/test/admin_api_test.dart`, `admin/README.md`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; utilisation des paramètres `from`, `to`, `kitchenId`, `page` et `limit` sur `admin/finance`, `admin/payments`, `admin/refunds` et `admin/finance/reconciliation`.

Tests effectués et résultats : test de transmission de période ajouté. `flutter test --no-pub test/admin_api_test.dart` et `dart analyze` restent silencieux dans l’environnement local et ont été interrompus ; aucun résultat vert n’est déclaré.

Tests non effectués : E2E staging avec fournisseur réel, secrets CinetPay, webhook fournisseur, worker de remboursement, build Web final et validation visuelle navigateur.

Décisions prises : les périodes sont envoyées en UTC ; la période par défaut du Core API reste utilisée au premier chargement. Le détail financier est en lecture seule et réutilise le contrat sécurisé de détail commande.

Incohérences / risques connus : la sélection de cuisine reste basée sur le contexte Admin actuel et n’est pas encore un sélecteur d’identifiant dédié ; l’E2E réel nécessite un compte ADMIN staging et des secrets hors dépôt.

Prochaine tâche recommandée : préparer puis exécuter l’E2E staging avec le fournisseur configuré, sans afficher de paiement réussi tant que le webhook serveur et la réconciliation ne sont pas vérifiés.

## Préparation E2E staging — état des prérequis (2026-10-13)

Vérifications effectuées :
- `GET http://localhost:3000/api/v1/health/ready` répond `200` ; PostgreSQL et Redis sont déclarés `up` ;
- le fichier `backend/.env` existe mais `PAYMENT_PROVIDER=mock` ;
- les variables CinetPay nécessaires (`CINETPAY_APIKEY`, `CINETPAY_SITE_ID`, URLs notify/return/refund, tokens webhook/refund) ne sont pas présentes dans `backend/.env` ;
- aucun E2E CinetPay réel n’a donc été exécuté et aucun paiement réel ne doit être affiché comme confirmé.

Blocage externe : renseigner les secrets et URLs CinetPay dans l’environnement staging via le gestionnaire de secrets, puis redémarrer le backend. Ne pas les ajouter au dépôt ni les copier dans l’interface Admin.

## Tranche Authentification OTP + offres réelles — Dely (2026-10-13)

Date : 2026-10-13  
Périmètre : DELY / Flutter + Core API identité et dispatch livreur  
Objectif du lot : remplacer le parcours de connexion et l’écran Missions de démonstration par les contrats réels du Core API.

Fonctionnalités réellement terminées :
- demande OTP avec le rôle `DRIVER` via `POST /auth/otp/request` ;
- vérification OTP et stockage mémoire de la session via `POST /auth/otp/verify` ;
- renouvellement automatique une fois sur `401` via `POST /auth/refresh` ;
- lecture du profil livreur via `GET /driver/profile` pour orienter l’état onboarding ;
- lecture des offres en attente via `GET /driver/offers` ;
- acceptation et refus d’une offre via `POST /driver/offers/:id/accept|reject` ;
- clé `Idempotency-Key` générée en UUID v4 pour chaque réponse à une offre ;
- écran Missions avec bottom sheet, expiration indicative, chargement, erreur, vide, retry et rafraîchissement ;
- retrait des libellés « connexion simulée », « OTP démo » et « mission Lot 2 » de ce parcours réel.

Fichiers modifiés : `dely/pubspec.yaml`, `dely/lib/core/dely_api.dart`, `dely/lib/app/state/app_state.dart`, `dely/lib/features/auth/pages/login_page.dart`, `dely/lib/features/auth/pages/signup_page.dart`, `dely/lib/features/auth/pages/otp_verification_page.dart`, `dely/lib/features/missions/pages/missions_page.dart`, `dely/test/dely_api_test.dart`, `dely/README.md`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; consommation des contrats existants `auth/otp/request`, `auth/otp/verify`, `auth/refresh`, `driver/profile`, `driver/offers` et `driver/offers/:id/accept|reject`. L’atomicité de l’attribution reste exécutée par `DriversService.claim` côté Core API.

Tests effectués et résultats : dépendance `http` ajoutée au manifeste ; test de contrat HTTP ajouté pour l’enveloppe OTP, le rôle DRIVER, le bearer token et l’idempotency key. `flutter pub get`, `dart format`, `flutter analyze --no-pub` et `flutter test --no-pub test/dely_api_test.dart` ont été lancés mais sont restés silencieux dans l’environnement local puis interrompus ; aucun résultat vert n’est déclaré.

Tests non effectués : OTP avec fournisseur SMS réel, compte DRIVER staging approuvé, acceptation contre PostgreSQL staging, test concurrent de double acceptation, build Android/iOS, tests widget et E2E commande → dispatch → livraison.

Décisions prises : les tokens restent en mémoire pour cette tranche afin de ne pas introduire de stockage sécurisé partiel ; le mode réel est le chemin par défaut et aucune offre locale n’est injectée. Le code `devOtp`, lorsqu’il est renvoyé par le backend de développement, est affiché comme information de développement uniquement.

Incohérences / risques connus : le profil nouvellement créé doit encore être complété et soumis depuis les écrans d’onboarding réels ; disponibilité, consentement GPS, suivi de position, transitions de livraison, incidents et gains restent locaux ou non branchés dans les autres écrans. Le `localhost` doit être adapté à l’émulateur ou au device.

Prochaine tâche recommandée : connecter l’onboarding Dely réel (`profile`, `vehicle`, documents, submit), puis la disponibilité serveur et le flux mission active avec retrait/remise sécurisés avant d’ajouter le GPS.

## Tranche Onboarding + exécution mission + gains — Dely (2026-10-13)

Date : 2026-10-13  
Périmètre : DELY / Flutter + Core API drivers, storage, dispatch et finance  
Objectif du lot : connecter les étapes métier restantes du livreur aux contrats serveur, sans générer de preuves ou de montants localement.

Fonctionnalités réellement implémentées côté code :
- sauvegarde du profil personnel via `PATCH /driver/profile` ;
- sauvegarde du véhicule via `PATCH /driver/vehicle` ;
- préparation de l’upload documentaire par URL signée puis complétion/validation via `POST /driver/documents/upload-url` et `POST /driver/documents/:id/complete` ;
- association des documents vérifiés et soumission via `PATCH /driver/documents` puis `POST /driver/application/submit` ;
- disponibilité réelle via `PATCH /driver/availability` ;
- consentement de suivi via `PATCH /driver/tracking-consent` ;
- lecture de la mission active et détail serveur ;
- transitions `arrive-pickup`, `confirm-pickup`, `arrive-dropoff`, `confirm-dropoff` avec clé d’idempotence et codes saisis depuis la cuisine/client ;
- signalement d’incident réel ;
- lecture des écritures de gains, solde disponible, règlements et demande de règlement ;
- suivi GPS limité à la mission active, permission appareil explicite, consentement serveur et limitation client à cinq secondes avant envoi.

Fichiers modifiés : `dely/pubspec.yaml`, `dely/lib/core/dely_api.dart`, `dely/lib/app/state/app_state.dart`, `dely/lib/features/onboarding/pages/personal_info_page.dart`, `dely/lib/features/onboarding/pages/vehicle_type_page.dart`, `dely/lib/features/onboarding/pages/documents_page.dart`, `dely/lib/features/onboarding/pages/application_status_page.dart`, `dely/lib/features/activity/pages/activity_page.dart`, `dely/lib/features/earnings/pages/earnings_page.dart`, `dely/lib/features/profile/pages/profile_page.dart`, `dely/android/app/src/main/AndroidManifest.xml`, `dely/ios/Runner/Info.plist`, `docs/PROJECT_STATE.md`.

API / tables / événements modifiés : aucun changement backend ; utilisation des contrats existants `driver/profile`, `driver/vehicle`, `driver/documents`, `driver/application/submit`, `driver/availability`, `driver/tracking-consent`, `driver/deliveries/active`, `driver/deliveries/:id`, transitions de livraison, incidents, location, earnings et payouts. Les preuves de retrait/remise restent générées et vérifiées côté Core API ; les gains restent issus du ledger après livraison clôturée.

Tests effectués et résultats : tentative de `flutter pub get` en environnement normal puis autorisé ; échec réseau sur `https://pub.dev` lors de la résolution de `file_picker`. Les dépendances `file_picker` et `geolocator` sont donc déclarées mais non résolues localement. Analyse, formatage, tests Flutter, build mobile et E2E n’ont pas pu être validés.

Tests non effectués : upload S3 réel et antivirus, permission GPS Android/iOS, points GPS contre Redis/PostgreSQL, transitions avec codes staging, concurrence de livraison, demande de règlement réelle et E2E complet.

Décisions prises : aucun bouton ne valide localement une candidature ou une livraison ; aucun code de preuve n’est affiché ou fabriqué par Dely. Les montants backend sont affichés comme entiers XOF/FCFA, sans conversion en centimes.

Incohérences / risques connus : le runtime local n’a pas accès à `pub.dev`, donc l’interface ne peut pas être déclarée compilée. Le service SMS, le stockage objet, l’antivirus, les permissions GPS et les comptes staging doivent être disponibles pour la validation réelle.

Prochaine tâche recommandée : exécuter `flutter pub get`, `flutter analyze`, les tests et un build Android/iOS sur une machine réseau, puis effectuer un E2E staging avec un livreur APPROVED, une mission OFFERED, un code de retrait cuisine et un code de remise client.

## Compte Admin de test local — 2026-10-13
- Date : 2026-10-13.
- Périmètre : ADMIN / BACKEND Identity local.
- Objectif du lot : provisionner un administrateur de test pour l'interface Admin.
- Fonctionnalités réellement terminées : compte local admin.test@miadounou.example créé avec rôle ADMIN, mot de passe haché par le helper existant et secret TOTP aléatoire de 160 bits.
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement ; aucun identifiant secret enregistré dans les fichiers.
- API / tables / événements modifiés : ajout d'un enregistrement User ; aucun contrat ni schéma modifié.
- Tests effectués et résultats : création PostgreSQL réussie ; POST /api/v1/admin/auth/login avec mot de passe et TOTP retournant HTTP 200. La réponse utilise l'enveloppe data consommée par le client Admin.
- Tests non effectués : parcours visuel de connexion Admin, E2E multi-applications, lint et suites applicatives (aucun changement de code).
- Décisions prises : compte de test dans la base locale, MFA conservé ; aucun compte existant remplacé.
- Incohérences / risques connus : accès Docker refusé dans le sandbox ; accès PostgreSQL et API locaux fonctionnels.
- Prochaine tâche recommandée : enregistrer le secret TOTP dans une application d'authentification puis tester la connexion dans l'interface Admin.

## Cartographie Google Maps Express / Core API — 2026-10-13
- Date : 2026-10-13.
- Périmètre : CLIENT Express / BACKEND central ; contrats de suivi Dely conservés, aucune modification métier Admin.
- Objectif du lot : remplacer la carte OpenStreetMap Express par Google Maps et raccorder les parcours d'adresse et de suivi au Core API.
- Fonctionnalités réellement terminées : module Nest Maps authentifié CUSTOMER ; recherche Places New avec session UUID v4 ; Place Details ; géocodage inverse ; quotas Redis atomiques et erreurs explicites ; itinéraire Google Routes calculé exclusivement depuis une commande appartenant au client ; distance, durée estimée et polyligne ; consentement/statuts/fraîcheur GPS réutilisés et revérifiés après appel externe ; résultat retiré si le point livreur a changé pendant le calcul ; réponses no-store et masquage des erreurs fournisseur.
- Fonctionnalités réellement terminées côté Express : recherche avec debounce ; carte interactive, repère déplaçable, GPS ponctuel et permissions ; coordonnées sauvegardées via les endpoints Address existants ; sélection parmi les zones géographiques configurées ; marqueurs destination/livreur ; trajet et estimation ; suppression du GPS après erreur de rafraîchissement ; arrêt des requêtes de suivi en arrière-plan ; repli manuel/textuel quand Maps n'est pas configuré ou que le SDK Web ne charge pas.
- Couverture géographique : cercles configurables MAPS_DELIVERY_AREAS liés aux UUID DeliveryZone existants ; contrôles serveur à la création/modification d'adresse, au devis et à la création de commande. Les zones sans périmètre configuré conservent leur comportement historique et ne sont pas certifiées géographiquement. Aucun polygone réel ni pays de lancement inventé.
- Fichiers modifiés : backend/src/modules/maps/{maps.module,maps.controller,maps.service,maps.dto,coverage}.ts ; backend/src/app.module.ts ; backend/src/config/env.validation.ts ; backend/src/modules/customers/customers.service.ts ; backend/src/modules/commerce/commerce.service.ts ; backend/docker-compose.yml ; backend/.env.example ; backend/.env (variables Maps vides ajoutées, aucun secret existant modifié) ; backend/test/maps.test.cjs ; express/lib/core/maps/* ; express/lib/main.dart ; express/lib/core/state/order_controller.dart ; express/lib/features/address/{addresses_page,address_map_picker}.dart ; express/lib/features/orders/{order_tracking_page,google_delivery_map}.dart ; express/pubspec.yaml et pubspec.lock ; configurations Android/iOS/Web et registrants générés par Flutter ; express/scripts/{run-express,configure-maps-web}.ps1 ; express/.env.maps.example ; express/.env.maps local vide ; .gitignore ; express/AGENTS.md ; express/README.md ; docs/api/GOOGLE_MAPS.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : ajout GET /api/v1/client/maps/{autocomplete,place,reverse,coverage,orders/:id/route}. Contrats Address, tracking et états existants conservés ; aucune table, migration ou nouveau type d'événement.
- Tests effectués et résultats : npm test backend pendant la tranche : 152 tests, 151 réussis, 0 échec, 1 PostgreSQL optionnel ignoré ; après les derniers ajustements, build TypeScript réussi et suite Maps finale : 11/11 réussis. npm run lint backend réussi. flutter pub get réussi ; versions compatibles résolues google_maps_flutter 2.14.2 et geolocator 14.0.2. dart format effectué. flutter analyze --no-pub --no-fatal-infos réussi : aucune erreur ni avertissement, 16 informations dans du code préexistant hors Maps. flutter test --no-pub final : 16/16 réussis. flutter build web --no-pub --dart-define=GOOGLE_MAPS_ENABLED=true final réussi (dry-run WASM réussi). Syntaxe PowerShell et exécution run-express.ps1 -Target web -ConfigureOnly réussies ; clés Maps vérifiées vides ; activation Dart générée à false sans clé ; XML Android et Info.plist valides. git diff --check réussi, avec la limite de provenance Git du dépôt parent déjà documentée.
- Tests non effectués : appels Google réels facturés, authentification Google Cloud, parcours visuel sur carte réelle, permissions GPS sur appareils, builds Android et iOS, CocoaPods sur macOS, E2E mission Dely/Express avec retrait et remise réels ; périmètres opérationnels non fournis. La suite backend complète n'a pas été rejouée après les ultimes changements limités à Maps ; le build et les 11 tests Maps ont été rejoués.
- Décisions prises : à la demande explicite du propriétaire, laisser les variables Google Maps vides pour remplissage ultérieur. Le script run-express.ps1 lit les variables SDK locales, prépare Android/iOS/Web et active automatiquement la carte quand la clé du support est renseignée. La clé serveur reste exclusivement dans l'environnement backend. Les anciens paragraphes demo-only/no-network d'express/AGENTS.md sont explicitement déclarés historiques. Pas de tracking utilisateur permanent ni de résultats Google fictifs. La navigation guidée livreur et un éditeur Admin de polygones restent hors de cette tranche Express.
- Incohérences / risques connus : l'intégration est implémentée et compilée, mais non activée/validée contre Google avec des clés réelles ; APIs et facturation Google à vérifier par le propriétaire. Les cercles de livraison doivent être renseignés pour bénéficier de la validation géographique. La durée affichée correspond au trajet automobile estimé, pas au temps de préparation ni à une garantie de livraison. Les clés SDK doivent être restreintes par plateforme ; politiques Google d'attribution/confidentialité/conservation documentées. L'API locale existante n'a pas été redéployée automatiquement.
- Prochaine tâche recommandée : remplir backend/.env et express/.env.maps, configurer les périmètres réels, redémarrer/reconstruire l'API, lancer Express via scripts/run-express.ps1, puis effectuer la validation Google réelle et Android/iOS sur appareils.

## Diagnostic Google Maps InvalidKey — 2026-10-13
- Date : 2026-10-13.
- Périmètre : CLIENT Express / chargement SDK Web et scripts de configuration.
- Objectif du lot : diagnostiquer InvalidKey et éviter le chargement d'une clé manifestement mal formée ou un blocage du démarrage Flutter.
- Fonctionnalités réellement terminées : bootstrap JavaScript séparé et testable ; contrôle du format de clé avant toute requête Google ; diagnostic distinct invalid_key_format/auth_error/network_error/timeout ; gestion gm_authFailure, y compris après le callback initial ; démarrage Flutter unique avec repli manuel ; contrôle partagé des clés SDK dans les scripts PowerShell.
- Fichiers modifiés : express/web/index.html ; express/web/maps-loader.js ; express/scripts/maps-key.ps1 ; express/scripts/run-express.ps1 ; express/scripts/configure-maps-web.ps1 ; express/test/maps_loader.test.cjs ; docs/api/GOOGLE_MAPS.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : diagnostic local sans affichage des valeurs : clé Web présente dans .env.maps et correctement recopiée dans le JS source, mais format non conforme ; ancien build Web conservait encore une clé vide. node --test express/test/maps_loader.test.cjs : 7/7 réussis (clé vide, mal formée, callback réussi, refus auth, réseau, timeout, refus tardif). Syntaxe PowerShell et contrôles de format testés avec valeurs artificielles, pas de requête Google réelle.
- Tests non effectués : validation d'une clé réelle auprès de Google Cloud, parcours de carte réelle ; suites Flutter et build non rejoués (aucun code Dart ou dépendance modifié).
- Décisions prises : conserver la valeur utilisateur dans .env.maps sans la modifier ni l'afficher ; ne pas inventer une clé fonctionnelle. Un contrôle de format ne certifie pas l'autorisation Google Cloud. Les restrictions et la facturation restent à vérifier dans le projet Google.
- Incohérences / risques connus : l'affichage réel Google reste indisponible tant que la clé Web n'est pas corrigée. Un hot reload Dart ne recharge pas la configuration JavaScript ; redémarrage complet requis. Le build statique antérieur n'inclut pas ces changements tant qu'il n'est pas reconstruit.
- Prochaine tâche recommandée : remplacer GOOGLE_MAPS_WEB_API_KEY par la vraie clé API Web, vérifier Maps JavaScript API/facturation/referrers, puis relancer scripts/run-express.ps1 -Target web ; utiliser -Build si un build statique est servi.

## Audit de complétude Maps — 2026-10-14
- Date : 2026-10-14.
- Périmètre : CLIENT Express / Core API Maps, configurations Web/Android/iOS et runtime HTTP local.
- Objectif du lot : vérifier les fonctionnalités Maps réellement présentes et distinguer implémentation, activation et validation E2E.
- Fonctionnalités réellement terminées : audit statique des parcours recherche/repère/GPS/adresse/couverture/suivi/itinéraire ; vérification de la liaison aux repositories et modules ; exécution des suites existantes et diagnostic local sans affichage des clés. Aucune correction métier ni modification de clé pendant cet audit.
- Fichiers modifiés : docs/testing/GOOGLE_MAPS_AUDIT_2026-10-14.md ; docs/PROJECT_STATE.md ; sorties de compilation backend/dist régénérées par npm test.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : npm test backend : 154 tests, 153 réussis, 0 échec, 1 PostgreSQL optionnel ignoré (11 tests Maps inclus) ; bootstrap Web Node : 7/7 réussis ; flutter analyze --no-pub --no-fatal-infos : réussi, 0 erreur/avertissement et 16 informations préexistantes hors Maps ; flutter test --no-pub : 16/16 réussis. API locale : delivery/zones HTTP 200, client/maps/coverage HTTP 404, docs-json HTTP 200 et aucune route /maps/.
- Tests non effectués : appels Google réels, parcours visuel Google, permissions sur appareils, compilation Web nouvelle, builds Android/iOS et E2E multi-applications. Pas de test widget reproduisant la sélection périmée ; défaut établi par inspection du flux d'état.
- Décisions prises : classer l'intégration comme socle implémenté mais non entièrement opérationnel ; ne pas transformer des tests unitaires/doubles Google en preuve E2E. Conserver les configurations utilisateur et l'API exécutée sans les modifier pendant la vérification.
- Incohérences / risques connus : les quatre clés Maps présentes ne respectent pas le format attendu ; aucun cercle MAPS_DELIVERY_AREAS configuré ; le runtime local n'expose pas le module Maps présent dans les sources ; _query conserve l'ancien _place/_coverage après une nouvelle saisie, permettant de confirmer un ancien repère ; le service route renvoie POSITION_CHANGED lorsqu'un livreur bouge pendant l'appel Google, ce qui peut supprimer l'itinéraire/ETA. Suivi Express par polling 10 secondes, sans souscription WebSocket ; pas de navigation guidée Dely ni d'éditeur Admin de polygones dans cette tranche.
- Prochaine tâche recommandée : corriger les deux défauts de parcours, configurer clés/périmètres, reconstruire/redéployer l'API locale puis vérifier le parcours réel Google et Android/iOS. Voir le rapport d'audit pour les preuves et références de code.

### Diagnostic Docker — 2026-10-14
- Date : 2026-10-14.
- Périmètre : INFRA / BACKEND.
- Objectif du lot : expliquer les erreurs des logs Docker joints.
- Fonctionnalités réellement terminées : diagnostic en lecture seule ; postgres, redis, minio et worker du projet backend healthy ; backend-api-1 arrêté, Exited (143), depuis environ neuf heures au contrôle.
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : docker ps -a réussi ; lecture des logs joints et de backend/docker-compose.yml. Migration affichée Exited (0).
- Tests non effectués : redémarrage API, contrôle HTTP, tests applicatifs.
- Décisions prises : aucun redémarrage ni changement de configuration pendant ce diagnostic.
- Incohérences / risques connus : anciens logs Prisma et MaxRetriesPerRequestError ; cause exacte de l’arrêt API non établie. Code 143 compatible avec SIGTERM. Les logs Redis de sauvegarde réussie sont informatifs.
- Prochaine tâche recommandée : relancer le service api via Compose puis vérifier health/ready et ses logs récents.

### Diagnostic interruption build Docker — 2026-10-14
- Date : 2026-10-14.
- Périmètre : INFRA.
- Objectif du lot : diagnostiquer le build api/migrate interrompu par RPC Unavailable / EOF après environ 424 secondes.
- Fonctionnalités réellement terminées : vérification de la disponibilité du moteur ; Docker répond « Docker Desktop is unable to start » et les deux builders sont en erreur.
- Fichiers modifiés : docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : docker version, docker buildx ls, docker image ls et docker ps ; moteur indisponible, inventaires impossibles.
- Tests non effectués : nouvelle compilation et contrôles applicatifs.
- Décisions prises : recommander le redémarrage Docker Desktop avant toute relance de build ; aucune suppression de données.
- Incohérences / risques connus : cause de l’indisponibilité Docker Desktop non établie ; manque de ressources ou problème WSL non confirmés.
- Prochaine tâche recommandée : rétablir Docker Desktop, vérifier docker info, relancer Compose avec logs de build détaillés.

## Express — OTP SMS Twilio et email SendGrid — 2026-10-14
- Date : 2026-10-14.
- Périmètre : CLIENT Express / BACKEND Identity / configuration INFRA. Core API central conservé ; SMS Dely et MFA Admin maintenus.
- Objectif du lot : compléter création de compte/connexion Express par choix SMS ou email et vérification OTP serveur.
- Fonctionnalités réellement terminées : choix SMS/email, normalisation E.164/email, renvoi conservant le canal, création/reconnexion CUSTOMER après OTP, profil initial requis seulement si nom absent, profil email sans téléphone compatible avec édition du nom, erreurs réseau/envoi affichées et boutons débloqués ; suppression du profil fictif de secours et refus explicite du devOtp dans le repository HTTP ; déconnexion locale et nettoyage des adresses même si le serveur est indisponible. Ajout adaptateur Twilio SendGrid sans nouvelle dépendance ; Twilio SMS existant réutilisé. Challenge email soumis aux mêmes HMAC/expiration/essais/consommation transactionnelle et aux limites Redis ; interdiction des rôles DRIVER/ADMIN/STAFF via email OTP et des destinations ambiguës. Migration additive appliquée à PostgreSQL local, aucune donnée métier supprimée ; données synthétiques du test PostgreSQL nettoyées.
- Fichiers modifiés : backend/src/modules/identity/{auth.service.ts,identity.dto.ts,otp-delivery.ts,README.md} ; backend/prisma/schema.prisma ; backend/prisma/migrations/20261014190000_email_otp/migration.sql ; backend/.env.example ; backend/docker-compose.yml ; backend/test/identity/{identity.test.cjs,otp-delivery.test.cjs,email-postgres.test.cjs} ; express/lib/core/repositories/{repositories.dart,http_repositories.dart,mock_repositories.dart} ; express/lib/core/state/session_controller.dart ; express/lib/features/auth/{phone_login_page.dart,otp_page.dart,profile_setup_page.dart} ; express/lib/features/account/settings_pages.dart ; express/test/{auth_flow_test.dart,http_api_repositories_test.dart} ; docs/api/OTP_TWILIO.md ; docs/PROJECT_STATE.md. Sorties backend/dist et client Prisma régénérés par les commandes de compilation.
- API / tables / événements modifiés : auth/otp/request accepte channel=email et email pour CUSTOMER ; contrat phone SMS conservé ; DTO OpenAPI documenté. OtpChallenge.phone nullable, email/channel ajoutés, index email/date et contrainte SQL de canal/destination/rôle. User et Session inchangés ; aucun événement nouveau.
- Tests effectués et résultats : prisma generate, validate, migrate deploy réussis ; migrate status : 7 migrations, schéma à jour. npm test : 161 tests, 160 réussis, 1 PostgreSQL optionnel ignoré, 0 échec ; npm run build et npm run lint finaux réussis ; suite Identity finale : 27 réussis, 1 test PostgreSQL ignoré par défaut, 0 échec. RUN_EMAIL_OTP_POSTGRES=true node --test test/identity/email-postgres.test.cjs : 1/1 réussi sur PostgreSQL local (une seule session pour consommation concurrente, contraintes SQL et compte désactivé). flutter test --no-pub final : 24/24 réussis. flutter analyze --no-pub --no-fatal-infos final : code 0, aucune erreur/alerte, 21 informations de style. Test widget initial a détecté un débordement du sélecteur indicatif ; largeur corrigée et suite repassée.
- Tests non effectués : réception SMS/email réelle, activité fournisseur, appareils Android/iOS, builds mobiles, redéploiement/reconstruction des conteneurs et E2E commande-livraison. Test PostgreSQL utilise doubles de livraison et de limite Redis ; il ne prouve pas un envoi Twilio.
- Décisions prises : conserver l'OTP interne et les sessions existantes, utiliser Twilio Programmable Messaging pour SMS et Twilio SendGrid Mail Send pour email ; aucune dépendance ajoutée, aucun secret affiché ou inscrit dans les sources. Configuration utilisateur backend/.env conservée. Aucun rattachement automatique de deux identifiants à un compte.
- Incohérences / risques connus : identifiants Twilio et SendGrid absents dans backend/.env au contrôle ; activation réelle nécessite AUTH_DEV_OTP=false, SMS_PROVIDER=twilio, identifiants SMS, clé SendGrid et expéditeur vérifié, puis redémarrage/reconstruction API. Session/OTP restent en mémoire dans Express, pas de persistance après rechargement. Utiliser le même identifiant pour retrouver le même compte ; liaison authentifiée téléphone/email non implémentée. Les comptes email peuvent ne pas avoir de téléphone ; les exigences opérationnelles de livraison restent à valider avant usage commercial. Les 21 informations Flutter ne sont pas des erreurs/avertissements.
- Prochaine tâche recommandée : renseigner les secrets côté serveur et vérifier expéditeur/pays autorisés dans Twilio/SendGrid, redéployer API et worker, puis tester réception/renvoi/expiration et reconnexion réelles sur chaque canal. Instructions et retour arrière dans docs/api/OTP_TWILIO.md.

### Préparation configuration OTP fournisseur — 2026-10-14
- Date : 2026-10-14.
- Périmètre : BACKEND / INFRA.
- Objectif du lot : préparer activation après confirmation propriétaire que les comptes Twilio et SendGrid sont prêts.
- Fonctionnalités réellement terminées : présence des variables vérifiée sans afficher leurs valeurs ; champs fournisseur manquants ajoutés vides au fichier backend/.env existant ; ouverture de ce fichier demandée dans l’éditeur Codex.
- Fichiers modifiés : backend/.env (configuration locale secrète, champs vides uniquement) ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : les sept variables Twilio/SendGrid contrôlées sont non renseignées ; AUTH_DEV_OTP=true au contrôle.
- Tests non effectués : envoi réel SMS/email et redéploiement ; identifiants non disponibles localement.
- Décisions prises : conserver le mode développeur tant que les identifiants ne sont pas renseignés ; ne demander aucune clé dans le chat.
- Incohérences / risques connus : comptes fournisseur prêts selon le propriétaire, mais configuration serveur encore vide.
- Prochaine tâche recommandée : propriétaire renseigne les champs dans backend/.env, puis vérifier la configuration sans exposer les secrets, passer SMS_PROVIDER=twilio et AUTH_DEV_OTP=false et redéployer.

### Contrôle activation OTP réel — 2026-10-14
- Date : 2026-10-14.
- Périmètre : BACKEND / INFRA.
- Objectif du lot : activer les fournisseurs réels suite à la confirmation de saisie du propriétaire.
- Fonctionnalités réellement terminées : contrôle du fichier local et de son parsing dotenv sans exposition des secrets ; contrôle de l’état Docker.
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : les sept variables TWILIO/SENDGRID sont encore vides dans backend/.env sur disque selon le parseur dotenv ; AUTH_DEV_OTP=true et SMS_PROVIDER non configuré. Docker : api/postgres/redis/minio healthy, worker unhealthy, migrate terminé avec code 0.
- Tests non effectués : envois SMS/email, validation des identifiants fournisseur et réception réelle, faute de configuration disponible sur disque.
- Décisions prises : ne pas basculer vers une configuration réelle incomplète ; demander l’enregistrement du fichier dans l’éditeur sans transmission des clés dans le chat.
- Incohérences / risques connus : saisie annoncée par le propriétaire mais non présente dans le fichier enregistré ; sauvegarde éditeur à confirmer. Worker unhealthy observé, cause non diagnostiquée dans ce lot OTP.
- Prochaine tâche recommandée : enregistrer backend/.env puis recontrôler ; activer AUTH_DEV_OTP=false et SMS_PROVIDER=twilio une fois les prérequis présents, redéployer et tester sur des destinations explicitement fournies.

### Activation OTP préparée avant saisie — 2026-10-14
- Date : 2026-10-14.
- Périmètre : BACKEND / INFRA.
- Objectif du lot : préparer tout le processus d’activation avant renseignement des valeurs fournisseur, à la demande du propriétaire.
- Fonctionnalités réellement terminées : commandes npm otp:check et otp:activate ; lecture du fichier backend/.env indépendant du répertoire courant, validation sans affichage de secrets, contrôle Docker avant bascule, mise à jour des deux sélecteurs du mode réel, reconstruction API/worker avec Compose et contrôle borné health/ready après redémarrage. Conservation du contenu .env non concerné et gestion des paramètres dupliqués.
- Fichiers modifiés : backend/scripts/activate-otp.cjs ; backend/package.json ; backend/test/otp-activation.test.cjs ; docs/api/OTP_TWILIO.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : node --test test/otp-activation.test.cjs : 3/3 réussis ; node --check scripts/activate-otp.cjs réussi ; npm run otp:check sur configuration réelle vide : arrêt code 1 attendu, noms manquants affichés, aucun secret ni envoi.
- Tests non effectués : branche Docker de l’activation, appels fournisseur et réception SMS/email faute de valeurs ; suites applicatives non rejouées, aucune logique métier modifiée dans ce lot.
- Décisions prises : préparer une commande reproductible qui active automatiquement le mode réel une fois les identifiants saisis, conserver actuellement .env et les services en place sans lancer une activation incomplète.
- Incohérences / risques connus : worker unhealthy au contrôle précédent reste à diagnostiquer ; test de réception final exige des destinations de test et des valeurs fournisseur valides. Une configuration syntaxiquement valide ne certifie ni les droits fournisseur ni la réception.
- Prochaine tâche recommandée : renseigner backend/.env puis exécuter npm run otp:activate depuis backend ; tester ensuite un OTP SMS et email dans Express.

### Priorité OTP email — 2026-10-14
- Date : 2026-10-14.
- Périmètre : CLIENT Express / activation BACKEND.
- Objectif du lot : privilégier l’email immédiatement, reporter SMS et autres intégrations à la préparation de production selon la décision du propriétaire.
- Fonctionnalités réellement terminées : email sélectionné par défaut dans Express ; SMS désactivé par défaut via OTP_SMS_ENABLED=false (réactivation explicite par define Flutter) ; commandes otp:email:check et otp:email:activate qui exigent uniquement les deux paramètres SendGrid et conservent les réglages SMS existants.
- Fichiers modifiés : backend/scripts/activate-otp.cjs ; backend/package.json ; backend/test/otp-activation.test.cjs ; express/lib/core/config/app_environment.dart ; express/lib/features/auth/phone_login_page.dart ; docs/api/OTP_TWILIO.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun ; contrats Dely/Admin conservés.
- Tests effectués et résultats : node --test test/otp-activation.test.cjs : 4/4 réussis ; otp:email:check : arrêt attendu code 1, seulement SENDGRID_API_KEY et SENDGRID_FROM_EMAIL manquants.
- Tests non effectués : envoi email réel et redéploiement faute de configuration SendGrid ; SMS reporté à la production. Vérification Flutter consignée ci-dessous après retour de commande.
- Décisions prises : demande propriétaire remplace la priorité simultanée SMS/email ; ne plus conditionner l’activation email aux clés Twilio SMS.
- Incohérences / risques connus : les deux variables SendGrid sont encore vides sur disque ; aucun email réel envoyé. La préparation de production reste soumise aux contrôles existants.
- Prochaine tâche recommandée : renseigner les deux valeurs SendGrid, lancer npm run otp:email:activate depuis backend puis vérifier réception et saisie d’un code dans Express.
- Vérification Flutter du lot email en premier : flutter test --no-pub test/auth_flow_test.dart : 2/2 réussis (choix email et erreur réseau OTP). Aucun envoi fournisseur réel.

## Migration fournisseur OTP email vers Brevo — 2026-10-15
- Date : 2026-10-15.
- Périmètre : BACKEND Identity / configuration INFRA / message CLIENT Express.
- Objectif du lot : remplacer Twilio SendGrid par Brevo pour l’email, conformément à la nouvelle décision du propriétaire ; SMS toujours reporté à la préparation de production.
- Fonctionnalités réellement terminées : adaptateur email vers POST https://api.brevo.com/v3/smtp/email, authentification api-key, payload sender/to/subject/textContent et acceptation HTTP 201 ; exceptions 503 et masquage des erreurs fournisseur conservés. Commandes d’activation et alias ciblent désormais Brevo sans exiger de clés SMS et sans modifier la configuration SMS. Variables Brevo transmises par Compose et champs locaux ajoutés vides ; anciennes clés locales conservées sans affichage, SendGrid inutilisé. Ancien adaptateur SMS conservé pour compatibilité Dely, non activé. Guide Brevo créé, ancien guide conservé comme redirection, message HTTP Express actualisé.
- Fichiers modifiés : backend/src/modules/identity/{otp-delivery.ts,README.md} ; backend/scripts/activate-otp.cjs ; backend/test/identity/otp-delivery.test.cjs ; backend/test/otp-activation.test.cjs ; backend/docker-compose.yml ; backend/.env.example ; backend/.env (champs locaux vides uniquement) ; express/lib/core/repositories/http_repositories.dart ; docs/api/{OTP_BREVO.md,OTP_TWILIO.md} ; docs/PROJECT_STATE.md ; backend/dist régénéré par compilation.
- API / tables / événements modifiés : aucun contrat public, table ou événement ; mécanisme de vérification OTP et sessions inchangé.
- Tests effectués et résultats : npm run lint réussi ; suite node --test test/otp-activation.test.cjs test/identity/*.test.cjs : 32 tests, 31 réussis, 0 échec, 1 test PostgreSQL optionnel ignoré. Tests adaptateur vérifient URL/en-tête/payload Brevo, réponse 201, erreurs réseau/400/401/429/500 et absence de clé. Tests activation vérifient clés Brevo uniquement et absence de réutilisation automatique des clés SendGrid. node --check script réussi. otp:email:check : arrêt code 1 attendu, BREVO_API_KEY et BREVO_FROM_EMAIL absents.
- Tests non effectués : réception email et authentification Brevo réelle, redéploiement Docker, tests appareils et nouvelle suite Flutter (seul texte de diagnostic Dart modifié). PostgreSQL non rejoué, aucun changement de schéma.
- Décisions prises : Brevo remplace SendGrid pour l’email ; utiliser clé API HTTP et expéditeur vérifié, pas clé SMTP. Ne pas supprimer les valeurs locales antérieures ni les contrats SMS existants. Documenter la nouvelle référence OTP_BREVO.md et conserver les liens historiques.
- Incohérences / risques connus : nouvelles variables Brevo vides au contrôle ; aucun email réel envoyé, services actifs non redéployés avec ce changement. Acceptation HTTP 201 ne prouve pas la réception. Les conditions de production existantes restent à satisfaire ultérieurement.
- Prochaine tâche recommandée : renseigner BREVO_API_KEY et BREVO_FROM_EMAIL côté serveur, exécuter npm run otp:email:activate depuis backend, puis demander et valider un OTP dans Express avec une adresse de test.

## Contrôle activation Brevo — 2026-10-15
- Date : 2026-10-15.
- Périmètre : BACKEND / INFRA.
- Objectif du lot : activer l’OTP email réel après renseignement des champs et tester la réception à une adresse choisie par le propriétaire.
- Fonctionnalités réellement terminées : contrôle local sans exposition des valeurs ; requête authentifiée GET /v3/account sans envoi ; diagnostic d’une clé SMTP placée dans BREVO_API_KEY. Ajout du refus explicite des clés SMTP dans le script et d’un contrôle d’authentification Brevo avant bascule/redéploiement.
- Fichiers modifiés : backend/.env (AUTH_DEV_OTP=false par première tentative d’activation, secrets conservés) ; backend/scripts/activate-otp.cjs ; backend/test/otp-activation.test.cjs ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : otp:email:check initial réussi pour présence des champs ; GET https://api.brevo.com/v3/account : HTTP 401. Diagnostic structurel masqué : clé de type SMTP, aucun espace ni placeholder identifié. Tentative otp:email:activate : échec Docker 500 sur dockerDesktopLinuxEngine/_ping ; aucun succès de redéploiement confirmé. Tests script : 5/5 réussis ; node --check réussi.
- Tests non effectués : envoi OTP, réception, saisie du code et contrôle de santé après déploiement, bloqués par clé non adaptée et moteur Docker en erreur.
- Décisions prises : conserver les secrets sans affichage ni remplacement automatique ; demander une clé API Brevo dans SMTP & API / Clés API. Ne pas envoyer de message avec une authentification fournisseur déjà refusée. Adresse de test autorisée dans le chat, non copiée dans ce journal.
- Incohérences / risques connus : fichier local basculé en AUTH_DEV_OTP=false avant l’échec Docker ; services actifs non confirmés à jour. SMTP key incompatible avec l’intégration HTTP. Docker Desktop répond 500 ; cause interne non établie.
- Prochaine tâche recommandée : propriétaire remplace la clé SMTP par une clé API Brevo et enregistre .env ; rétablir Docker Desktop puis relancer activation, contrôler health/ready et tester OTP réel à l’adresse autorisée.

## Reprise activation OTP Brevo / disque plein — 2026-10-15
- Date : 2026-10-15.
- Périmètre : BACKEND / INFRA.
- Objectif du lot : reprendre activation avec nouvelle clé API et envoyer un OTP à la destination autorisée dans le chat.
- Fonctionnalités réellement terminées : authentification de la nouvelle clé confirmée par GET /v3/account HTTP 200 sans affichage des données ; diagnostic saturation C: (0 octet libre) ; suppression ciblée de caches Flutter régénérables express/build/test_cache et express/.dart_tool/flutter_build, chemins résolus et contrôlés dans le workspace. Espace libre au dernier contrôle : 5 214 298 112 octets. Ajout d’une écriture atomique de .env : staging séparé puis remplacement, évitant la troncature en cas de disque plein. Artefact backend/dist/src/modules/identity/otp-delivery.js supprimé temporairement pour débloquer le lancement des outils sur disque plein puis régénéré par npm run build réussi.
- Fichiers modifiés : backend/scripts/activate-otp.cjs ; backend/test/otp-activation.test.cjs ; docs/PROJECT_STATE.md. Caches compilés Flutter supprimés ; sorties backend/dist régénérées. Configuration .env conservée ; champs Brevo présents au dernier parsing. Aucun secret affiché ni destinataire copié dans le journal.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : contrôle présence de configuration initial réussi ; requête finale Brevo GET /v3/account HTTP 200. npm run build réussi ; tests script 6/6 réussis, dont ENOSPC simulé sans remplacement du fichier .env. Tentative otp:email:activate échouée ; API health/ready locale ne répond pas. Docker Desktop restart --detach demandé, achèvement non confirmé ; contrôles bornés desktop status et docker info échouent par expiration de délai après libération d’espace.
- Tests non effectués : réception, code OTP et création de session réels ; redéploiement et contrôle santé réussis. Pas de contournement par code local fictif ou email sans challenge serveur.
- Décisions prises : corriger le risque de sauvegarde sur disque plein, conserver PostgreSQL/Redis/volumes et les APK/Web exportés. Ne supprimer que caches regenerables. Ne pas forcer arrêt WSL/OS ou supprimer données Docker pour obtenir un démarrage.
- Incohérences / risques connus : Docker Desktop reste non réactif après tentative de redémarrage ; cause résiduelle non établie. Lectures transitoires n’ont pas retrouvé les champs Brevo pendant la panne ; les champs sont ensuite présents et la clé authentifiée. Le redémarrage système peut être nécessaire. AUTH_DEV_OTP=false local mais redéploiement non confirmé.
- Prochaine tâche recommandée : redémarrer Windows / rétablir Docker Desktop puis relancer otp:email:activate ; après health/ready, demander un OTP réel à l’adresse autorisée et vérifier sa réception/code.

## Déploiement Brevo et test réel rejeté par expéditeur — 2026-10-15
- Date : 2026-10-15.
- Périmètre : BACKEND / INFRA / vérification OTP email Express.
- Objectif du lot : reprendre après redémarrage Docker, activer Brevo et envoyer un OTP à l’adresse explicitement autorisée dans le chat.
- Fonctionnalités réellement terminées : Docker rétabli ; configuration Brevo contrôlée ; otp:email:activate terminé avec code 0 ; images migrate/api/worker construites, conteneurs recréés et démarrés, migration terminée code 0 ; health/ready réussi ; runtime vérifié sans secrets : AUTH_DEV_OTP=false, paramètres Brevo présents, adaptateur api.brevo.com chargé. API, worker, PostgreSQL, Redis et MinIO healthy au dernier contrôle. Demande OTP réelle effectuée à l’adresse autorisée ; réponse Core API HTTP 200, challenge de 300 secondes, aucun devOtp. Consultation des événements Brevo limitée à cette destination : demande enregistrée puis email rejeté pour expéditeur invalide. Réception et connexion non validées.
- Fichiers modifiés : backend/.env (réécriture atomique du mode réel, secrets non affichés) ; docs/api/OTP_BREVO.md ; docs/PROJECT_STATE.md. Images Docker reconstruites ; aucun changement de code métier dans ce lot.
- API / tables / événements modifiés : aucun contrat ni schéma ; challenge OTP de test créé par le parcours normal. Aucun OTP saisi ni session de test créée par cet agent.
- Tests effectués et résultats : otp:email:check réussi ; activation Docker complète réussie ; migration code 0 ; santé des services et des dépendances vérifiée. GET Brevo /senders HTTP 200 : expéditeur configuré absent de la liste. POST Core API /auth/otp/request email HTTP 200 sans devOtp. GET Brevo /smtp/statistics/events filtré sur le destinataire de test : événement requests suivi de error, raison expéditeur non valide / domaine à authentifier. Espace libre : environ 14 Go après build.
- Tests non effectués : réception réelle, vérification du code, création/reconnexion de compte et session ; suites unitaires/Flutter non rejouées car configuration/déploiement et documentation seulement.
- Décisions prises : distinguer acceptation API, acceptation fournisseur et livraison ; ne pas présenter ce test comme un email livré. Demande de confirmation de réception remplacée par la validation requise de l’expéditeur. Ne pas renvoyer avant correction Brevo.
- Incohérences / risques connus : l’adresse BREVO_FROM_EMAIL n’est pas validée/autorisée chez Brevo ; email rejeté après acceptation HTTP. Contrôle de clé et santé API ne prouvent pas la délivrabilité. Clés, corps du message et adresse réelle non copiés dans ce journal.
- Prochaine tâche recommandée : propriétaire valide l’expéditeur ou authentifie son domaine dans Brevo ; vérifier de nouveau puis demander un OTP neuf et confirmer réception/saisie sur l’API locale.

## Expéditeur Brevo corrigé et OTP livré — 2026-10-15
- Date : 2026-10-15.
- Périmètre : BACKEND / INFRA / vérification email OTP.
- Objectif du lot : reprendre après validation de l’expéditeur et terminer l’essai d’envoi réel.
- Fonctionnalités réellement terminées : diagnostic de BREVO_FROM_EMAIL configuré avec une adresse de connexion SMTP Brevo au lieu d’un expéditeur validé ; remplacement atomique par l’adresse de test du propriétaire déjà autorisée et active dans Brevo. API et worker recréés sans reconstruire les images, en chargeant explicitement les valeurs dotenv. Identification d’une configuration conteneur obsolète (clé contenant un caractère de contrôle puis clé différente de la version courante du fichier) ; le fichier .env a été enregistré après une recréation. Dernier rechargement contrôlé : clé conteneur identique au fichier chargé et fichier inchangé pendant l’opération. Depuis le conteneur : Brevo /account HTTP 200, expéditeur active=true, AUTH_DEV_OTP=false. Nouvelle demande OTP HTTP 200 sans devOtp, validité 300 secondes. Événements Brevo du destinataire autorisé : requests puis delivered pour l’essai récent à 11:02:45–11:02:46 UTC. Le serveur destinataire a accepté le message ; présence en boîte et saisie du code restent à confirmer par le propriétaire.
- Fichiers modifiés : backend/.env (expéditeur de test validé, secrets non affichés) ; docs/PROJECT_STATE.md. Scripts temporaires de comparaison/rechargement créés dans backend/.tmp puis supprimés après diagnostic.
- API / tables / événements modifiés : aucun contrat ou schéma ; challenges de test via le parcours normal. Aucune session de test créée par cet agent à ce stade.
- Tests effectués et résultats : health/ready HTTP 200 ; configuration Brevo validée depuis l’API conteneur ; clé comparée par empreinte en mémoire, sans affichage de clé ni empreinte ; rechargement API/worker code 0. Première tentative après changement expéditeur : HTTP 503, challenge invalidé par le mécanisme existant ; configuration corrigée ensuite. Dernière demande OTP HTTP 200 et événement fournisseur delivered confirmé. Ancien événement error correspond au test précédent avec expéditeur invalide.
- Tests non effectués : vérification du code OTP, consommation unique/reconnexion sur ce vrai message, confirmation humaine de réception et parcours visuel Flutter ; code demandé au propriétaire, réponse encore attendue. Suites unitaires non rejouées car configuration et diagnostic uniquement.
- Décisions prises : utiliser pour les essais l’expéditeur personnel explicitement autorisé et validé ; conserver SMS reporté. Ne pas assimiler delivered à une présence garantie dans la boîte principale. Ne pas exposer de valeur de clé, OTP, jeton ou adresse réelle dans ce journal.
- Incohérences / risques connus : modifications de .env après démarrage requièrent un rechargement ; ce point explique le décalage observé entre fichier et conteneur. L’expéditeur de production professionnel reste à choisir/valider ultérieurement. OTP valable cinq minutes ; un code expiré nécessitera une nouvelle demande sous les limites existantes.
- Prochaine tâche recommandée : recevoir le code de test du propriétaire et vérifier /auth/otp/verify puis /me, sans journaliser les jetons ; clôturer uniquement la session de test après validation.

### Reprise du test OTP email — 2026-10-15
- Périmètre : BACKEND, authentification Express via Brevo.
- Test effectué : vérification du précédent OTP sur l’API locale, réponse 401 UNAUTHENTICATED ; expiration probable, cause exacte non confirmée.
- Nouvelle demande email : HTTP 200, durée 300 secondes, aucun devOtp exposé.
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement ; aucun contrat, table ou événement modifié.
- Non effectué : connexion réelle, accès au profil, rejeu et fermeture de session, en attente du nouveau code reçu par le propriétaire.
- Prochaine étape : vérifier le dernier OTP pendant sa période de validité. Aucun code ni jeton enregistré dans ce journal.

### Vérification réelle OTP Brevo réussie — 2026-10-15
- Périmètre : BACKEND / authentification Miadounou Express ; dépendances Brevo et API locale Docker.
- Objectif du lot : confirmer le parcours email réel après réception par le propriétaire.
- Fonctionnalités réellement vérifiées : OTP accepté (HTTP 200), accès authentifié à /api/v1/me (HTTP 200, rôle CUSTOMER), même OTP refusé au rejeu (HTTP 401), fermeture de la session de test (HTTP 200).
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement dans ce lot.
- API / tables / événements modifiés : aucun.
- Tests effectués et résultats : appels HTTP réels otp/verify, me, rejeu otp/verify et auth/logout, tous conformes aux résultats attendus. Réception email confirmée par le propriétaire.
- Tests non effectués : parcours visuel complet Flutter, SMS et validation de production ; suites automatisées non relancées pour ce lot de vérification sans changement applicatif.
- Décisions prises : conserver Brevo pour les OTP email ; SMS différé conformément à la demande du propriétaire.
- Incohérences / risques connus : aucun blocage constaté sur ce parcours local ; cela ne constitue pas une validation globale de production.
- Prochaine tâche recommandée : vérifier le parcours inscription/connexion dans l’application Express avec le propriétaire.
- Confidentialité : aucun OTP, jeton ou adresse personnelle enregistré dans ce journal ; compte conservé, seule la session de test a été fermée.

## OTP SMS Brevo — intégration et vérifications locales, 2026-10-15
- Périmètre : BACKEND / CLIENT Express / INFRA ; adaptateur SMS central également utilisé par Dely.
- Objectif : étendre le parcours OTP réel aux SMS Brevo à la demande du propriétaire.
- Fonctionnalités implémentées : adaptateur Brevo transactionalSMS/send (HTTP 201 requis, timeout, erreurs 503 sans données fournisseur) ; configuration Compose BREVO_SMS_SENDER ; activation otp:sms:check/activate ; choix SMS activé dans les nouvelles compilations Express, email toujours sélectionné par défaut. Adaptateurs Twilio/webhook conservés pour compatibilité.
- Fichiers modifiés : backend/src/modules/identity/otp-delivery.ts ; backend/scripts/activate-otp.cjs ; backend/package.json ; backend/docker-compose.yml ; backend/.env.example ; backend/.env (configuration SMS sans divulgation de secrets) ; backend/test/identity/otp-delivery.test.cjs ; backend/test/otp-activation.test.cjs ; express/lib/core/config/app_environment.dart ; express/test/auth_flow_test.dart ; docs/api/OTP_BREVO.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun contrat ni schéma ; aucun rattachement automatique de comptes email/téléphone.
- Tests effectués : npm run lint et npm test backend réussis, 168 réussis / 2 ignorés / 0 échec ; tests repositories Flutter 11 réussis ; test widget SMS initialement incorrect (attendait un champ channel alors que SMS est implicite dans le contrat), corrigé, puis auth_flow_test 3/3 réussis ; flutter analyze --no-fatal-infos code 0, 21 infos existantes, aucune erreur/avertissement ; otp:sms:check réussi.
- Tests non effectués à ce stade : envoi/réception SMS réelle, vérification du code réel, parcours visuel Flutter complet et validation production.
- Décisions : utiliser la même clé API Brevo pour SMS/email ; expéditeur SMS Miadounou configurable ; ne pas confondre acceptation fournisseur et livraison.
- Blocage en cours : build Docker très lent à l’étape TypeScript ; worker existant unhealthy par dépassement du délai healthcheck ; ancienne pile Docker supplémentaire active. Demande au propriétaire avant interruption de cette ancienne pile. Mémoire VM contrôlée, compilation encore active.
- Prochaine étape : achever le déploiement, demander un OTP sur le numéro de test autorisé et confirmer réception/connexion. Aucun numéro personnel, OTP ou jeton enregistré dans ce journal.

### Déploiement SMS terminé, rejet fournisseur constaté — 2026-10-15
- Activation otp:sms:activate terminée avec code 0 ; images migrate/api/worker construites et services recréés. Les 7 migrations sont à jour. API, worker, PostgreSQL, Redis et MinIO healthy après déploiement.
- Ancienne pile Docker arrêtée explicitement à la demande/avec accord du propriétaire : sept conteneurs de l'ancienne pile stoppés ; conteneurs et volumes conservés. Aucune suppression de données.
- Test SMS réel demandé via Core API Docker : HTTP 200, expiresIn 300, aucun devOtp. Brevo activity filtrée uniquement sur la destination autorisée : HTTP 200, événement rejected. L’événement ne contient pas de champ reason ; cause exacte non déterminée. La réponse /account ne présente qu’un plan email gratuit ; cela ne prouve pas à elle seule l’absence de crédits SMS.
- État : intégration et déploiement SMS terminés, livraison et connexion SMS non validées, blocage fournisseur. Demande de vérification du Sender ID Miadounou pour Côte d’Ivoire, des crédits SMS et des logs détaillés transmise au propriétaire. Aucun renvoi après le rejet.
- Référence fournisseur vérifiée : https://help.brevo.com/hc/en-us/articles/28255350696466-Register-a-Sender-ID-to-send-SMS-messages (enregistrement Sender ID par pays).
- Tentatives auxiliaires d’API temporaire sur port 3002 non démarrées (bootstrap non exporté) ; aucun service temporaire laissé actif, aucun SMS émis par ces tentatives. Seul le test via API Docker a abouti à une demande fournisseur.
- Prochaine étape : après correction fournisseur, demander un nouveau SMS puis vérifier OTP, /me, rejeu et logout. Pas de déclaration de disponibilité production. Email réel précédemment validé ; aucun changement à son adaptateur dans ce lot.

## Correction responsive onboarding et diagnostic OTP email — 2026-10-15
- Périmètre : CLIENT Express / diagnostic BACKEND-INFRA Brevo.
- Objectif : traiter le journal navigateur fourni par le propriétaire (RenderFlex horizontal/vertical onboarding et OTP email HTTP 503).
- Fonctionnalités réellement terminées : onboarding défilable sur fenêtres étroites/basses, hauteur image bornée et défilement du contenu des diapositives ; tests viewport mobile, paysage, largeur 1 pixel et texte agrandi. Aucun changement de navigation ni contrat API.
- Fichiers modifiés : express/lib/features/startup/onboarding_page.dart ; express/test/onboarding_page_test.dart ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun.
- Tests effectués : flutter test test/onboarding_page_test.dart test/auth_flow_test.dart, première exécution terminée avec 4/4 réussis ; seconde exécution de confirmation et analyse ciblée encore en cours au moment de cette entrée.
- Diagnostic réel : depuis API Docker, Brevo /account et /senders retournent 401 ; clé du conteneur identique à backend/.env (comparaison en mémoire sans affichage), clé du fichier également refusée 401, pas une clé SMTP selon son préfixe. Le 503 observé dans le journal concerne bien Email provider unavailable. Cause exacte de révocation/refus de clé non déterminée.
- Tests non effectués : nouveau test email réel après renouvellement de clé ; inspection visuelle navigateur et build de production ; tests backend non relancés car aucun changement backend.
- Décisions / blocages : demander au propriétaire une nouvelle clé API Brevo enregistrée uniquement dans backend/.env ; ne pas renvoyer tant que la clé est refusée. Rejet SMS antérieur et validation Sender ID restent distincts de ce nouveau problème de clé.
- Prochaine étape : confirmer l’analyse Flutter, puis recharger API/worker et retester l’accès Brevo après remplacement de la clé. Aucun secret ou identifiant personnel enregistré dans ce journal.

### Résultats finaux responsive et nouvelle tentative de clé — 2026-10-15
- Deuxième exécution ciblée Flutter terminée : 4/4 réussis (onboarding responsive et 3 parcours OTP). Analyse ciblée encore en cours à cet instant.
- Après confirmation de nouvelle clé par le propriétaire, lecture fraîche de backend/.env et GET Brevo /account : 401. Déploiement volontairement non déclenché (contrôle préalable échoué). Configuration fichier : une seule entrée BREVO_API_KEY, préfixe API correct, ni caractères de contrôle ni espaces extérieurs. Aucune valeur exposée. Nouvelle demande de vérification clé active/copie complète et sauvegarde transmise au propriétaire.
- Le problème de clé reste bloquant pour l’email ; rejet SMS précédent reste à diagnostiquer séparément. Pas de nouvel email/SMS envoyé pendant cette reprise.

### Cause précise du refus Brevo identifiée — 2026-10-15
- Périmètre : INFRA / diagnostic OTP Brevo.
- Après nouvelle sauvegarde propriétaire : Brevo /account HTTP 401, aucun redéploiement déclenché.
- Lecture du corps fournisseur avec masquage des données sensibles : code unauthorized, refus explicite pour adresse IP non reconnue, réglage https://app.brevo.com/security/authorised_ips. Les diagnostics précédents concluant trop vite à une clé invalide sont corrigés : 401 seul ne prouve pas une clé incorrecte ; blocage IP confirmé ici.
- Action propriétaire demandée : autoriser précisément l’IP du poste dans Brevo en conservant les restrictions, puis confirmer. Aucune modification de sécurité du compte effectuée par l’agent.
- Vérification complémentaire : analyse ciblée onboarding_page.dart et onboarding_page_test.dart terminée code 0, No issues found. Les quatre tests ciblés avaient déjà réussi.
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement dans cette reprise. Aucun changement API/table/événement, aucun envoi réel ni redémarrage de services.
- Prochaine étape : après autorisation IP, vérifier /account depuis poste et conteneur, recharger la configuration si valide, puis tester email ; SMS reste soumis au rejet fournisseur précédent et au Sender ID.

### Fichier IP Brevo demandé — 2026-10-15
- Périmètre : INFRA / documentation ; objectif : fournir les IP exactes à autoriser.
- Fichier créé : docs/api/BREVO_IPS_A_AUTORISER.md ; journal actualisé.
- Vérification : GET Brevo /account depuis le poste et le conteneur API, tous deux HTTP 401 avec la même IP non reconnue. Adresse exacte et masque /32 consignés uniquement dans le guide demandé ; aucune clé exposée.
- Aucun contrat, table ou événement modifié ; aucun envoi email/SMS effectué. Tests applicatifs non relancés (documentation uniquement).
- Prochaine étape : propriétaire autorise l’IP, puis contrôle d’accès Brevo et reprise des tests réels.

## Reprise après autorisation IP Brevo — 2026-10-15
- Périmètre : INFRA / BACKEND OTP email et SMS.
- Objectif : reprendre l’accès Brevo et les essais réels après autorisation IP par le propriétaire.
- Résultats : Brevo /account HTTP 200 depuis le poste puis depuis API Docker ; API et worker recréés sans rebuild en chargeant explicitement les valeurs actuelles de backend/.env. Runtime AUTH_DEV_OTP=false et SMS_PROVIDER=brevo confirmés. API, worker, PostgreSQL, Redis et MinIO healthy.
- Essais réels : demandes email et SMS sur les destinations déjà autorisées, HTTP 200 chacune, expiresIn=300 et aucun devOtp. Activité Brevo : email récent requests puis delivered ; SMS récent rejected sans motif fourni. L’autorisation IP est donc corrigée ; livraison SMS toujours non validée.
- Fichiers modifiés : docs/PROJECT_STATE.md uniquement dans ce lot ; aucune API/table/événement modifié, aucun secret affiché. Configuration chargée dans les conteneurs sans réécrire le fichier utilisateur.
- Tests non effectués : vérification du nouvel OTP email (code demandé au propriétaire), vérification OTP SMS impossible après rejet ; suites applicatives non relancées pour ce rechargement de configuration.
- Blocage : vérifier dans Brevo l’approbation Sender ID Miadounou pour Côte d’Ivoire, les crédits et logs SMS détaillés ; ne pas attribuer arbitrairement le rejet à une cause non fournie par l’API.
- Prochaine étape : vérifier le code du dernier email si reçu dans sa période de validité ; résoudre le rejet fournisseur SMS avant nouvel essai. Aucun OTP, jeton ou destinataire personnel consigné.

## Compléments Express — 2026-10-15
- Date : 2026-10-15.
- Périmètre : CLIENT Express, checkout / paiement / compte.
- Objectif du lot : commencer la finalisation des lacunes identifiées dans le code existant.
- Fonctionnalités réellement implémentées : champs bancaires/Mobile Money réservés au mode démo ; lien de paiement HTTPS exigé ; reprise de la commande déjà créée après échec ouverture navigateur ; clés idempotentes réutilisées par devis et commande pendant la vie du repository ; erreur de sauvegarde profil visible ; information confidentialité corrigée pour le mode API réel.
- Fichiers modifiés : express/lib/features/checkout/payment_page.dart ; express/lib/core/repositories/http_repositories.dart ; express/lib/features/account/settings_pages.dart ; express/test/http_api_repositories_test.dart ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun ; contrats existants orders/payment-intents réutilisés.
- Tests effectués et résultats : test de régression ajouté pour échec paiement HTTP 503 puis reprise avec mêmes clés. Commandes dart format, flutter test --no-pub et flutter analyze --no-pub --no-fatal-infos lancées, aucun résultat obtenu à la rédaction. Ne pas considérer les tests comme réussis.
- Tests non effectués : paiement fournisseur réel, tests visuels et appareils, builds ; suites Flutter sans résultat confirmé.
- Décisions prises : conserver backend central et validation paiement serveur ; ne pas fabriquer une réussite de paiement. Corrections limitées au client.
- Incohérences / risques connus : finalisation globale non terminée. Clés de reprise conservées uniquement en mémoire, pas après redémarrage. Export/suppression compte non raccordés ; Cake Builder réel et parrainage restent à compléter selon contrats ; README Express ancien sur paiement. Configuration CinetPay/FCM/Mapbox et parcours bout en bout non vérifiés dans ce lot.
- Prochaine tâche recommandée : débloquer exécution SDK Flutter, valider tests ajoutés et analyse, puis compléter reprise paiement depuis historique et persistance idempotence avant validation E2E.

### Résultat des vérifications du lot Express
- flutter test --no-pub (avec accès SDK) : 27/27 tests réussis, dont reprise checkout après HTTP 503.
- dart format : quatre fichiers formatés ; commande sortie 1 après formatage à cause d’un refus d’accès au fichier de télémétrie Dart hors workspace. Aucun diagnostic syntaxique retourné.
- Analyse Flutter relancée avec accès SDK ; résultat à confirmer.
- Documentation complémentaire : express/README.md actualisé pour refléter le raccordement CinetPay existant, sans prétendre à un paiement réel validé.

## Express — reprise paiement, annulation et préférences serveur — 2026-10-15
- Date : 2026-10-15.
- Périmètre : CLIENT Express / commandes et compte ; backend central existant.
- Objectif du lot : poursuivre la finalisation par parcours verticaux disponibles dans les contrats adoptés.
- Fonctionnalités réellement terminées : reprise paiement depuis historique/détail via payment-intents avec HTTPS obligatoire, refus mock et URL avec credentials ; annulation confirmée via orders/:id/cancel avec idempotence et verrou UI ; conservation articles/adresse lors de réponse annulation sans snapshots ; statut commande annulée prioritaire sur livraison OFFERED ; badge paiement en attente ; chargement détail par lien direct avec erreur/retry ; préférences promotions/loyalty lues et enregistrées via me en conservant autres clés ; échec sauvegarde sans fausse bascule ; canaux notifications SMS/email désactivés en mode réel.
- Fichiers modifiés : express/lib/core/repositories/{repositories.dart,http_repositories.dart,mock_repositories.dart} ; express/lib/core/state/{order_controller.dart,session_controller.dart} ; express/lib/features/orders/{order_actions.dart,orders_page.dart,order_tracking_page.dart} ; express/lib/features/account/settings_pages.dart ; express/test/{http_api_repositories_test.dart,order_detail_test.dart} ; express/README.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun ; méthodes Flutter ajoutées aux repositories existants, mocks explicitement conservés.
- Tests effectués et résultats : suite Flutter complète après préférences 30/30 réussis ; test widget ajouté ensuite (chargement direct, erreur/retry, refus puis confirmation annulation) initialement échoué car bouton hors viewport, corrigé par défilement ; dernière suite ciblée order_detail + http_api_repositories : 16/16 réussis. dart format réussi. Analyse intermédiaire code 0, 23 infos de style et aucune erreur/avertissement ; analyse finale relancée après détail et mapping, résultat à compléter.
- Tests non effectués : paiement/remboursement fournisseur réel, appareil physique, inspection navigateur, build et E2E partagé Express/Admin/Dely. Backend non modifié, suites backend non relancées.
- Décisions prises : le serveur décide éligibilité paiement/annulation et exécute remboursements ; ne pas assimiler annulation à remboursement déjà reçu. Ne pas réutiliser OTP SMS/email comme canaux de notification opérationnels.
- Incohérences / risques connus : export/suppression compte et parrainage sans endpoint disponible ; Cake Builder réel sans contrat dédié identifié ; idempotence client en mémoire seulement. PATCH me ne fournit pas de contrôle de concurrence des préférences entre appareils. Finalisation globale et disponibilité production non déclarées.
- Prochaine tâche recommandée : préparer et implémenter les contrats manquants compte/Cake Builder par lots documentés, puis E2E de commande/paiement/production/livraison sur environnement configuré.
- Résultat final analyse : flutter analyze --no-pub --no-fatal-infos code 0, aucune erreur/avertissement, 24 informations de style. Test widget et suite HTTP ciblée : 16/16 réussis après dernière correction.

## Express — confidentialité, export et demande de suppression — 2026-10-15
- Date : 2026-10-15.
- Périmètre : CLIENT Express / BACKEND Customers ; support Admin central réutilisé.
- Objectif du lot : remplacer les boutons compte sans action par un export utilisateur et une demande de suppression traçable.
- Fonctionnalités réellement implémentées : export JSON consultable/copiable dans Express ; lecture de toutes les pages des sections profil, adresses, commandes, favoris, fidélité, tickets/messages, planifications et abonnements ; aucun résultat partiel publié en cas d’échec ; projection explicite sans credentials ; backend limité à CUSTOMER et propriétaire bearer ; demande de suppression confirmée, ticket support + premier message + audit + outbox atomiques ; déduplication demande ouverte/en cours et reprise idempotente ; lien vers suivi du ticket ; mocks identifiés, aucune demande réelle en mode démo.
- Fichiers modifiés : backend/src/modules/customers/{privacy.ts,customers.module.ts} ; backend/test/customers.test.cjs ; backend/test/identity/identity.test.cjs ; express/lib/core/repositories/{repositories.dart,http_repositories.dart,mock_repositories.dart} ; express/lib/core/state/privacy_controller.dart ; express/lib/features/account/{privacy_tools.dart,settings_pages.dart} ; express/test/privacy_test.dart ; express/README.md ; docs/API.md ; docs/api/PRIVACY.md ; docs/PROJECT_STATE.md. Artefacts backend/dist régénérés par npm test/build.
- API / tables / événements modifiés : ajout GET /api/v1/me/data-export/:section et POST /api/v1/me/deletion-requests ; audit privacy.deletion_requested ; événement support.ticket_created.v1 existant réutilisé. Aucun changement de table, migration ou contrat Dely/Admin.
- Tests effectués et résultats : npm run lint code 0 ; compilation npm test réussie ; suite backend initiale 169 réussites / 1 échec / 2 ignorés, ancien test webhook OTP dépendant de SMS_PROVIDER environnant ; test isolé explicitement sur webhook et variable restaurée ; seconde suite backend 170 réussites / 0 échec / 2 ignorés. Deux tests supplémentaires messages/rollback ajoutés ensuite : suite customers 28/28 réussis. Suite Flutter complète 34/34 réussis ; après finalisation clé de reprise, privacy_test 3/3 réussis. Analyse Flutter code 0, aucune erreur/avertissement, 25 infos ; format Dart code 0.
- Tests non effectués : PostgreSQL réel/concurrence des nouveaux parcours, installation appareils, inspection navigateur, builds mobile/Web, déploiement API et E2E réel. Deux tests backend optionnels ignorés selon configuration existante.
- Décisions prises : suppression = demande de traitement suivie, compte encore actif ; aucune prétention d’anonymisation exécutée ni de conformité réglementaire validée. Écritures financières préservées. Aucune nouvelle dépendance externe. Export par consultation/copie JSON, sans téléchargement de fichier natif dans ce lot.
- Incohérences / risques connus : API active doit être redéployée pour exposer les nouvelles routes ; aucun redéploiement effectué. Export limité aux sections documentées, sans instantané global et sans pièces jointes/journaux techniques ; modifications concurrentes peuvent affecter pagination. Traitement effectif suppression/anonymisation et politique de conservation restent à définir/implémenter. Demandes globales support accessibles aux ADMIN, pas aux STAFF limités à cuisine selon règles existantes. Parrainage et Cake Builder réel restent manquants.
- Prochaine tâche recommandée : déployer le lot sur environnement de test et vérifier ces routes avec un compte dédié ; compléter le traitement opérationnel de suppression puis le Cake Builder serveur et le parrainage par tranches testées.

## Audit global Miadounou Admin — 2026-10-15
- Date : 2026-10-15.
- Périmètre : ADMIN Flutter Web existant et contrats BACKEND partagés ; impacts Express/Dely examinés, sans audit exhaustif de ces deux applications.
- Objectif du lot : auditer les fonctionnalités et produire un rapport global demandé par le propriétaire.
- Fonctionnalités réellement terminées : inventaire des 17 entrées du menu, auth et modules absents support/achats ; distinction connecté partiel/démonstration ; 12 constats priorisés et plan de correction. Quatre défauts reproduits sans réseau réel : mapping KDS perd options/notes/allergènes, reprises remboursement changent de clé, refresh financier abandonne dates, déconnexion distante en erreur laisse état UI authentifié après effacement tokens.
- Fichiers modifiés : docs/testing/ADMIN_AUDIT_2026-10-15.md ; docs/testing/admin_audit_probes_test.dart ; docs/PROJECT_STATE.md. Aucun fichier applicatif modifié dans ce lot.
- API / tables / événements modifiés : aucun ; aucune opération métier réelle, migration ou déploiement.
- Tests effectués et résultats : Flutter Admin 17/17 réussis (10 HTTP mockés + 7 widgets démo/local) ; analyse standard code 1 pour 4 infos, aucune erreur/avertissement ; tests backend Admin 19/19 réussis ; sondes audit 4/4 réussies, confirmant les comportements problématiques plutôt que leur correction. Première exécution des trois premières sondes 3/3, puis ajout sonde KDS et exécution finale 4/4.
- Tests non effectués : UI authentifiée avec compte réel, inspection navigateur, PostgreSQL réel/concurrence, build, CI distante, paiements/remboursements/GPS réels, E2E Express/Admin/Dely et sécurité exhaustive.
- Décisions prises : conserver prototype Flutter et cible Next.js de production ; ne pas corriger l’application pendant un audit demandé ; ne pas assimiler 6 entrées API CORE sur 17 à un pourcentage de complétude. Sondes conservées hors de admin/test, à mettre à jour/supprimer lors des corrections.
- Incohérences / risques connus : options cuisine perdues ; période dashboard 30 jours affichée comme aujourd’hui ; sélection cuisine locale sans effet sur périmètre réel ; listes première page 100 éléments ; KDS sans actualisation automatique ; modules dispatch/livreurs/CRM/audit/personnel/marketing locaux ; support absent de l’interface malgré contrats existants. Rapport détaille preuves et limites. Aucun verdict prêt production.
- Prochaine tâche recommandée : corriger AUD-01 (snapshot KDS structuré), puis AUD-02 (sélection cuisine), AUD-04 (pagination), dates/finances/reprises et actualisation ; raccorder ensuite dispatch/livreurs/support.

## Plan complet de correction et d’implémentation Admin — 2026-10-15
- Date : 2026-10-15.
- Périmètre : ADMIN, dépendances BACKEND/INFRA et impacts Express/Dely.
- Objectif du lot : transformer l’audit demandé en plan exécutable complet, sans démarrer l’implémentation.
- Fonctionnalités réellement terminées : document docs/ADMIN_IMPLEMENTATION_PLAN.md créé ; 17 lots L00–L16, dépendances, tailles relatives sans délais inventés, actions, contrats existants/manquants, fichiers concernés et critères d’acceptation ; matrices couverture modules et AUD-01–AUD-12 ; jalons pilote contrôlé/production ; premier lot KDS défini.
- Fichiers modifiés : docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun ; extensions futures identifiées comme travaux à concevoir, aucune migration adoptée ou exécutée.
- Tests effectués et résultats : relecture de l’audit et vérification des contrôleurs Admin/notifications/dispatch pour distinguer contrats disponibles et manquants ; contrôle documentaire de couverture des 12 constats et 17 lots effectué après écriture.
- Tests non effectués : suites Flutter/backend, builds et E2E non rejoués, aucun code applicatif modifié ; les résultats d’audit restent la référence de départ et ne sont pas des validations de fonctionnalités nouvelles.
- Décisions prises : préserver prototype Flutter et cible officielle Next.js ; proposer corrections urgentes sur l’existant et nouveaux modules de production sur projet dédié après ADR, sans duplication systématique. Permissions fines et contrats à compléter au serveur central ; suppression compte = demande tant que traitement effectif non spécifié. IA avancée après socle opérationnel.
- Incohérences / risques connus : planning calendaire non chiffré faute de capacité/env/décisions ; politique de conservation, matrice rôles, adaptation règlements et envois campagnes à définir aux lots concernés ; aucun déploiement ou verdict production.
- Prochaine tâche recommandée : lancer vérification minimale L00 du snapshot puis L01 (KDS/détail commande complets), convertir sonde AUD-01 en test de non-régression et poursuivre selon dépendances du plan.

## Implémentation Admin L01 — snapshot complet KDS et commande — 2026-10-15
- Date : 2026-10-15.
- Périmètre : ADMIN Flutter Web existant ; contrats du Core API inchangés.
- Objectif du lot : démarrer le plan par AUD-01, conserver et afficher intégralement les informations de préparation commandées.
- Fonctionnalités réellement terminées : modèles immuables AdminOrderedItem/AdminOrderedOption depuis snapshot ; conservation identifiants, version produit, quantité, variante, groupes/options, note et allergènes ; listes structurées dans AdminOrderRecord et AdminKdsTicket avec résumés existants conservés ; widget partagé KDS/détail sans troncature, notes article séparées des consignes générales ; détails historiques disponibles, inconnus distingués des listes allergènes vides ; confirmation de contrôle opérateur avant appel serveur prête ; gardes BuildContext du détail corrigées. Exclusions visibles lorsqu’elles sont décrites dans les options/notes du snapshot adopté, sans inventer un champ concurrent.
- Fichiers modifiés : admin/lib/core/order_snapshot.dart ; admin/lib/core/admin_api.dart ; admin/lib/features/orders/preparation_details.dart ; admin/lib/main.dart ; admin/test/preparation_snapshot_test.dart ; docs/testing/admin_audit_probes_test.dart ; admin/README.md ; docs/testing/ADMIN_AUDIT_2026-10-15.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/PROJECT_STATE.md. Sortie admin/build/web régénérée.
- API / tables / événements modifiés : aucun. Vérification minimale L00 : commerce/pricing.ts fournit variantLabel, modifiers avec groupTitle/optionLabel, note et allergens ; endpoints détail/tickets exposent les snapshots. ProductionTicket est agrégé par commande, sans suivi détaillé article/poste ; aucun schéma inventé.
- Tests effectués et résultats : 5 nouveaux tests mapping immuable/compatibilité historique et widgets RemoteKitchen (768/1280) / RemoteOrders, tous réussis. Première exécution : 3 réussis, 2 échecs de tap hors viewport après ensureVisible ; ajout du pump de stabilisation du défilement, deuxième exécution 5/5. Suite Admin complète 22/22 réussis. Sondes audit 4/4, AUD-01 désormais non-régression de conservation, trois autres défauts encore reproduits. Analyse finale standard code 1 pour 2 infos d’accolades préexistantes, aucune erreur/avertissement (4 infos au départ). dart format nouveaux fichiers réussi. flutter build web --no-pub code 0, build/web généré, dry-run Wasm réussi ; avertissement font CupertinoIcons non trouvée alors que MaterialIcons présent, aucune dépendance ajoutée pour le masquer.
- Tests non effectués : session ADMIN réelle/navigateur et recette cuisine physique, E2E Express/Admin/Dely, nouvelle suite backend (aucun code backend modifié), suivi serveur par article/poste. Tests Remote utilisent un transport HTTP simulé, pas des commandes réelles.
- Décisions prises : conserver snapshot historique, ne pas recalculer depuis catalogue ; garder résumé et modèle local démo compatibles ; checkbox de contrôle locale au dialogue, règles de transition inchangées et autorité serveur maintenue. Éléments inconnus explicitement non renseignés. Thème clair conservé, aucune nouvelle dépendance.
- Incohérences / risques connus : L01 corrigé et validé automatiquement, pas de validation terrain/production. Confirmation de contrôle non persistée comme preuve individuelle ; suivi détaillé postes/articles nécessite contrat/migration ultérieurs. L00 ADR et environnement recette restent incomplets ; autres constats audit ouverts. Deux infos de style et avertissement font build à traiter séparément.
- Prochaine tâche recommandée : L02, état cuisine réel partagé par UUID, filtres propagés, rejet réponses tardives et protection mutations après changement de cuisine ; conserver le backend central et compléter L00 ADR avant nouveaux modules de production.

## Implémentation Admin L02 — sélection et périmètre cuisines — 2026-10-15
- Date : 2026-10-15.
- Périmètre : ADMIN Flutter Web / BACKEND Admin et filtre de liste dispatch ; Core API unique conservé.
- Objectif du lot : corriger AUD-02 avec sélection réelle, propagation du périmètre et protection contre les données/dialogues obsolètes.
- Fonctionnalités réellement terminées : lecture paginée des cuisines actives autorisées, projection id/nom ; sélection partagée par UUID avec première cuisine explicitement affichée ; STAFF limité à son affectation serveur, vue globale ADMIN en consultation ; sélecteur desktop/tablette ; absence de cuisine bloque modules connectés ; filtres propagés aux collections compatibles du dashboard, commandes, KDS, catalogue, ingrédients, mouvements, recettes et finance ; liste dispatch préparée avec filtre optionnel réel côté serveur ; changement de cuisine efface dashboard, recrée pages/contrôleurs, ferme dialogues, ignore réponses tardives ; contrôleurs détruits ne notifient plus ; mutations anciennes bloquées et aucun rejeu après changement de cuisine pendant refresh ; actions de modification désactivées en vue globale. Indicateur de chargement permanent du dashboard retiré après constat dans tests UI. Remarques d’analyse dans fichiers concernés corrigées.
- Fichiers modifiés : admin/lib/core/{admin_api.dart,kitchen_scope.dart} ; admin/lib/features/shell/kitchen_selector.dart ; admin/lib/main.dart ; admin/test/kitchen_scope_test.dart ; backend/src/modules/admin/{admin.controller.ts,admin.service.ts,test/admin.test.cjs} ; backend/src/modules/drivers/{drivers.dto.ts,drivers.controller.ts,drivers.service.ts} ; backend/test/drivers.test.cjs ; admin/README.md ; docs/API.md ; docs/api/ADMIN_KITCHEN_SCOPE.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/testing/ADMIN_AUDIT_2026-10-15.md ; docs/PROJECT_STATE.md. backend/dist et admin/build/web régénérés par compilation.
- API / tables / événements modifiés : ajout GET /api/v1/admin/kitchens avec PageDto existant et autorisations ADMIN/STAFF ; extension additive GET /api/v1/admin/dispatch/jobs?kitchenId=<UUID> via DispatchJobsQueryDto spécialisé. Routes et DTO génériques Dely conservés, aucune table/migration/enum/événement modifié. Auth Admin initialise son contexte depuis /me puis nouvelle liste cuisines ; nécessite API à jour.
- Tests effectués et résultats : backend Admin ciblé 20/20 réussis ; premier lot Flutter ciblé 6 réussites / 2 échecs pumpAndSettle dus au spinner permanent après chargement dashboard, corrigé, puis 8/8 réussis ; deux tests ajoutés login STAFF et refresh de session, suite Admin complète 32/32 réussis ; après adaptation du filtre dispatch aux DTO réels, suite L02 ciblée 10/10 réussis. Backend complet final npm test : 176 tests, 174 réussis / 0 échec / 2 ignorés. Drivers ciblés après extension : 31 réussis / 1 ignoré. npm run lint réussi. Analyse finale Flutter code 0 : No issues found. Format Dart réussi. Build Web code 0, dry-run Wasm réussi ; avertissement font CupertinoIcons déjà observé dans L01, MaterialIcons disponible.
- Tests non effectués : PostgreSQL réel/concurrence des nouveaux parcours (deux tests optionnels ignorés), session/navigateur avec vrais comptes ADMIN/STAFF, déploiement API/Web et E2E physique Express/Admin/Dely. Les tests UI utilisent HTTP simulé et les tests backend des doubles Prisma.
- Décisions prises : liste autorisée indépendante du dashboard filtré, sans déduire des droits de villes codées en dur ; autorisations serveur inchangées, sélection UI = contexte opérationnel ; vue globale de consultation dans l’interface ; choix en mémoire pendant session ; réponses obsolètes rejetées, pas de rollback d’une mutation déjà transmise avant changement ; ne pas ajouter de kitchenId aux DTO d’offres/détail qui ne l’acceptent pas. Aucune nouvelle dépendance, aucun remplacement Flutter/Next.js.
- Incohérences / risques connus : nouvelle route exige déploiement API avant/avec Admin mis à jour ; déploiement non effectué dans ce lot. Interface dispatch toujours démo jusqu’à L08 malgré filtre serveur préparé. Liste des cuisines chargée à la connexion, sans synchronisation temps réel des changements de droits/activation ; serveur continue de refuser les accès interdits. Administration/historique des cuisines inactives à préciser en lots réseau/finance. Le dashboard réel trouvé au démarrage utilise déjà une borne de jour UTC, différente de la photographie de l’audit ; L02 conserve ce comportement, le fuseau métier restant à traiter en L04. Autres constats d’audit restent ouverts.
- Prochaine tâche recommandée : L03, pagination/recherche/filtres serveur au-delà des 100 premiers résultats, puis L04 dates/indicateurs ; déployer L02 sur environnement de recette et vérifier deux cuisines avec ADMIN et STAFF dédiés.


## Admin L03 — tranche 1 : suppression de la troncature — 2026-10-15
- Date : 2026-10-15.
- Périmètre : ADMIN Flutter Web ; backend central et cible Next.js conservés.
- Objectif du lot : rendre accessibles les collections au-delà des 100 premiers résultats.
- Fonctionnalités réellement terminées : lecture séquentielle de toutes les pages des commandes, KDS, produits, catégories, ingrédients, mouvements, recettes, paiements, remboursements et réconciliation ; paramètres conservés sur chaque requête ; interruption après changement de cuisine ; rejet des doublons, changements de total et réponses incomplètes plutôt que publication d'une collection partielle ; recherche commandes conservée après mutation/refresh ; période finance conservée après refresh, resetPeriod explicite disponible.
- Fichiers modifiés : admin/lib/core/admin_api.dart ; admin/test/pagination_test.dart ; docs/testing/admin_audit_probes_test.dart ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : aucun ; consommation des contrats page/limit/total existants. Réconciliation identifiée par payment.id.
- Tests effectués et résultats : flutter test --no-pub : 37/37 réussis, incluant 275 lignes sur trois pages et quatre cas de collections incohérentes ; analyse finale sans problème ; sondes audit 4/4 réussies (AUD-06 actualisé pour la conservation des dates).
- Tests non effectués : build Web, backend (inchangé), navigateur réel, PostgreSQL et E2E avec comptes réels.
- Décisions prises : tranche intermédiaire de correction de la troncature, publication seulement après collecte complète ; aucune dépendance ajoutée.
- Incohérences / risques connus : L03 reste en cours. Chargement intégral augmente mémoire et latence pour les grands historiques ; les contrôles de pages visibles, debounce et filtres serveur depuis l'UI restent à implémenter. Les recherches locales portent désormais sur la collection complète, mais ne remplacent pas les recherches serveur demandées. Une pagination offset ne garantit pas un snapshot pendant des écritures concurrentes ; les incohérences détectables sont refusées et nécessitent actualisation. Les données précédemment affichées peuvent rester visibles pendant une erreur de refresh, avec message d'erreur ; ne pas les interpréter comme un état nouvellement vérifié. AUD-06 n'est pas entièrement clos : fuseaux/définitions d'indicateurs relèvent de L04.
- Prochaine tâche recommandée : poursuivre L03 avec pagination contrôlée/progressive dans les écrans et recherches/filtres serveur, puis L04. Ne pas déclarer L03 terminé sur la seule collecte automatique.


## Admin L03 — tranche 2 : pages visibles et recherche serveur — 2026-10-15
- Date : 2026-10-15.
- Périmètre : ADMIN Flutter Web / BACKEND NestJS ; architecture commune Express/Admin/Dely conservée.
- Objectif du lot : remplacer la collecte intégrale des listes opérationnelles par des pages bornées et terminer le raccordement des recherches/filtres de L03.
- Fonctionnalités réellement terminées : navigation précédent/suivant de 25 lignes sur commandes, KDS, catalogue, ingrédients, mouvements, recettes, paiements, remboursements et réconciliation ; affichés/total et page, liste vide distincte de filtre sans résultat, erreur de refresh distincte d'un résultat vérifié ; états de page/recherche indépendants pour stocks et finance ; recherches serveur normalisées et debounce 350 ms avec invalidation immédiate des anciennes réponses ; filtres de commande dérivés des états existants et catégorie par UUID ou sans catégorie ; nom/téléphone client recherchés avant pagination ; champs recherchables documentés ; recherche financière paramétrée SQL et même prédicat sur count ; pages/filtres/cuisine/période retenus aux refresh/retry/mutations ; retour à dernière page existante après suppression ; choix exhaustifs des recettes chargés seulement à ouverture ; mouvements de stock actualisés après ajustement et bornes gardées entre navigations ; réconciliation et compteurs KDS/stock faible explicitement limités à la page ; état livraison lu séparément de FULFILLING pour l'affichage ; paramètres OpenAPI générés depuis DTO décorés.
- Fichiers modifiés : admin/lib/core/admin_api.dart ; admin/lib/core/list_query.dart (nouveau) ; admin/lib/features/shell/pagination_bar.dart (nouveau) ; admin/lib/main.dart ; admin/test/paged_lists_test.dart (nouveau) ; backend/src/modules/admin/{admin.dto.ts,admin.controller.ts,admin.service.ts,test/admin.test.cjs} ; admin/README.md ; docs/API.md ; docs/api/ADMIN_PAGINATION_SEARCH.md (nouveau) ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/testing/ADMIN_AUDIT_2026-10-15.md ; docs/PROJECT_STATE.md. Build Web et backend/dist régénérés par compilation. Formatage Dart appliqué, notamment dans le fichier principal existant.
- API / tables / événements modifiés : extension additive GET /admin/orders avec view (groupe de consultation, pas un nouvel enum métier) ; GET /admin/catalog/products avec categoryId ou uncategorized exclusifs ; search déjà accepté par DTO exploité pour clients/téléphones commandes, KDS, mouvements, paiements/remboursements/réconciliation ; Swagger décrit les paramètres et bornes des listes. Aucun changement de table/migration/événement/statut métier ni de route Express/Dely. Ancienne signature Dart sans page conserve lecture exhaustive pour compatibilité/choix de formulaire.
- Tests effectués et résultats : suite Admin complète finale flutter test --no-pub : 49/49 réussis ; 12 tests L03 ciblés réussis, incluant 275 lignes sans doublon/omission, recherche hors première page, filtre après mutation, suppression dernière ligne, debounce/ancienne réponse, choix recettes, indépendance des pages et dates financières, UI commandes/KDS, finance 768/1280 et catalogue sans catégorie. Vérification stock après mutation incluse dans suite finale. Sondes audit : 4/4 réussies (AUD-05/AUD-07 décrivent encore leurs défauts historiques, pas une validation de correction). Analyse Flutter finale sans problème, code 0 après correction des accolades signalées par le formatage. Build Web code 0, dry-run Wasm réussi, avertissement CupertinoIcons connu. Backend npm test : 180 tests, 178 réussis / 0 échec / 2 ignorés ; après ajout du contrôle de document OpenAPI généré, suite Admin ciblée finale 25/25 réussie. npm run lint réussi ; compilation TypeScript complète réussie dans npm test. Aucun changement de production backend après cette compilation.
- Tests non effectués : PostgreSQL réel/charge/concurrence nouvelle recherche, navigateur authentifié avec vrais comptes/cuisines, déploiement API/Web, E2E terrain Express/Admin/Dely. Les nouveaux tests HTTP et Prisma utilisent des données simulées ; le test OpenAPI génère réellement le document Nest en mémoire sans DB.
- Décisions prises : pages à offset conformes au contrat existant, aucune nouvelle dépendance ; collectivités complètes limitées aux choix des formulaires et compatibilité, pas aux écrans opérationnels ; synthèse financière globale à la période indépendante des recherches des listes ; intervalle financier explicite et affiché UTC, nouveau choix de période recalcule les bornes ; incidents de production absents du contrat non inventés ; filtre Problèmes = paiement échoué ou livraison en échec/retour requis. L03 implémenté et qualifié automatiquement, sans déclaration de préparation production.
- Incohérences / risques connus : API à déployer avant Admin pour view/categoryId/uncategorized, déploiement non effectué ; pagination offset stable sur jeu stable mais pas snapshot entre requêtes concurrentes ; choix complets des formulaires coûteux sur très grands catalogues ; limite serveur 10000 pages (25 lignes/page dans l'interface), affiner filtres pour très grands historiques ; filtres de modules réinitialisés après changement de module/cuisine, déconnexion ou rechargement ; recherche UUID commandes/KDS exacte et district JSON sensible à casse, documentés ; fuseau métier/définitions des indicateurs encore L04 ; avertissement font préexistant ; autres constats d'audit L05+ restent ouverts.
- Prochaine tâche recommandée : L04, jour/fuseau métier, périodes et définitions exactes des indicateurs ; recette PostgreSQL et navigateur de L02/L03 avant déploiement pilote.


## Admin L04 — dates, fuseau métier et indicateurs — 2026-10-16
- Date : 2026-10-16 (lot commencé le 15, finalisé après changement de date).
- Périmètre : ADMIN Flutter Web / BACKEND reporting ; Express/Dely et machines à états conservés.
- Objectif du lot : corriger AUD-03/AUD-06, définir les périodes et distinguer valeur des commandes, confirmations financières et instantanés opérationnels.
- Fonctionnalités réellement terminées : BUSINESS_TIMEZONE IANA validé au démarrage, UTC par défaut de compatibilité ; calcul serveur du jour et de 7/30/90 dates civiles avec DST/minuit sauté ; bornes ISO normalisées, fuseau, libellé et generatedAt retournés ; finance mémorise la période résolue dans la session API pour refresh/retry/pagination/recherche/retour navigation et l'efface au logout ; réponse tardive d'une ancienne sélection ignorée ; métadonnées absentes refusées explicitement ; dashboard propose périodes et actualisation réelle, se recharge au retour, garde snapshot/date vérifiés en cas d'erreur ; pas de courbe fictive dans parcours réel sans API. Commandes créées distinguées de la cohorte payée/non annulée ; paidOrderValue et paidOrders ajoutés, grossRevenue conservé comme alias, panier moyen arrondi au XOF par calcul entier sur le même dénominateur ; stock faible basé sur quantité moins réservations ; encaissements/remboursements confirmés datés par écritures customer_payments, exclusion de la contrepartie comptable, agrégats exacts et net pouvant être négatif ; listes de tentatives/demandes explicitement datées à leur création. Définitions et exemples documentés.
- Fichiers modifiés : backend/src/common/reporting-period.ts (nouveau) ; backend/src/config/env.validation.ts ; backend/.env.example ; backend/src/modules/admin/{admin.dto.ts,admin.controller.ts,admin.service.ts,admin.rules.ts,test/admin.test.cjs} ; admin/lib/core/{admin_api.dart,report_period.dart (nouveau)} ; admin/lib/main.dart ; admin/test/{reporting_test.dart (nouveau),paged_lists_test.dart,support/report_fixture.dart (nouveau)} ; docs/testing/admin_audit_probes_test.dart ; docs/api/ADMIN_REPORTING_METRICS.md (nouveau) ; docs/api/ADMIN_PAGINATION_SEARCH.md ; docs/API.md ; admin/README.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/testing/ADMIN_AUDIT_2026-10-15.md ; docs/PROJECT_STATE.md. backend/dist et admin/build/web régénérés par compilation.
- API / tables / événements modifiés : GET /admin/dashboard et /admin/finance utilisent ReportQueryDto (extension de PeriodDto) avec range=today|7d|30d|90d ; les bornes explicites doivent contenir heure/fuseau et sont exclusives de range. Métadonnées period enrichies, generatedAt et metricBasis ajoutés, paidOrderValue/paidOrders ajoutés au dashboard. gte/lte, grossRevenue et autres clés existantes conservés. Définition temporelle de grossCollected/refunded corrigée vers LedgerEntry.createdAt, pas PaymentIntent/Refund.createdAt ; définition des listes inchangée. Aucune table/migration/écriture/statut/événement/route Express ou Dely modifiés. Variable exemple ajoutée, aucun environnement actif modifié.
- Tests effectués et résultats : backend Admin ciblé 29/29 réussis ; suite backend npm test : 185 tests, 183 réussis / 0 échec / 2 ignorés ; après compatibilité des fractions ISO jusqu'à 9 chiffres normalisées à la milliseconde, suite ciblée finale 29/29, npm run lint et npm run build finaux réussis. Tests métier : minuit Africa/Lagos, journées 23/25h America/New_York, minuit sauté Sao_Paulo, presets calendaires, bornes ambiguës/inversées et fractions ISO, cohortes annulées/non payées/remboursées, arrondi entier, double écriture non doublée, remboursements partiels/antérieurs et net négatif. Premier passage Flutter : 3 échecs finance dus aux fixtures HTTP accentuées sans charset UTF-8 ; fixtures corrigées, passage ciblé 13/13 puis suite complète finale 58/58 réussie. Neuf tests de reporting ajoutés : 7/90 jours après erreur/refresh/recréation contrôleur, réponses tardives, logout, métadonnées manquantes, dashboard réel/synchronisation/erreur, retour finance. Sondes audit 4/4 réussies (AUD-05/AUD-07 restent des descriptions des défauts à traiter en L05). Analyse finale Flutter : No issues found, code 0 après corrections d'accolades dans tests. Format Dart réussi. Build Web code 0, dry-run Wasm réussi, avertissement CupertinoIcons connu.
- Tests non effectués : PostgreSQL réel et plan/charge des requêtes agrégées, navigateurs avec vrais comptes et données financières, changement de date terrain en environnement configuré, déploiement API/Web, E2E physique des trois applications. Les tests HTTP/Prisma utilisent des fixtures/doubles identifiés ; génération OpenAPI testée en mémoire dans la suite existante.
- Décisions prises : fuseau global configurable plutôt que supposer ville/pays de lancement ; UTC conserve valeur antérieure faute de configuration explicitement validée ; presets = dates civiles incluant aujourd'hui jusqu'au calcul ; bornes inclusives gte/lte maintenues ; précision ISO normalisée à la milliseconde comme le parseur existant. Finance conserve exactement son intervalle, rechoisir un preset le recalcule ; dashboard courant recalcule son preset à l'actualisation. Flux financiers lus depuis les écritures de confirmation existantes, pas de timestamp prestataire inventé ni de backfill automatique ; solde net de période distinct d'une marge. Aucune dépendance ajoutée.
- Incohérences / risques connus : configurer le fuseau du marché réel avant pilote ; backend à déployer avant Admin qui attend les métadonnées de période ; changement de définition financière à annoncer aux consommateurs/exports historiques. Période finance fixe n'inclut pas les nouvelles écritures postérieures à sa borne : rechoisir le preset pour avancer cette borne. Cohorte dashboard basée sur état actuel des commandes, pas un journal comptable figé. Historiques marqués payés/remboursés sans écritures de registre non reconstitués ; contrôler via réconciliation avant pilote. Requêtes exactes sans nouvel index non mesurées sur gros volume. Avertissement font préexistant. Robustesse de session, clés de reprise des mutations et autres constats restent L05+ ; aucune déclaration de préparation production.
- Prochaine tâche recommandée : L05, intentions de mutation à clé stable, reprise après réponse perdue et sortie locale de session même si logout distant échoue ; recette PostgreSQL/navigateur et configuration réelle du fuseau pour L02–L04 avant déploiement pilote.

# Lot L05 — reprises de mutations et sessions robustes — 2026-10-16

- Date : 2026-10-16 (Africa/Lagos).
- Périmètre : ADMIN prototype Flutter Web + BACKEND Core API partagé ; Express/Dely conservent leurs services métier et contrats existants. Next.js demeure la cible de production.
- Objectif du lot : reprendre une mutation sensible avec la même clé et le même contenu après réponse perdue/rechargement ; empêcher les doubles clics ; sortir localement d'une session même hors ligne et coordonner les renouvellements.
- Fonctionnalités réellement terminées : intentions durables personnelles, validation et empreinte du contenu figé, contrôle des droits/affectation/cuisine à chaque accès, verrou atomique par utilisateur/ressource et bail d'exécution ; lien empreinte/reçu dans la transaction métier et rejet d'une ancienne exécution remplacée ; réconciliation d'un reçu committé avant reprise ; abandon limité aux intentions jamais démarrées, classement limité aux résultats terminaux. Annulations, remboursements, KDS, ajustements ingrédient/produit, archivage, réception achats et dispatch délèguent aux services existants. Flutter utilise cette voie par défaut et affiche les reprises avec contenu figé ; restauration serveur après reconnexion, verrou des contrôleurs, rafraîchissement après reprise. Délai HTTP 20 s, corps et clé conservés au renouvellement, refresh partagé avec gestion des 401 tardifs, sortie locale immédiate et protection contre les réponses tardives de logout/refresh. Stratégie BFF/cookies/CSRF Next.js définie, non implémentée. Écrans achats/dispatch à raccorder dans L11/L08.
- Fichiers modifiés : backend/prisma/schema.prisma et migration 202610160001_admin_mutation_intents ; backend/src/common/business.ts, mutation-execution.ts ; backend/src/modules/admin/admin.module.ts, admin.controller.ts, admin.service.ts, mutation-intents.dto.ts, mutation-intents.controller.ts, mutation-intents.service.ts, test/mutation-intents.test.cjs ; admin/lib/core/admin_api.dart, mutation_intent.dart, lib/features/shell/mutation_recovery.dart, lib/main.dart ; admin/test/admin_api_test.dart, kitchen_scope_test.dart, paged_lists_test.dart, preparation_snapshot_test.dart, mutation_session_test.dart, support/mutation_backend.dart ; docs/testing/admin_audit_probes_test.dart, docs/api/ADMIN_MUTATION_RECOVERY.md, docs/ADMIN_IMPLEMENTATION_PLAN.md, admin/README.md et ce journal.
- API / tables / événements modifiés : table AdminMutationIntent avec FK et index unique partiel des intentions non résolues ; six routes authentifiées /api/v1/admin/mutation-intents (préparer, lister, lire, exécuter, abandonner, classer). Archivage produit accepte désormais une clé d'idempotence optionnelle pour préserver l'ancien contrat. Les routes métier natives restent compatibles ; nouvelles intentions requièrent la migration. Aucun nouvel état de commande/paiement/production/livraison ni événement métier concurrent.
- Tests effectués et résultats : Prisma generate réussi, schéma Prisma validé ; backend npm test 192 tests, 190 réussis / 0 échec / 2 intégrations PostgreSQL optionnelles ignorées ; lint et build backend réussis. Sept nouveaux tests backend couvrent contenu/UUID, concurrence, réponse perdue après commit, reprise sur nouvelle instance, droits/cuisines, erreurs/expiration/abandon, clôture unique et rejet d'un jeton d'exécution remplacé ; doubles explicites avec le vrai helper idempotent, sans DB réelle. Admin ciblé 42/42 puis L05 + sondes audit 17/17 (13 nouveaux tests Admin et 4 sondes). Première suite complète Admin : 69 réussis / 2 échecs de fixtures KDS restées sur l'ancien appel natif ; fixtures adaptées au contrat durable. Deuxième passage : 70 réussis / 1 échec, cas ajustement ingrédient manquant dans le double de test ; double complété. Suite complète finale flutter test --no-pub --concurrency=2 : 71/71 réussis, aucun échec. Analyse Flutter finale : No issues found (code 0). Format Dart final : 11 fichiers vérifiés, dont la fixture KDS reformattée. Dernier ajustement : effacer l'ancien message d'erreur après confirmation d'une reprise. Build Web final flutter build web --no-pub réussi (code 0, 754,7 s), dry-run Wasm réussi ; avertissement CupertinoIcons préexistant, MaterialIcons compilé.
- Tests non effectués : application/rollback de migration sur PostgreSQL, concurrence SQL et crash réel multi-processus, E2E navigateur/API avec vrais comptes, paiements/remboursements prestataire, session Next.js et déploiement pilote ; suites Flutter Express/Dely non relancées (aucun fichier mobile modifié).
- Décisions prises : fenêtre de reprise 6 jours, inférieure à la rétention 7 jours des clés métier ; bail 120 s ; une intention incertaine expirée reste bloquée jusqu'à réconciliation manuelle. Aucun token ni intention sensible persisté dans localStorage/sessionStorage : restauration depuis Core API avec authentification fraîche. Les surcharges SDK avec clé explicite restent des contrats natifs dont l'appelant gère lui-même la reprise. CONFIRMED signifie écriture métier enregistrée, pas règlement prestataire confirmé. Le mode global reste en lecture seule.
- Incohérences / risques connus : migration et API à déployer avant Admin ; index unique partiel à préserver dans les migrations Prisma futures. Un changement de rôle/affectation bloque l'accès à une ancienne intention, exigeant réconciliation autorisée. Verrou par utilisateur/ressource, pas fusion des intentions de personnes distinctes. Aucune purge automatique de cette nouvelle table ; rétention et volumétrie à mesurer avant pilote. Logout hors ligne peut laisser une session serveur valable jusqu'à expiration malgré sortie locale effective. Ordre de déploiement et retour arrière conservant les intentions non résolues documentés dans ADMIN_MUTATION_RECOVERY.md. Aucun état de préparation production annoncé.
- Prochaine tâche recommandée : L06, isoler les démonstrations et raccorder actualisation/alertes réelles ; effectuer auparavant la recette PostgreSQL/navigateur L05 dans un environnement autorisé.


## Migration L05 appliquée et lot L06 — 2026-10-16

- Date : 2026-10-16 (Africa/Lagos).
- Périmètre : ADMIN prototype Flutter Web, BACKEND notifications/queues et infrastructure Docker locale ; Express/Dely et machines à états conservés. Next.js reste la cible de production.
- Objectif du lot : appliquer la migration durable L05 puis isoler les démonstrations et raccorder les notifications, la recherche et l'actualisation réelles L06.
- Fonctionnalités réellement terminées : migration 202610160001_admin_mutation_intents appliquée à PostgreSQL local 127.0.0.1:5434/miadounou ; huit migrations à jour. Sauvegarde pg_dump préalable de 145888 octets, archive lisible par pg_restore --list, dans backend/.local-backups/pre-l05-4893e6c723c0478fb43efe44b54ba553.dump, exclue de Git. Vérification transactionnelle PostgreSQL réel : index unique partiel, effet idempotent unique, ancien jeton rejeté ; transaction synthétique entièrement annulée. Notifications personnelles paginées/non-lues/lecture et ouverture de commande après relecture dans le périmètre sélectionné ; recherche serveur de commandes limitée à 25 résultats. Modules non raccordés désactivés en session réelle, données fixes conservées uniquement en mode démo explicite. Actualisation REST 60 s, backoff maximum 300 s, sans chevauchement, suspension en arrière-plan, reprise au premier plan et arrêt au logout ; rejet des réponses tardives et rechargement des contrôleurs actifs en conservant filtres/pagination/périodes. Préférence effective en mémoire de session. Correction du compteur excluant les notifications expirées. Correction complémentaire des IDs BullMQ notifications/remboursements par encodeURIComponent : la version installée rejetait les deux-points des IDs par défaut et bloquait le heartbeat local. Encodage déterministe sans collision, aucune suppression de tâche ni modification d'écriture financière.
- Fichiers modifiés : .gitignore ; admin/lib/core/live_sync.dart, admin_api.dart, features/shell/live_panels.dart, main.dart ; admin/test/live_sync_test.dart, reporting_test.dart, widget_test.dart ; backend/src/modules/notifications/notifications.service.ts, src/infrastructure/queue/queue.service.ts ; backend/scripts/verify-admin-mutations.cjs ; backend/test/notifications.test.cjs, queue-job-ids.test.cjs ; docs/api/ADMIN_LIVE_SYNC.md, ADMIN_MUTATION_RECOVERY.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; admin/README.md et ce journal.
- API / tables / événements modifiés : aucune nouvelle migration L06, route ni enum métier. Migration L05 appliquée seulement localement. Contrats notifications et recherche de commandes réutilisés ; unread-count aligné sur l'expiration de la liste. IDs techniques des queues notifications/remboursements encodés avant ajout ; clés d'idempotence métier inchangées. Aucun événement WebSocket ni abonnement nouveau.
- Tests effectués et résultats : npm run prisma:deploy réussi et prisma migrate status à jour ; script PostgreSQL réel réussit partialUnique=true, idempotentEffects=1, staleExecutorRejected=true, rolledBack=true. Backend final npm test : 194 tests, 192 réussis, 0 échec, 2 intégrations PostgreSQL optionnelles ignorées ; lint backend final réussi après correction queue, build TypeScript final réussi dans npm test et Docker. Vérification PostgreSQL rejouée après remise en service : mêmes invariants confirmés et transaction annulée. Tests queue exécutent le validateur réel BullMQ installé et démontrent le rejet de l'ancien ID. Admin suite finale flutter test --no-pub --concurrency=2 : 77/77 ; six nouveaux tests L06 dont apparition d'une commande payée dans la liste active après un cycle sans clic manuel (double HTTP). Sondes audit : 4/4. Analyse Flutter finale No issues found, code 0 ; format Dart appliqué. Build Web réussi en 91,7 s, dry-run Wasm réussi, avertissement CupertinoIcons préexistant. Images Docker api/worker/migrate reconstruites, API et worker recréés sans toucher aux volumes ; après correction queue, tous deux healthy et heartbeat worker valide. OpenAPI local HTTP 200 expose six opérations de mutation sur cinq chemins ; accès anonyme mutation-intents et notifications HTTP 401.
- Tests non effectués : restauration effective de sauvegarde ou rollback DDL, crash multi-processus, E2E navigateur avec vrais comptes et commande/paiement prestataire ; concurrence financière réelle ; suites Express/Dely non relancées (aucun fichier mobile modifié). Aucun déploiement production.
- Décisions prises : repli REST annoncé car le serveur Socket.IO actuel ne fournit pas de collection cuisine pour découvrir les nouvelles commandes ; inventaire documenté sans prétendre avoir implémenté un client Socket.IO. Notifications personnelles distinctes d'incidents opérationnels. Recherche globale limitée au contrat commandes autorisé ; agrégateur clients/cuisines différé. Dernière lecture vérifiée ne certifie pas tous les services. Encodage des IDs BullMQ au niveau de QueueService, aucune nouvelle dépendance.
- Incohérences / risques connus : Docker Desktop s'est arrêté pendant la première reconstruction, relancé localement puis reconstruction/redémarrage vérifiés. Première suite Admin : 72 réussis/4 échecs (viewport de test et trois fixtures de démonstration sans demoMode explicite) ; fixtures corrigées, suite finale verte. Un diagnostic OpenAPI comptait initialement six chemins au lieu de six opérations : vérification corrigée, contrat complet présent. Tests backend queue initialement incomplets côté double BullMQ, validateur testé directement puis suite complète verte. Le délai nominal d'actualisation inclut le cycle de 60 s et les lectures réseau ; après erreur le backoff s'applique. L'abonnement Socket.IO de collection, les incidents opérationnels, l'agrégateur de recherche et les modules métier suivants restent à implémenter. La santé des conteneurs ne vaut pas validation de paiements ou disponibilité des prestataires push.
- Prochaine tâche recommandée : L07, socle Admin Next.js, IAM granulaire et CI selon l'ADR ; recette navigateur/PostgreSQL réelle L02–L06 avant pilote. Le contrat de collection cuisine et ses tests d'autorisation devront précéder le client Socket.IO complet.


## Lot L07 — socle Next.js, IAM et CI — 2026-10-17

- Date : commencé le 2026-10-16, finalisé le 2026-10-17 (Africa/Lagos).
- Périmètre : ADMIN Next.js nouveau socle, BACKEND IAM/contrats et CI ; prototype Flutter Admin conservé, Express/Dely et règles métier centrales inchangés.
- Objectif du lot : établir la cible web de production et ses sessions serveur, appliquer des permissions métier restrictives sans remplacer ADMIN/STAFF, sécuriser les changements de profils et préparer des contrôles reproductibles.
- Fonctionnalités réellement terminées : ADR 0001 et projet admin-web/ ; shell clair responsive, connexion mot de passe/TOTP existante, restauration après rechargement, cuisines autorisées paginées, dashboard serveur du jour, commandes avec recherche/pagination, gestion de profils des membres existants avec motif et relecture. Les autres modules sont non raccordés/désactivés dans ce nouveau frontend ; leurs parcours Flutter validés sont préservés. Sessions opaques HttpOnly/SameSite Strict/Secure en production, nom de cookie propre à la session pour résister à un logout tardif, stockage Redis chiffré AES-256-GCM, clé serveur obligatoire, durée maximale huit heures, Origin/CSRF, proxy limité, délai réseau borné, renouvellement coordonné entre instances avec CAS et verrou 60 s, suppression avant révocation distante et absence de résurrection après refresh tardif. Aucun jeton exposé au navigateur ni stockage local. Actualisation 60 s avec backoff borné, suspension en arrière-plan, réponses tardives ignorées et compteurs d'authentification/projection séparés. 11 profils et 24 permissions, lecture des capacités serveur et du profil actuel à chaque vérification, contrôle des routes canoniques/casse et des ressources/cuisines existantes. Reprises L05, routes commerce alternatives, support, broadcasts, fichiers privés et abonnements de commandes prennent en compte les profils. Affectation via le service staff existant, audit/outbox, révocation des sessions, verrou transactionnel et relecture du gestionnaire ; retrait de son propre accès et suppression du dernier gestionnaire interdits. Tokens visuels et types générés depuis Swagger partagés. CI Next et Flutter ajoutée, CI backend étendue aux migrations PostgreSQL et à la concurrence IAM.
- Fichiers modifiés : admin-web/ (configuration, package/lockfile, app/, components/, lib/, test/, e2e/, scripts/, README) ; packages/api-contracts/core.openapi.json et core.d.ts ; packages/design-tokens/admin.css ; .gitignore ; .github/workflows/admin.yml et backend.yml ; backend/prisma/schema.prisma et migration 202610160002_admin_permissions ; backend/src/modules/identity/{access,auth.guard,auth.service,identity.module,admin-permissions,admin-capabilities.controller}.ts ; backend/src/common/business.ts ; backend/src/modules/admin/{admin.dto,admin.service,admin.controller,admin.contracts,mutation-intents.service}.ts et test/admin.test.cjs ; backend/src/modules/commerce/{commerce.shared,payments}.ts ; backend/src/modules/customers/customers.service.ts ; backend/src/modules/notifications/notifications.service.ts ; backend/src/modules/storage/storage.module.ts ; backend/src/infrastructure/realtime.ts ; backend/scripts/export-openapi.cjs et verify-admin-iam.cjs ; backend/test/admin-permissions.test.cjs ; backend/package.json ; docs/decisions/0001-admin-nextjs.md, docs/api/ADMIN_IAM.md, docs/ADMIN_IMPLEMENTATION_PLAN.md, README.md et ce journal.
- API / tables / événements modifiés : colonne nullable users.adminProfile et contrainte CHECK, sans backfill ni nouveau rôle JWT ; GET /api/v1/admin/capabilities ; StaffDto/StaffUpdateDto acceptent adminProfile sur routes existantes. Profil exposé dans me et staff, entrée audit staff.updated corrélée à un événement outbox enrichi ; aucun état de commande/paiement/production/livraison nouveau. Schémas Swagger des projections consommées documentés, enums provenant de Prisma et montants entiers. Routes BFF de session/login/logout et proxy de lectures/IAM, aucun second backend métier.
- Migration locale : sauvegarde préalable pg_dump personnalisée backend/.local-backups/pre-l07-admin-permissions.dump, 150267 octets, exclue de Git. prisma:deploy a appliqué 202610160002_admin_permissions ; neuf migrations à jour. Aucune affectation réelle de profil effectuée automatiquement. API et worker Docker reconstruits/recréés sans réinitialiser les volumes.
- Tests effectués et résultats : backend npm test final 213 tests, 211 réussis, zéro échec, 2 intégrations optionnelles préexistantes ignorées ; lint et build TypeScript réussis. Matrice des 11 profils sur 24 permissions, couverture de toutes les routes adoptées, plafonds STAFF, reprises/alias/refus, retrait de privilèges, support/broadcast/documents et variations de casse. verify-admin-iam.cjs sur une base PostgreSQL créée isolément et supprimée ensuite : deux rétrogradations concurrentes donnent un gestionnaire restant, une modification auditée et une session révoquée. Vérification L05 rejouée : index unique partiel, effet unique et ancien jeton rejeté, transaction synthétique annulée. Prototype Flutter : 77/77 tests réussis, aucun fichier fonctionnel Flutter modifié. Next : npm ci --offline réussi avec lockfile complet ; 8 tests BFF réussis, dont coordination Redis réelle entre deux clients, chiffrement/intégrité, CSRF/Origin, cookie production et réponses tardives ; 12 parcours Playwright réussis sur Edge installé (ordinateur 1440x1000 et tablette 768x1024), vrai Next/BFF et Core HTTP explicitement simulé, clés/namespace Redis de test distincts. Parcours de recherche/pages, limites UI/serveur, logout/CSRF, perte de droits, ancien logout face à nouvelle connexion, mutation IAM et relecture après reload. Audit npm des dépendances de production : zéro vulnérabilité connue signalée. Génération OpenAPI/types reproduite à hash identique. Typecheck avec next typegen puis tsc, lint ESLint 10 sans avertissement et build de production Next réussis ; compilation 15,3 s, génération des six routes/pages réussie. Les tests navigateur ont révélé un blocage de restauration dû à un compteur partagé avec l'actualisation : compteurs séparés, scénario de rechargement validé après correction. La première série comportait aussi des attentes de tests inadaptées à la compilation à froid/lecture en cours, corrigées sans contourner les assertions métier.
- Tests non effectués : exécution distante GitHub Actions, recette navigateur avec vrais comptes/MFA et un paiement/livraison prestataire, charge/sécurité exhaustive, déploiement TLS/staging/production, restauration effective du dump ou rollback DDL ; suites Express/Dely non relancées (aucun fichier mobile modifié). Les tests navigateur utilisent un Core HTTP simulé, pas le backend réel avec de vraies identités ; la concurrence IAM PostgreSQL est testée séparément.
- Décisions prises : admin-web/ complète admin/ sans remplacer le prototype ni créer un moteur métier concurrent ; parité complète L15. Null conserve les droits historiques, profils explicitement affectés par un gestionnaire ; STAFF ne dépasse pas le périmètre/les restrictions du rôle existant. PostgreSQL source de vérité métier, Redis stockage éphémère de session seulement. Aucun secret commité ; clé locale générée dans .env.local ignoré, clé de production à provisionner. Next.js 16.4.2/React 19.3.1, Node 22.13+ en CI, ESLint 10 avec plugins compatibles ; versions/licences directes vérifiées et avis de sécurité Next du 14 octobre pris en compte. Déclarations de routes générées avant tsc pour fonctionner sur checkout sans .next. Démonstrations exclusivement dans le serveur de test, sans route fixture dans l'application.
- Incohérences / risques connus : aucune préparation production affirmée. Affecter les profils voulus aux comptes historiques avant pilote ; un retour à une ancienne API ignorerait les restrictions de profil et exige donc blocage des connexions/révocation, pas suppression de la colonne. La révocation Core distante peut échouer après sortie locale, sans réactiver le BFF. Les portages KDS/catalogue/stocks/finance/dispatch et autres modules Next restent planifiés, pas déclarés terminés. La CI est définie et ses commandes sont vérifiées localement, aucun résultat GitHub distant annoncé. Les transferts npm ont subi resets/timeouts ; les archives officielles Next/SWC ont été téléchargées par plages puis leurs SHA-512 comparés aux distributions officielles, et les entrées manquantes du lockfile complétées exclusivement depuis registry.npmjs.org avant installation reproductible hors réseau. Aucun miroir ou déclaration TypeScript factice utilisé. Les 21 fichiers temporaires de téléchargement ont été nettoyés après installation ; les deux sauvegardes SQL et les diagnostics sont conservés hors Git.
- Prochaine tâche recommandée : L08, dispatch/livreurs et suivi réels dans Next.js sur les capacités existantes, puis recette complète de vrais comptes en environnement de staging. Configurer le fuseau métier et la sécurité de déploiement avant pilote ; conserver la parité et les machines à états centrales.

- Contrôle final L07 (17 octobre 2026) : reconstruction Docker API/worker réussie, deux conteneurs healthy ; contrat OpenAPI publié contrôlé après redémarrage. Build Next final réussi après génération des types renforcés.

## 17 octobre 2026 — L08 : dispatch, livreurs et suivi autorisé

- Date : 17 octobre 2026.
- Périmètre : ADMIN Next.js / BACKEND Core ; confirmations terrain conservées dans Dely.
- Objectif du lot : raccorder le dispatch et les dossiers livreurs, compléter les lectures manquantes sans dupliquer les règles métier.
- Fonctionnalités réellement terminées : missions, offres et historique paginés ; distinction OFFERED/ASSIGNED ; préparation immuable, exécution, reprise et classement des intentions L05 côté Next ; attribution et transfert motivé avant retrait ; vérification des offres expirées ; consultation des incidents et des confirmations réelles ; génération du code retrait existant sans forcer une transition ; dossiers livreurs, disponibilité, historique par cuisine et décision motivée sur candidatures soumises ; documents privés signés 120 secondes pour réviseurs ADMIN/permission drivers.write ; lecture GPS limitée au livreur courant actif/approuvé/consentant pendant une mission active, point de moins de 90 secondes, aucune coordonnée ancienne ou future retournée ; carte Mapbox ponctuelle rendue côté serveur, jeton privé, quota/délai/taille bornés et recontrôle après prestataire ; effacement côté UI à expiration, perte de visibilité, erreur et changement de sélection. Mutations bloquées dans la vue globale ; protections contre réponses tardives et double soumission.
- Fichiers modifiés : backend/src/modules/drivers/{drivers.service.ts,drivers.controller.ts,drivers.contracts.ts} ; modules/maps/{maps.service.ts,maps.controller.ts,maps.module.ts} ; modules/storage/storage.module.ts ; modules/identity/admin-permissions.ts ; modules/admin/{mutation-intents.controller.ts,mutation-intents.dto.ts,mutation-intents.service.ts,test/mutation-intents.test.cjs} ; backend/test/{drivers.test.cjs,admin-dispatch.test.cjs} ; backend/scripts/verify-driver-dispatch.cjs ; .github/workflows/backend.yml ; admin-web/lib/{bff.ts,use-admin.ts,use-dispatch.ts} ; app/api/core/[...path]/route.ts ; components/{admin-app.tsx,dispatch.tsx} ; app/globals.css ; scripts/{e2e-server.mjs,dispatch-fixture.mjs} ; test/session.test.ts ; e2e/{admin.spec.ts,dispatch.spec.ts,warm.ts} ; packages/api-contracts/core.{openapi.json,d.ts} ; admin-web/README.md ; docs/api/ADMIN_DISPATCH.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; docs/PROJECT_STATE.md.
- API / tables / événements modifiés : nouvelles lectures /admin/dispatch/jobs/:id, /tracking, /map ; /admin/drivers/:id et /:driverId/documents/:fileId/download-url. Réponses OpenAPI ajoutées aux listes, détails et intentions existants ; SDK régénéré depuis Nest. Permissions drivers.read/write appliquées aux dossiers et documents. Aucune table, migration, machine à états, écriture financière ou route mobile modifiée ; audit/outbox et coordination transactionnelle existants réutilisés. Filtre optionnel operationGroup=dispatch ajouté à GET /admin/mutation-intents, sans changement du comportement sans filtre.
- Tests effectués et résultats : suite backend finale : 220 tests, 218 réussis, 0 échec, 2 intégrations optionnelles ignorées. Nouveau cas de changement de profil : registre dispatch filtré avant pagination, opérations financières devenues interdites non exposées. Contrôles GPS/périmètre/incidents/secrets, Mapbox avec prestataire simulé, révocation après image et documents signés réussis. PostgreSQL séparé sur base isolée migrée puis supprimée : 1 test réussi, attributions/acceptations concurrentes, transfert audité, ancien coursier refusé, retrait/remise avec mauvaise puis bonne preuve, gains non doublés. BFF 9/9 réussis dont Redis réel isolé et conservation clé/contenu après renouvellement. Playwright final : 18/18 réussis en 5,1 min sur Edge, ordinateur 1440x1000 et tablette 768x1024, vrai Next/BFF/Redis et Core HTTP explicitement synthétique. Offre distincte de l’attribution, lecture globale sans mutation, GPS refusé sans image, perte de réponse après exécution puis rechargement avec effet unique, décision documentaire pendant une actualisation et relecture de son résultat. TypeScript, lint sans avertissement, build backend et build de production Next réussis. OpenAPI/SDK générés ; nouvelles routes et filtre operationGroup vérifiés. Essais navigateur initiaux non concluants : compilation lente, attente de session et ciblage de libellé ; précompilation BFF, attente explicite des réponses cuisines et rôle accessible utilisés. Exécution finale locale avec limite de 300 s par test, assertions métier conservées ; CI distante non exécutée.
- Tests non effectués : recette terrain Dely sur appareils, vrais comptes/MFA en staging, prestataire Mapbox réel, téléchargement réel depuis le stockage privé, CI GitHub distante, charge et déploiement production. Suites Flutter Express/Dely/Admin non relancées pendant L08 ; parcours navigateur basés sur un Core HTTP explicitement synthétique. Aucune restauration SQL nécessaire ni exécutée : pas de migration L08.
- Décisions prises : conserver limit/offset et la compatibilité mobile ; pages Next de 25 avec une ligne supplémentaire. Intentions serveur L05 comme référence des reprises, aucun token ni intention financière dans localStorage. Filtre operationGroup=dispatch côté serveur avant pagination, avec permission dispatch.write ; contrat de liste antérieur inchangé sans filtre. Contexte de sélection séparé des générations de lecture : une actualisation ne perd pas le résultat d’une mutation et la relecture cible la vue courante. STAFF conserve ses restrictions de rôle/cuisine ; pas de répertoire global de dossiers ajouté pour STAFF. Carte Mapbox ponctuelle demandée explicitement, logo/attribution conservés, aucune collecte GPS Admin ou mouvement simulé. Aucune dépendance ajoutée.
- Incohérences / risques connus : Mapbox/S3 réels et recette terrain Dely restent à valider en staging. Un instantané est daté et ne garantit pas une disponibilité permanente. Code retrait existant sans nouveau TTL inventé : usage unique jusqu’au retrait, transfert ou régénération. Déploiement production, CI distante, charge et parité complète Next/Flutter ne sont pas déclarés validés.
- Prochaine tâche recommandée : L09, support et demandes du compte ; conserver les contrats centraux et prévoir séparément la recette staging avec vrais comptes, appareils Dely, Mapbox et stockage privé.

- Contrôle final local L08 : images API/worker reconstruites, services healthy ; OpenAPI publié avec operationGroup=dispatch et route carte ; accès anonyme aux routes GPS et documents refusé avec HTTP 401. Aucun déploiement staging/production effectué.

## 17 octobre 2026 — L09 : support et demandes du compte

- Date : 17 octobre 2026 (Africa/Lagos).
- Périmètre : ADMIN Next.js et BACKEND Core mutualisé ; contrats support Express préservés, aucun fichier fonctionnel Flutter Express/Dely/Admin modifié.
- Objectif du lot : traiter les conversations réelles et suivre les demandes du compte sans assimiler résolution d’un ticket et effacement des données.
- Fonctionnalités réellement terminées : module Support et comptes dans Next ; files paginées/recherchables, filtres de statut, conversations et messages plus anciens, réponse avec notification client/outbox existantes, changements de statut et relecture. Commande liée ouverte dans la liste avec son UUID et sa cuisine ; projection client minimale uniquement avec customers.read. File globale ADMIN pour l’assistance générale sans commande et les demandes de suppression ; tickets de commandes limités à la cuisine pour STAFF, vue toutes cuisines des commandes en lecture seule côté Next. Une réponse générale reste possible sans inventer une commande. Identification des demandes officielles par reçu d’audit, jamais par titre. Revue motivée RECEIVED → VERIFIED → PROCESSING, sous verrou transactionnel, audit et idempotence ; confirmation de suppression explicitement indisponible. Résoudre la conversation ne finalise pas la revue et ne permet pas de recréer une demande officielle déjà reçue. Reprise réseau avec clé et contenu identiques pour réponses, statuts et revue ; formulaires figés pendant résultat incertain, double soumission bloquée, réponses de lecture obsolètes ignorées. Aucun contenu de support enregistré dans localStorage.
- Fichiers modifiés : backend/src/modules/customers/{admin-support.ts,customers.module.ts,customers.controller.ts,customers.dto.ts,customers.service.ts,privacy.ts} ; backend/prisma/schema.prisma et migrations/20261017120000_support_receipt_lookup/migration.sql ; backend/test/{admin-support.test.cjs,customers.test.cjs} ; backend/scripts/verify-admin-support.cjs ; .github/workflows/backend.yml ; admin-web/components/{support.tsx,admin-app.tsx} ; lib/{admin-contracts.ts,use-admin.ts} ; app/api/core/[...path]/route.ts ; app/globals.css ; scripts/{support-fixture.mjs,e2e-server.mjs} ; e2e/support.spec.ts ; packages/api-contracts/core.{openapi.json,d.ts} ; admin-web/README.md ; docs/api/{ADMIN_SUPPORT.md,PRIVACY.md}, docs/ADMIN_IMPLEMENTATION_PLAN.md et ce journal.
- API / tables / événements modifiés : GET /api/v1/admin/support/tickets et /:id, POST /:id/account-review ; DTO/projections OpenAPI et SDK générés. Messages et statuts réutilisent /support/tickets existant ; PATCH status accepte une clé facultative, sans casser les anciens clients. Dédoublonnage /me/deletion-requests fondé sur le reçu officiel, y compris si la conversation est résolue. Nouveaux audits privacy.review_verified et privacy.review_processing ; pas de nouvel événement prétendant supprimer un compte, pas de nouvel état commande/paiement/production/livraison. Aucune table ajoutée ; index AuditLog(resourceId, action, createdAt).
- Migration locale : 20261017120000_support_receipt_lookup appliquée par prisma:deploy ; dix migrations à jour. Index seul, aucune réécriture de données. Retour arrière documenté dans ADMIN_SUPPORT.md ; aucun retour arrière DDL exécuté. Volumes et sauvegardes SQL préexistantes conservés.
- Tests effectués et résultats : suite backend complète 223 tests, 220 réussis, zéro échec, 3 intégrations optionnelles ignorées. Après complément de la file d’assistance sans commande : compilation et tests L09 ciblés 2/2 réussis, intégration PostgreSQL séparée 1/1 réussie sur base locale isolée migrée puis supprimée. Parcours services réels client → Admin → client ; refus inter-client/inter-cuisine/STAFF global, plafonds CRM, réponse et notification uniques en concurrence, pagination des messages, rejeu de statut n’écrasant pas une réouverture client, titre trompeur non officiel, étapes de revue ordonnées même avec horodatages égaux, ticket résolu sans suppression et sans second dossier. BFF 9/9 réussis avec Redis réel isolé ; tests lancés hors sandbox après échec Windows uv_os_get_passwd avant leur démarrage. OpenAPI/SDK régénérés ; typecheck, lint sans avertissement et build de production Next réussis sur les derniers fichiers. Parcours navigateur finaux et contrôle des services Docker encore en cours au moment de cette entrée.
- Tests non effectués : suppression/anonymisation effective, puisque procédure et politique absentes ; recette mobile Express réelle avec vrais comptes/MFA/FCM, prestataires externes, tests Flutter, CI GitHub distante, charge, staging/production, restauration de sauvegardes et rollback DDL. Les tests PostgreSQL utilisent des comptes synthétiques dans une base jetable ; les tests navigateur utilisent un Core HTTP explicitement synthétique avec Next/BFF/Redis réels.
- Décisions prises : le propriétaire confirme le 17 octobre ne pas avoir encore prévu la politique de conservation. Livrer le support et la revue ; différer l’effacement, la révocation liée à celui-ci et sa confirmation jusqu’à définition de la matrice de conservation et des cas d’opérations/contentieux ouverts. Inventaire technique documenté : identité/sessions, appareils/notifications, adresses/panier/fidélité, commandes/snapshots/exécution, paiements/remboursements/registre financier, assistance/fichiers, audit/outbox/reprises, copies et prestataires. Aucune durée légale ni preuve de purge inventée. Affectation/priorité internes hors tranche, champs/permissions non adoptés. Pas de nouveau moteur métier ni de dépendance.
- Incohérences / risques connus : L09 n’est pas clos pour la suppression effective et son critère de recette. Le suivi d’une requête de message incertaine reste local au composant : après fermeture/rechargement, relire la conversation avant un nouvel envoi ; aucune reprise persistante inter-session annoncée. La vérification d’identité est une attestation motivée d’un agent, pas un contrôle automatique. Un ancien ticket de même titre sans reçu reste une conversation ordinaire ; aucun reçu historique n’est fabriqué. Aucune préparation production ou recette avec prestataires réels affirmée.
- Prochaine tâche recommandée : L10, catalogue avancé, Food Builder et recettes de production ; traiter séparément la politique et la procédure de suppression effective, puis leurs tests sur comptes fictifs avant activation.

## 17 octobre 2026 — L10 première tranche : consultation du catalogue Next

- Date : 17 octobre 2026 (Africa/Lagos).
- Périmètre : ADMIN Next.js / contrats BACKEND Core mutualisé.
- Objectif du lot : reprendre le plan après L09, raccorder la consultation catalogue avant l'éditeur Food Builder.
- Fonctionnalités réellement terminées : catalogue central paginé par 25, recherche serveur par nom, détail produit avec version/cuisine, description, prix XOF, délai, stocks physique/réservé/disponible, variantes, allergènes et lecture des groupes Food Builder (min/max, choix, suppléments, disponibilité, incompatibilités). Champs JSON historiques non lisibles signalés ; aucune reconstruction du prix côté Admin. Données retirées sur erreur/refus, session terminée sur 401, réponses tardives ignorées après changement de cuisine/page/recherche ou démontage ; actualisation du shell réutilisée. Recette navigateur L09 rejouée avec succès pour support/revue seulement, suppression effective toujours différée.
- Fichiers modifiés : backend/src/modules/admin/{catalog.contracts.ts,admin.controller.ts} ; admin-web/components/{catalog.tsx,admin-app.tsx} ; admin-web/app/api/core/[...path]/route.ts ; admin-web/scripts/{catalog-fixture.mjs,e2e-server.mjs} ; admin-web/e2e/catalog.spec.ts ; packages/api-contracts/core.{openapi.json,d.ts} ; admin-web/README.md ; docs/api/ADMIN_CATALOG.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; ce journal.
- API / tables / événements modifiés : annotations OpenAPI des réponses GET catalogue produits/liste et détail existants, contrats générés depuis Nest. Deux lectures autorisées dans le BFF ; aucun nouvel endpoint métier, migration, table, événement ni changement de permission. Aucun fichier fonctionnel Express/Dely/prototype Flutter modifié, ni snapshot historique ou règle de stock/prix.
- Tests effectués et résultats : npm run contracts:export et contracts:generate réussis ; backend npm test : 223 tests, 220 réussis, 0 échec, 3 intégrations optionnelles ignorées. Next typecheck, lint sans avertissement et build de production réussis. Tests BFF : 9/9 réussis avec Redis local réel et namespace isolé. Playwright final Edge : 12/12 réussis en 1,1 min, ordinateur et tablette ; 4 catalogue (pagination/recherche/détail, refus 403 et réponse tardive après changement de cuisine), 8 support L09. Next/BFF/Redis réels et Core HTTP explicitement synthétique. Premier typecheck bloqué par caractères invalides dans les types générés .next/dev/types ; cache généré supprimé puis régénéré, typecheck final réussi. Première série navigateur : assertions réussies mais fermeture bloquée sous sandbox, interrompue puis série complète relancée hors sandbox avec sortie 0. Tests BFF initialement bloqués avant lancement par uv_os_get_passwd ENOMEM Windows ; relancés hors sandbox, puis avec Redis explicite pour inclure la neuvième vérification. Aucun contournement de validation métier.
- Tests non effectués : recette catalogue avec vrais comptes/backend en staging, nouveaux tests PostgreSQL (aucune règle métier ni migration changée), suites Flutter, CI distante, prestataires externes, charge, déploiement Docker/staging/production et restauration. Aucun résultat de déploiement de ces changements annoncé.
- Décisions prises : L10 livré par tranches ; consultation seule avant mutations, conflits de version et prévisualisation centrale. Réutiliser les endpoints, permissions et abstractions existants ; JSON de lecture garde les formes historiques plutôt que prétendre qu'elles respectent toutes les DTO actuels. Aucune dépendance ajoutée. Le support L09 est qualifié par navigateur local pour son périmètre livré ; la politique et l'effacement restent ouverts.
- Incohérences / risques connus : L10 complet non terminé ; création/édition, catégories, gestion de conflits de version, images, devis de composition et recettes restent à raccorder. Le stock affiché est un instantané serveur, pas une garantie de disponibilité future. La vue globale dépend toujours des droits Core. La recette navigateur n'est pas une recette transverse avec Express et Dely réels.
- Prochaine tâche recommandée : L10 tranche suivante, éditeur Food Builder avec contrôle de version serveur et audit, puis prévisualisation via validation centrale et recettes ; conserver séparément le suivi de la politique de conservation L09.

## 17 octobre 2026 — L10 deuxième tranche : édition ciblée Food Builder

- Date : 17 octobre 2026 (Africa/Lagos).
- Périmètre : ADMIN Next.js / BACKEND Core mutualisé.
- Objectif du lot : poursuivre L10 avec édition ciblée et protection contre les modifications concurrentes.
- Fonctionnalités réellement terminées : édition nom, prix de base XOF entier, disponibilité, délai, allergènes et activation de personnalisation ; groupes/options Food Builder avec ajout/retrait, libellés, choix unique/multiple, min/max, suppléments, disponibilité, allergènes et incompatibilités. Validation des groupes existante réutilisée côté serveur. Comparaison atomique de la version consultée en transaction sérialisable ; conflit 409 sans écriture. Motif d'audit obligatoire, audit/outbox corrélés et prix/versions avant-après dans l'événement. Rejeu avec même clé/contenu sans effet doublé ; formulaire figé en cas de résultat incertain, reprise explicite. Brouillon conservé sur conflit, fermeture/relecture nécessaire. Éditeur séparé de la liste, maintenu pendant les actualisations ; aucune édition en vue globale ou pour profil lecteur. Configurations historiques avec champs inconnus bloquées pour ne pas supprimer silencieusement leurs règles.
- Fichiers modifiés : backend/src/modules/admin/{catalog.dto.ts,admin.dto.ts,admin.controller.ts,admin.service.ts} ; backend/test/admin-catalog.test.cjs ; backend/scripts/verify-admin-catalog.cjs ; .github/workflows/backend.yml ; admin-web/components/{catalog-editor.tsx,catalog.tsx,admin-app.tsx} ; admin-web/lib/catalog-editor.ts ; admin-web/app/api/core/[...path]/route.ts ; admin-web/app/globals.css ; admin-web/scripts/{catalog-fixture.mjs,e2e-server.mjs} ; admin-web/e2e/catalog-edit.spec.ts ; admin-web/test/catalog-editor.test.ts ; packages/api-contracts/core.{openapi.json,d.ts} ; admin-web/README.md ; docs/api/ADMIN_CATALOG.md ; docs/ADMIN_IMPLEMENTATION_PLAN.md ; ce journal.
- API / tables / événements modifiés : nouvelle route PATCH /api/v1/admin/catalog/products/:id/configuration avec CatalogEditDto, expectedVersion et reason obligatoires, en-tête Idempotency-Key UUID requis ; permission catalog.write dans guard et service, cuisine active et périmètre vérifiés. Réponse catalogue existante et types OpenAPI générés depuis Nest. Événement/audit catalog.updated existants réutilisés ; aucune table, migration ni machine à états ajoutée. Stock, variantes, catégorie, marque, image, métadonnées et snapshots de commande/devis ne sont pas modifiés par cette écriture. Aucune dépendance ajoutée, aucun fichier mobile modifié.
- Tests effectués et résultats : contracts:export et contracts:generate réussis. Suite backend complète : 226 tests, 222 réussis, zéro échec, 4 intégrations optionnelles ignorées. Nouveau script PostgreSQL local : base isolée créée, migrations appliquées, test concurrence/rejeux/permissions/audit/outbox/stock/variantes/snapshots et moteur de prix réussi, puis base jetable supprimée. Deux éditions même version : une réussite, un 409 ; deux appels simultanés même clé : version augmentée une fois, audit unique. Snapshot commande/devis conservé après modification ; nouveaux calculs priceLine utilisent les choix modifiés, minimum obligatoire refusé si absent. Lint backend réussi. Tests Next/BFF : 10/10 avec Redis réel et namespace isolé, incluant garde des champs historiques inconnus. Playwright final Edge : 10/10 en 2 min, ordinateur et tablette ; six nouveaux parcours édition/reprise après réponse perdue, conflit et lecture seule, quatre parcours consultation/recherche/pagination/refus/réponse tardive rejoués. Next/BFF/Redis réels, Core HTTP explicitement synthétique ; clé/contenu identiques vérifiés à la reprise, relecture après reload conservant la version unique. Capture tablette inspectée visuellement. Typecheck et lint Next sans avertissement réussis ; build de production Next entièrement réussi (six routes/pages générées). Première recette sous sandbox : assertions passées mais fermeture bloquée, interrompue puis série complète relancée hors sandbox avec sortie 0. Premier typecheck a révélé un rétrécissement de type insuffisant sur le JSON historique, corrigé sans cast factice ; première passe lint a détecté un champ inutilisé dans la fixture, corrigé.
- Tests non effectués : CI GitHub distante (script PostgreSQL ajouté au workflow seulement), recette avec vrais comptes et parcours Express/Dely sur appareils, prestataires externes, charge, déploiement Docker/staging/production, restauration et rollback. Tests Flutter non relancés, aucun fichier fonctionnel Flutter modifié. Aucun déploiement du Core local en cours d'exécution annoncé.
- Décisions prises : route ciblée plutôt que remplacement du PUT historique et réécriture de variantes ; contrats existants de groupes/options et moteur commerce conservés. Le PUT historique reste compatible sans obligation nouvelle de version : seuls les éditeurs utilisant la nouvelle route bénéficient de la protection du brouillon consulté. Les dépendances conditionnelles ne sont pas inventées, elles n'existent pas dans le contrat actuel. Les modifications financières ne transitent pas par ce formulaire. Retour arrière documenté sans suppression d'audits ni remise automatique des prix.
- Incohérences / risques connus : L10 non clos. Création, variantes/catégories/images, publication/archivage Next, prévisualisation par endpoint central et recettes restent à livrer. Suivi navigateur d'une reprise local au composant, aucune reprise persistante dans le registre L05 annoncée ; après fermeture/rechargement, relire avant nouvelle édition. Une suppression laissant une incompatibilité inconnue est rejetée au serveur : retirer explicitement sa référence avant suppression. L'ancien prototype n'acquiert pas la protection de version implicitement. Aucun état prêt pour production affirmé.
- Prochaine tâche recommandée : L10, prévisualisation de composition via la validation centrale et recettes de production ; compléter ensuite création et administration des variantes/catégories/images, en conservant la séparation des snapshots et règles de stock. Politique de conservation L09 toujours suivie séparément.

## 17 octobre 2026 — L10 suite en cours : prévisualisation, recettes et fiches catalogue

- Date : 17 octobre 2026 (Africa/Lagos).
- Périmètre : ADMIN Next.js / Core API.
- Objectif du lot : poursuivre L10 puis enchaîner automatiquement les lots suivants selon la demande explicite du propriétaire, sans nouvelle relance entre lots ; conserver tests, contrats et journal à chaque tranche. Les décisions externes réellement manquantes restent à traiter lorsqu'elles deviennent nécessaires.
- Fonctionnalités réellement implémentées à ce stade : prévisualisation Admin avec permission catalog.read, version consultée et cuisine active, utilisant CommerceService.price/parseLines sans écrire panier, devis ou réservation ; UI choix/variantes/quantité, prix serveur et allergènes, résultats obsolètes effacés. Liste/lecture et formulaire de recettes Next, unités d'ingrédients, recherche paginée des produits et ingrédients ; saveRecipe accepte version/motif/clé de reprise facultatifs pour compatibilité et les exige dans le BFF Next. Création concurrente et modification de recette contrôlées dans les transactions existantes. Travaux supplémentaires fiches produits/variantes/catégories et archivage en cours, non qualifiés à cette entrée.
- Fichiers modifiés : backend/src/modules/admin/{admin.controller.ts,admin.service.ts,admin.dto.ts,catalog.dto.ts,catalog.contracts.ts,recipe.contracts.ts}, backend/src/modules/identity/admin-permissions.ts, backend/test/admin-catalog.test.cjs ; admin-web/components/{catalog.tsx,catalog-preview.tsx,recipes.tsx,resource-picker.tsx,product-sheet.tsx,catalog-categories.tsx,catalog-archive.tsx,admin-app.tsx}, app/api/core/[...path]/route.ts, scripts/{catalog-fixture.mjs,recipe-fixture.mjs,e2e-server.mjs}, e2e/recipes-preview.spec.ts ; contrats générés core.openapi.json/core.d.ts à régénérer après les extensions restantes.
- API / tables / événements modifiés : POST /admin/catalog/products/:id/preview et GET /admin/recipes/:id ; réponses typées des ingrédients et recettes, métadonnées de version/reprise sur les écritures existantes ; aucune migration. Réutilisation catalog.updated, recipe.saved et des mécanismes d'audit/outbox/idempotence existants. Les modifications de fiches produits/catégories/archivage sont encore en cours de qualification.
- Tests effectués et résultats : première version prévisualisation/recettes : script PostgreSQL catalogue isolé enrichi réussi, base migrée puis supprimée ; prix central, ruptures, minimum de choix, ancienne version et autre cuisine refusés, aucune réservation/idempotency créée par lecture ; deux créations même clé donnent une recette, deux éditions même version donnent une réussite et un 409 ; audit/outbox et snapshots conservés. Suite backend de cette première version : 226 tests, 222 réussis, 0 échec, 4 intégrations optionnelles ignorées, durée 358 s pendant ralentissement système. Typecheck et lint de la première version réussis après correction du rétrécissement JSON et nettoyage d'une référence de cleanup. Première série Edge : 12/14 réussis, deux échecs tablette (conflit catalogue et attente de réponse cuisines à la connexion, limite explicite 60 s) ; ne pas déclarer recette complète réussie. Rejeu tablette séparé en cours, sans suite backend parallèle. Exécution locale et lectures de fichiers devenues très lentes par intermittence ; une opération d'édition interrompue a nécessité contrôle des fichiers, annotations de réponse catalogue complétées ensuite.
- Tests non effectués : qualification finale de tous les derniers fichiers, build final Next, suite backend après extensions fiches/catégories, prestataires, mobile, staging, CI distante. Aucun déploiement annoncé.
- Décisions prises : continuité automatique demandée explicitement par le propriétaire. Pas de faux compte client pour la prévisualisation ; pas de second moteur de prix. Compatibilité des anciens endpoints préservée. Ne pas réutiliser tacitement les justificatifs privés de livreurs comme images publiques catalogue ; stockage catalogue à traiter avec droits et publication appropriés.
- Incohérences / risques connus : L10 non clos ; nouvelles fiches/catégories/archivage et images à finir/vérifier. La prévisualisation n'est ni un checkout ni une garantie de stock futur, de zone ou d'horaire. Le PUT ancien n'exige pas rétroactivement une version des anciens clients. Deux parcours tablette doivent être expliqués/rejoués ; ne pas masquer les délais dépassés.
- Prochaine tâche : finir L10 (fiches, variantes, catégories, archivage et images), tests séquentiels puis build/journal final ; poursuivre L11 automatiquement une fois ses dépendances effectivement closes. Les lots avec décisions/prestataires manquants ne doivent pas être déclarés terminés artificiellement.


# Publication GitHub — 2026-10-17

Date : 2026-10-17 (Africa/Lagos).
Périmètre : TRANSVERSE, organisation des dépôts.
Objectif du lot : créer express, dely, admin et backend sur Hugobossdev et envoyer chaque projet correspondant.
Fonctionnalités réellement terminées : exports isolés préparés dans .repo-publish ; chaque dépôt conserve les sous-dossiers d'origine et docs/ ; admin inclut admin/ Flutter et admin-web/ Next.js ; admin et backend incluent les mêmes packages contractuels. Les sources originales restent à leur emplacement initial.
Fichiers modifiés : publish-repositories.ps1, .gitignore, docs/PROJECT_STATE.md et exports .repo-publish/.
API / tables / événements modifiés : aucun.
Tests effectués et résultats : compte Hugobossdev authentifié ; index Git des quatre exports vérifiés ; limite de 95 Mo par fichier vérifiée ; recherche ciblée de jetons GitHub, clés privées et clés Brevo sans résultat ; exclusions des environnements locaux, caches, builds et sauvegardes. Publication et vérification distante consignées après résultat effectif.
Tests non effectués : compilation, lint, typecheck, tests applicatifs et E2E non relancés (aucun code applicatif modifié).
Décisions prises : dépôts privés, branche main ; sous-dossiers conservés pour maintenir les imports relatifs ; backend central unique conservé ; packages/api-contracts exportés depuis la même source, à synchroniser lors des changements.
Incohérences / risques connus : README racine historique inchangé ; les quatre clones .repo-publish sont des instantanés, les éditions ultérieures des sources originales ne s'y répercutent pas automatiquement ; anciens dépôts GitHub historiques laissés intacts. Les workflows monorepo ne sont pas copiés automatiquement dans les dépôts séparés.
Prochaine tâche recommandée : travailler directement dans les clones publiés ou actualiser explicitement les exports avant les prochains commits ; adapter la CI aux quatre dépôts et maintenir les contrats communs.

Résultat effectif : quatre dépôts privés créés sur Hugobossdev ; branches main poussées ; égalité des SHA locaux/distants vérifiée pour chaque import, visibilité privée et branche par défaut confirmées via GitHub CLI.


# Audit backend Admin — 2026-10-17

Date : 2026-10-17 (Africa/Lagos).
Périmètre : BACKEND NestJS / fonctionnalités Admin et services communs Express-Dely.
Objectif du lot : vérifier si toutes les fonctionnalités backend Admin sont prêtes.
Fonctionnalités réellement terminées : audit documenté ; socle présent mais couverture complète non acquise. Voir docs/testing/ADMIN_BACKEND_AUDIT_2026-10-17.md pour la matrice et ses preuves.
Fichiers modifiés : docs/testing/ADMIN_BACKEND_AUDIT_2026-10-17.md et docs/PROJECT_STATE.md. Logs locaux .tmp-admin-audit-*.log exclus par *.log dans backend/.gitignore.
API / tables / événements modifiés : aucun changement de source ; migrations existantes appliquées par le lanceur à la base de test isolée miadounou_platform_test, sans reset développement.
Tests effectués et résultats : npm test : build réussi, 226 tests, 222 réussis, 4 ignorés, 0 échec ; npm run lint : TypeScript sans émission réussi ; npm run test:integration : build/migrations réussis et 14 tests HTTP/PostgreSQL/Redis réussis, 0 échec/ignoré. Paiement mock signé, approbation livreur préparée dans les fixtures.
Tests non effectués : quatre suites PostgreSQL spécialisées ignorées (catalogue, support, drivers, OTP email), interfaces Flutter/Next, prestataires réels et validation production/charge/sauvegardes.
Décisions prises : distinguer code présent, tests réalisés et aptitude production ; aucune migration de stack ni modification fonctionnelle pendant l'audit.
Incohérences / risques connus : KDS sans suivi détaillé par poste/article, règlement effectif livreurs non implémenté dans les traitements inspectés, campagnes limitées aux brouillons, suppression effective des comptes hors tranche, gestion Admin cuisines/fidélité/CRM/reporting partielle. Règles actuelles Next.js encore non actualisées après le choix Flutter Web du propriétaire ; ce choix reste à consigner dans les règles et ADR, sans confondre Next.js et Core API NestJS.
Prochaine tâche recommandée : actualiser les règles de cible Admin Flutter Web, puis prioriser les écarts KDS/règlements et valider les parcours Admin avec l'API et les prestataires en staging.
# Admin Flutter officiel, raccordement Core API et retrait Next.js — 2026-10-17

Date : 2026-10-17 (Africa/Lagos).
Périmètre : ADMIN / BACKEND (vérifications et alignement d'export) / INFRA CI / documentation transverse.
Objectif du lot : raccorder Flutter Web au Core API NestJS, supprimer admin-web et officialiser cette architecture dans les règles.
Fonctionnalités réellement terminées : Flutter Web officiel dans admin/, connexion MFA et capacités serveur (y compris profils sans dashboard), connexions préexistantes conservées ; modules cuisines/fournisseurs/achats, dispatch, livreurs, CRM, coupons/brouillons, personnel, rapports/audit et assistance raccordés selon les endpoints disponibles ; Food Builder avec édition versionnée et prévisualisation serveur. Reprise de dispatch/réception via le registre partagé ; correction des formulaires/détails pour accepter un renouvellement normal de jeton sans rester sur un résultat périmé. admin-web supprimé après archive locale privée de 65 fichiers source ; CI Admin Flutter, règles et ADR 0002 actualisés. Alignement de l'export backend sur le code catalogue/stockage/intercepteur existant et ses tests ; dix migrations SQL existantes rétablies dans l'export (l'exclusion initiale des dumps les avait écartées).
Fichiers modifiés : AGENTS.md, PROMPT_DE_DEMARRAGE.md, README.md, .gitignore, publish-repositories.ps1, .github/workflows/admin.yml ; admin/README.md, pubspec.yaml, web/index.html, lib/core/{admin_api,live_sync,operations_api}.dart, lib/main.dart, lib/features/orders/catalog_configuration.dart, lib/features/shell/operations_page.dart et composants actions/formulaires/détails/assistance ; scripts/start-admin.ps1, tests et test_live/core_api_test.dart ; backend/scripts/verify-flutter-admin.cjs ; packages/api-contracts/core.openapi.json et core.d.ts ; docs/decisions, docs/api, plan, toolchain et rapport de raccordement ; exports .repo-publish. Dossier admin-web retiré, archive exclue de Git dans .local-backups.
API / tables / événements modifiés : aucun endpoint, schéma, enum métier ou événement nouveau créé par ce lot ; contrats générés depuis le Core API existant, copies Admin/backend identiques. Les modifications serveur déjà présentes localement sont alignées dans l'export GitHub. Aucune migration appliquée à la base de développement par ce lot ; la vérification directe utilise une base temporaire dédiée migrée puis supprimée.
Tests effectués et résultats : Flutter analyze final réussi (0 erreur/avertissement, 1 info de style dans un test), suite complète 83/83 ; six tests ciblés après correction de session, tous réussis, dont un nouveau (84 distincts). Vérification directe client Dart/NestJS/HTTP/PostgreSQL/Redis/MFA/CORS réussie, 1 test, lecture des modules et création/lecture fournisseur sur fixtures isolées. Backend npm test : 230 tests, 225 réussis, 5 ignorés, 0 échec ; npm run lint réussi. Build Web final réussi avec API locale configurable ; avertissement Cupertino préexistant non bloquant. OpenAPI exporté et types régénérés hors ligne avec la version 7.13.0 déjà retenue ; présence du contrat actuel vérifiée. Index des exports : diff --check réussi, dix migrations suivies, tous les fichiers Dart exportés identiques aux sources vérifiées ; syntaxe PowerShell du script de lancement vérifiée. Les diagnostics intermédiaires (ancien test exigeant Dispatch bloqué, fixture MFA trop courte et collision d'une correction automatique de style) ont été corrigés avant les validations finales.
Tests non effectués : cinq suites PostgreSQL spécialisées optionnelles (catalogue, support, drivers, OTP email, stockage catalogue), navigateur avec le compte réel du propriétaire, prestataires paiement/remboursement/FCM/Mapbox, staging/production, charge, CI distante et restauration de l'archive. Applications mobiles non modifiées et non recompilées dans ce lot.
Décisions prises : une interface officielle Admin Flutter Web/Dart (APP_SCOPE=ADMIN pour Dreamflow), un backend NestJS commun aux trois apps ; retrait du BFF Next.js ; sessions en mémoire, rechargement exigeant une nouvelle connexion ; API_BASE_URL configurable, HTTPS et origine CORS explicite pour le déploiement ; pas de données démo en session réelle.
Incohérences / risques connus : pas de parité exhaustive revendiquée avec tous les écrans Next historiques. Création d'achat/cuisine, visualisation des justificatifs privés, carte et autres fonctions non portées restent identifiées dans admin/README.md. Fonctions sans API indisponibles ; KDS détaillé par poste, versements effectifs livreurs, campagnes réelles et suppression effective de compte restent des limites backend connues. La compilation locale ne constitue pas une validation de production.
Prochaine tâche recommandée : recette navigateur sur vrais comptes et rôles, configuration HTTPS/CORS de staging et validation des prestataires ; poursuivre les modules restants selon les priorités du propriétaire.

## Lancement local navigateur — 2026-10-28

Périmètre : CLIENT Express.
Objectif : démarrer le projet existant dans le navigateur.
Résultat : flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8080 ; compilation terminée en 466,3 secondes ; serveur HTTP 200 ; page ouverte dans le navigateur intégré.
Fichiers applicatifs / API / tables / événements modifiés : aucun.
Tests effectués : compilation Web debug et réponse HTTP locale.
Tests non effectués : tests automatisés, connexion backend et parcours métier.
Limite : démarrage lent sur une machine à mémoire très sollicitée ; disponibilité métier backend non vérifiée.
Prochaine étape : recette utilisateur dans le navigateur.


## Diagnostic serveurs locaux — 2026-10-28
Périmètre : CLIENT / BACKEND / INFRA locale.
Constats : aucun processus Flutter/API ni écoute sur 8080/3000 au début ; cause exacte de l’arrêt précédent non établie. PostgreSQL et Redis Docker sains ; MinIO et worker absents.
Actions : lancement de deux services utilisateur transitoires miadounou-api et miadounou-express-web, indépendants du chat. Aucun code applicatif ni schéma modifié.
Vérifications : API health/ready confirme postgres up et redis up ; catalogue HTTP 200 ; CORS autorise effectivement http://127.0.0.1:8080 en mode development. Aucun événement OOM trouvé dans les journaux noyau consultés.
Limites : Flutter encore en compilation lors du diagnostic ; rendu navigateur non validé ; MinIO et worker non démarrés ; tests automatisés et parcours métier non exécutés. Services non configurés pour démarrer après redémarrage de la machine.
Prochaine étape : vérifier la fin de compilation Web et prévoir le lancement du stockage/worker pour les fonctions qui en dépendent.


## Corrections navigation et clics Express — 2026-10-28
Périmètre : CLIENT Flutter/Web.
Objectif : corriger les boutons de retour, les liens et les actions panier.
Corrections : les push/pop du routeur se reflètent dans l’URL ; fabrique de routeur isolable en tests ; page introuvable avec retour à l’accueil ; AppBackButton partagé avec destination de secours pour catalogue, recherche, favoris, paramètres, profil, notifications, adresses et écrans avancés. Les icônes décoratives des écrans avancés ne remplacent plus le bouton Retour. Le choix de langue depuis Compte revient à Compte, tandis que le démarrage continue vers la zone. Les actions Snackbar panier capturent le routeur avant la disparition de leur contexte (ajout rapide, fiche produit, configurateur). Les sauvegardes profil/adresse gèrent une ouverture sans historique. Le bouton Appliquer du panier utilise une largeur finie : le test a reproduit un échec de mise en page avant correction.
Fichiers : lib/nav.dart ; nouveau lib/shared/widgets/app_back_button.dart ; features/catalog/{catalog_page,search_page,product_detail_page}.dart ; features/account/{account_page,favorites_page,settings_pages}.dart ; features/address/addresses_page.dart ; features/upcoming/feature_pages.dart ; features/startup/language_page.dart ; features/cart/{cart_page,quick_add_sheet}.dart ; features/builder/food_builder_page.dart ; nouveau test/navigation_test.dart.
API / tables / événements modifiés : aucun.
Vérifications : 7/7 tests de navigation réussis (catégorie/recherche/retours, deux liens directs, écran avancé, langue compte, langue démarrage, ajout rapide puis Voir). Après ces tests, la même capture du routeur a été appliquée à la fiche produit et au configurateur ; compilation Web puis hot restart final réussis. HTTP local 200 ; health/ready backend confirme PostgreSQL et Redis disponibles.
Analyse globale : 16 erreurs préexistantes dans docs/testing/admin_audit_probes_test.dart (imports et types Admin absents du projet Express), et 34 informations de lint ; aucune erreur/avertissement dans lib/ ou test/. Ces fichiers d’audit n’ont pas été modifiés.
Limites : vérification navigateur initiale a reproduit l’URL bloquée sur Explorer après clic catégorie. La vérification visuelle finale n’a pas pu être achevée : délais dépassés puis connexion fermée de l’outil navigateur. Aucun succès visuel final revendiqué. Suite complète de tests, paiements et parcours authentifiés non exécutés.
État : serveur utilisateur miadounou-express-web relancé et dernière recompilation terminée ; backend actif. Sauvegardes des sources avant modification conservées dans le dossier de travail du chat.
Prochaine étape : recharger le navigateur pour utiliser la version corrigée et effectuer la recette manuelle complète ; traiter séparément les fichiers d’audit Admin historiques.

## Validation finale navigation Express — 2026-10-28
Reprise après redémarrage : Docker Desktop et services utilisateur miadounou-api / miadounou-express-web relancés ; compilation Web terminée. API health/ready confirme PostgreSQL et Redis disponibles.
Tests : les 7 tests de test/navigation_test.dart ont été réexécutés sur toutes les modifications finales, avec succès. L’analyse globale conserve les limites documentées ci-dessus.
Recette navigateur réalisée : Explorer → clic Bols signature → catalogue avec URL /catalogue et paramètres de catégorie/titre corrects ; actualisation conserve la catégorie ; bouton Retour après actualisation ramène à /explorer. Catalogue connecté au backend visible. Capture finale conservée dans le dossier outputs du chat.
Limites : chargement Web debug lent après actualisation ; suite complète, paiements et parcours authentifiés non exécutés. Les services transitoires ne démarrent pas automatiquement après un redémarrage de la machine.

## Configuration explicite Express / API — 28 octobre 2026

- Périmètre : CLIENT, lanceur local.
- Objectif : lever l’ambiguïté du .env vide et connecter explicitement sa configuration au frontend.
- Réalisé : API_BASE_URL renseignée dans express/.env avec http://localhost:3000/api/v1 ; scripts/project.sh express charge désormais ce fichier via --dart-define-from-file. La variable API_BASE_URL du terminal conserve la priorité ; une valeur absente ou vide revient à l’URL locale dans AppEnvironment. Les clés prestataires restent à configurer séparément.
- Correctif : Category conserve le slug du backend et les sections de l’accueil résolvent les UUID à partir de ce slug ; les anciens identifiants de démonstration ne filtrent plus les produits API à tort.
- Fichiers modifiés : scripts/project.sh, express/.env, express/.env.maps.example, express/README.md, express/lib/core/config/app_environment.dart, express/lib/core/models/catalog_models.dart, express/lib/core/repositories/http_repositories.dart, express/lib/core/state/catalog_controller.dart, express/test/catalog_api_sections_test.dart, express/test/core_api_live_test.dart, journaux racine et Express.
- API / tables / événements modifiés : aucun.
- Tests : 20 tests ciblés réussis avec le .env, dont un test HTTP réel en lecture seule du catalogue et des fiches produits via les repositories Express. Test de régression des sections UUID réussi. Syntaxe Bash et transmission des arguments du lanceur vérifiées (fichier, priorité terminal, Admin inchangé).
- Analyse ciblée : aucune erreur ni avertissement ; neuf informations préexistantes curly_braces_in_flow_control_structures dans http_repositories.dart, commande sortie 1 à cause de ces informations.
- Limites : le test HTTP réel ne vérifie pas le réseau du navigateur ; parcours authentifié, paiement/SMS réels, appareils mobiles et suite complète non vérifiés. Les affirmations de connexion antérieures ne constituent pas une validation de tous les parcours.
- Prochaine étape : valider le parcours client authentifié ; configurer les prestataires requis avant leur recette réelle.

- Validation finale du lot : aperçu Express recompilé et relancé via le lanceur qui charge .env ; accueil rechargé dans le navigateur, catégories et sections Plats traditionnels/Fast-food visibles avec leurs produits. Aucune erreur console relevée lors du contrôle. Capture conservée dans /home/hugo/.codex/visualizations/2026/10/28/01a183b8-d2b8-7081-ac40-3a3117df26c8/express-api.png.

## Configuration Express exclusivement par environnement — 28 octobre 2026

- Périmètre : CLIENT Express et lanceurs associés. Demande explicite : retirer les URL et tokens de configuration des sources et utiliser .env.
- Réalisé : suppression du fallback API local et de la clé VAPID dans AppEnvironment ; Firebase Web utilise String.fromEnvironment ; URL Mapbox/tuiles/attributions/Maps et style lus depuis .env. Les valeurs existantes ont été transférées dans le .env local sans être reproduites dans le journal. Les tokens de session restent reçus du backend à l’exécution.
- Configuration absente : le lanceur exige .env et une API valide ; un lancement Flutter direct sans API affiche une erreur avant les appels réseau. Firebase Web est optionnel et désactivé si ses identifiants sont absents. Les tokens Mapbox privés sont refusés par le préparateur.
- Plateformes : nouveau scripts/prepare-environment.py, sans dépendance externe ni exécution shell du .env, générant web/firebase-config.js et android/app/google-services.json à partir d’une liste explicite de champs publics. Service worker alimenté par le fichier généré ; lanceurs Bash et PowerShell unifiés sur .env. Configuration iOS native locale conservée.
- Fichiers : express/.env, .env.example, .env.maps.example, .gitignore ; express/lib/core/config/app_environment.dart, lib/firebase_options.dart, lib/main.dart, lib/core/notifications/notification_service.dart, lib/core/maps/maps_config.dart, mapbox_map_view.dart, lib/features/orders/order_tracking_page.dart ; express/web/firebase-messaging-sw.js et fichier généré ; google-services.json généré ; express/scripts/prepare-environment.py, run-express.ps1, test_prepare_environment.py, firebase-worker.test.cjs ; express/test/environment_test.dart ; scripts/project.sh ; README racine/Express, guides FCM/Mapbox et journaux.
- API / tables / événements modifiés : aucun.
- Vérifications : 39 tests Flutter ciblés réussis (configuration absente, cartes, adresses, navigation, authentification et clients HTTP). Avec .env : 3 tests réussis dont le catalogue/fiches sur l’API réelle, et 1 test d’absence de configuration ignoré comme prévu. Six tests Python du générateur réussis ; tests Node du service worker réussis ; génération Web/Android et syntaxe Bash/JS validées ; transmission .env et override API du lanceur vérifiés.
- Analyse ciblée : aucune erreur ni avertissement ; deux informations de style préexistantes dans notification_service.dart et order_tracking_page.dart, sortie 0 avec --no-fatal-infos. Scan des sources Dart/Web non générées : anciennes valeurs Firebase/VAPID/staging absentes ; seules une URL de documentation HTML et une indication de saisie https restent parmi les chaînes HTTP.
- Limites : aucun build Android/iOS ni exécution PowerShell (pwsh absent) ; pas de test d’envoi push, de paiement ou de cartes avec jeton réel ; suite globale non exécutée. Les paramètres publics sont nécessairement présents dans le client compilé ; les secrets serveur doivent rester dans backend/.env.
- Décision : les fichiers .env et générés sont exclus par express/.gitignore ; .env.example sans identifiants Firebase ni tokens réels sert de modèle. La demande remplace la décision antérieure d’une URL locale de secours dans le code.
- Prochaine étape : renseigner les prestataires manquants puis valider les parcours correspondants sur les plateformes cibles.

- Validation de compilation : aperçu Web Express recompilé avec succès et servi sur le port 8080 par le lanceur chargeant .env ; la compilation a pris environ 196 secondes sur cette machine.

- Recette navigateur finale : accueil Express rechargé après compilation, catégories et produits affichés ; aucune erreur console observée. Cela ne valide pas l’envoi push ni les builds mobiles.


## Notifications push Express — 28 octobre 2026

Date : 2026-10-28.
Périmètre : CLIENT Express / BACKEND commun. Priorité Express confirmée explicitement ; aucune intégration Firebase ajoutée à Dely/Admin.
Objectif du lot : compléter le cycle des notifications push existant et préparer sa recette réelle.
Fonctionnalités réellement terminées : inscription conditionnée à la permission et au succès API, retour d’erreur visible, renouvellement par PUT, désactivation persistée par installation, révocation FCM à la déconnexion même en cas d’échec API, attente des inscriptions en cours et protection contre leur reprise après logout. Bannière au premier plan avec action Voir, rafraîchissement in-app et déduplication ; clic mobile/Web avec destinations connues et intention conservée pendant la connexion. Adaptateur Web explicite pour les onglets ouverts, payload filtré pour les nouveaux onglets. Service worker sans double affichage des messages notification. Demande implicite de permission iOS supprimée lors de l’initialisation du plugin local ; entitlements APNs et mode remote-notification déclarés.
Backend : reconnaissance des codes réels Firebase Admin, distinction jeton invalide/payload invalide, désactivation conditionnée au jeton envoyé, contrôle du propriétaire actuel de l’installation et de l’expiration, traitement des autres appareils malgré un échec temporaire, champs réservés du payload protégés. Reprise périodique des PENDING bloquées depuis cinq minutes et exclusion des signaux GPS des notifications. Alias FCM pris en compte même si les variables FIREBASE sont vides. Diagnostic npm run push:check sans envoi ni affichage de secrets.
Fichiers modifiés : express/lib/core/notifications/* (nouveaux listener et adaptateurs Web), lib/core/state/{session_controller,engagement_controller}.dart, lib/main.dart, lib/features/account/settings_pages.dart, web/firebase-messaging-sw.js, scripts/firebase-worker.test.cjs, test/push_notifications_test.dart, test/push_foreground_test.dart, ios/Runner/{Info.plist,Runner.entitlements}, ios/Runner.xcodeproj/project.pbxproj ; backend/src/modules/notifications/notification.processor.ts, src/infrastructure/notifications/firebase/firebase-push.provider.ts, worker/main.ts, test/notifications.test.cjs, scripts/check-push.cjs, package.json ; README et guides FCM/notifications, journaux.
API / tables / événements modifiés : aucun nouveau endpoint, aucune migration ; contrats existants conservés. Aucun message réel envoyé.
Tests effectués et résultats : 20 tests Flutter distincts réussis (19 notifications/auth/navigation/confidentialité puis 7 foreground/lifecycle dont 6 déjà couverts). 12 tests backend notifications/providers réussis ; 5 tests Node du service worker réussis. Analyse ciblée Flutter sans erreur ni avertissement, 14 informations de style. Build TypeScript backend réussi. Build Web Express réussi dans express/build/web-push (212 secondes) ; le dry-run WebAssembly facultatif a été interrompu pour libérer la mémoire, la compilation JavaScript a terminé avec succès. Plists iOS parsés avec succès.
Tests non effectués : envoi Firebase réel, réception sur appareil physique, compilation/signature Android/iOS, parcours de clic complet sur navigateur avec un compte réel, suite globale backend/Express et production.
Décisions prises : conserver les paramètres et secrets dans les .env ; ne pas simuler un envoi réel ni annoncer une activation si seule la permission est accordée. Aucun worker démarré ni message diffusé avec des credentials absents. FCM accepté ne signifie pas notification affichée.
Incohérences / risques connus : diagnostic push:check retourne non configuré : les identifiants privés FIREBASE_*/FCM_* du backend sont vides, aucun compte ADC configuré vérifié. L’envoi réel reste bloqué. Fournir le compte de service localement, jamais dans le chat ou le frontend, puis redémarrer API/worker. iOS requiert aussi signature, bundle ID correspondant et clé APNs configurée dans Firebase. L’aperçu Web déjà ouvert n’a pas été redémarré par ce lot ; le build validé est disponible séparément.
Prochaine tâche recommandée : après renseignement des identifiants, effectuer la recette décrite dans express/docs/FCM_SETUP.md avec un compte/appareil de test, au premier plan, arrière-plan, fermeture, logout et changement de compte.


## Authentification et création de compte Express — 28 octobre 2026

Date : 2026-10-28.
Périmètre : CLIENT Express ; vérification du module identity backend existant.
Objectif du lot : fiabiliser les parcours OTP de création de compte, connexion, profil et déconnexion.
Fonctionnalités réellement terminées : création/reconnexion via OTP et identité serveur réutilisées ; validation du profil retourné par PATCH /me et limite du nom alignée à 100 caractères. Annulation d’une connexion partielle si GET /me échoue après validation OTP, révocation et nettoyage des credentials. Déconnexion invalidant aussi les demandes/vérifications OTP en vol. Renouvellement unique partagé entre requêtes concurrentes, récupération d’un 401 tardif avec le jeton déjà renouvelé, protection contre réinstallation de jetons après déconnexion/changement de session. Une panne temporaire de refresh conserve les credentials ; un rejet 401 confirmé efface l’état de session et retourne à la connexion. Délai de lecture du corps HTTP borné. Le profil ne peut plus être faussement enregistré sans session.
Fichiers modifiés : express/lib/core/repositories/{http_api_client,http_repositories}.dart, express/lib/core/state/session_controller.dart, express/lib/main.dart, express/lib/features/auth/profile_setup_page.dart, express/test/auth_lifecycle_test.dart, express/README.md et journaux.
API / tables / événements modifiés : aucun ; backend identity existant conservé. Aucun compte réel créé ni OTP envoyé.
Tests effectués et résultats : 33 tests Flutter distincts réussis (32 au premier passage puis 26 sur les fichiers concernés après ajout d’un test de réponse OTP tardive, dont 25 déjà couverts). Tests backend identity : 26 réussis, incluant création/réutilisation de compte, OTP unique/expiré, rôles, comptes désactivés, rotation/rejeu et routes Nest réelles avec doubles isolés. Analyse ciblée sans erreur ni avertissement, 17 informations de style au passage précédant la dernière protection OTP ; cette dernière est compilée et couverte par la relance des tests.
Tests non effectués : réception réelle email/SMS, navigateur sur compte réel, builds Web/mobile dans ce lot, intégration PostgreSQL dédiée et suite globale.
Décisions prises : conserver le parcours OTP sans inventer de mot de passe client ; secrets uniquement backend/.env ; ne jamais présenter devOtp comme un code réellement envoyé. Les jetons restent en mémoire, sans ajout de stockage persistant non sécurisé.
Incohérences / risques connus : AUTH_DEV_OTP=true et BREVO_API_KEY vide dans le backend local. L’inscription/connexion avec réception de code réelle requiert de configurer le fournisseur, désactiver ce mode développement puis redémarrer l’API. Le rechargement de l’app nécessite une reconnexion ; persistance sécurisée non ajoutée par ce lot. L’aperçu en cours n’a pas été recompilé par ce lot.
Prochaine tâche recommandée : configurer l’envoi réel puis effectuer une recette compte neuf/compte existant, erreur OTP, profil, expiration et déconnexion.


## Validations de formulaires et durcissement serveur — 28 octobre 2026

Date : 2026-10-28.
Périmètre : CLIENT Express / BACKEND mutualisé / dépendances HTTP.
Objectif du lot : aligner les validations de formulaires sur le serveur et corriger les défauts confirmés.
Fonctionnalités réellement terminées : validateurs Express partagés pour noms, email, téléphone, adresses et réclamations ; longueurs bornées, caractères de contrôle refusés, texte international et retours à la ligne de support préservés. Nom 2–100, email 254 avec partie locale bornée, adresse 250, libellé 80, quartier 120, instructions 1000, support 4000. Backend : normalisation du nom avant validation, contrôles de longueur/caractères/types, normalisation email de login sans modifier le mot de passe, validation globale des valeurs inconnues explicite sans renvoyer la cible/valeur. Limite explicite 100 Kio pour corps JSON/formulaires et réponses sûres 400/413. Réinscription d’appareil sans jeton : suppression du précédent jeton et désactivation push, refus de app/appType contradictoires.
Dépendances : audit initial de production 4 signalements (3 élevés, 1 modéré, dont chaîne NestJS). Correction body-parser 2.3.0 → 2.4.0, qs 6.16.0 → 6.17.0, multer 2.4.0 → 2.5.0 ; override exact Multer car NestJS 11.2.7 imposait la version vulnérable. Aucun changement majeur de NestJS. Audit final npm --omit=dev : 0 vulnérabilité connue.
Fichiers modifiés : express/lib/core/validation/form_validators.dart, lib/features/auth/{phone_login_page,profile_setup_page}.dart, lib/features/address/addresses_page.dart, lib/features/support/support_pages.dart, test/form_validation_test.dart ; backend/src/main.ts, src/common/http/api-exception.filter.ts, src/modules/identity/identity.dto.ts, src/modules/customers/customers.dto.ts, src/modules/notifications/notifications.service.ts, test/validation-security.test.cjs, test/bootstrap.test.cjs, package.json, package-lock.json, README et journaux.
API / tables / événements modifiés : aucun nouveau endpoint ou schéma ; validations plus strictes décrites ci-dessus, aucune migration. Aucune donnée réelle créée/supprimée par les tests.
Tests effectués et résultats : 15 tests Flutter ciblés réussis ; analyse ciblée finale sans diagnostic. 42 tests backend ciblés réussis avant mise à jour des dépendances. Suite backend complète après mise à jour : 245 tests, 240 réussis, 5 ignorés, 0 échec ; compilation TypeScript réussie. Tests HTTP réels sur API isolée : corps malformé 400 et corps >100 Kio 413 ; droits, sessions et autres régressions couverts par les suites existantes. API locale redémarrée après succès des tests.
Tests non effectués : 5 intégrations optionnelles PostgreSQL/stockage (catalogue, support, catalogue S3, livreurs, OTP email), builds et recette navigateur/mobile, scan d’infrastructure distant, test d’intrusion exhaustif et prestataires réels.
Décisions prises : conserver les contrôles serveur comme autorité ; ne pas considérer les limites Flutter comme une barrière de sécurité. L’audit npm ne prouve pas l’absence de toute faille applicative. Préserver les réglages métier, .env et données existants.
Incohérences / risques connus : règles plus strictes sur les nouveaux noms (minimum 2) et caractères de contrôle ; sessions/OTP réels restent soumis aux limites de configuration déjà documentées. L’aperçu Flutter existant nécessite un redémarrage/rebuild pour charger les changements de formulaire.
Prochaine tâche recommandée : recette des formulaires sur les plateformes cibles et exécution des intégrations optionnelles dans leur environnement isolé ; réévaluer l’override Multer lors de la mise à jour NestJS.


## Suivi Express en temps réel — 28 octobre 2026
Périmètre : Express / backend commun ; GPS Dely existant conservé.
Réalisé : connexion Socket.IO authentifiée depuis l’URL API configurée dans .env, abonnement à la commande, relecture REST des statuts/GPS à chaque événement et reconnexion. Rotation du token, filtrage des événements par commande, pause en arrière-plan, fermeture à la sortie et arrêt sur commande terminée. Rafraîchissement de secours toutes les 10 secondes, reprise après échec initial et changement de commande. Le backend diffuse une invalidation après stockage GPS et recontrôle de l’affectation/consentement ; aucune coordonnée dans l’événement. Un échec de publication conserve le point accessible en REST.
Fichiers : express/lib/core/realtime/order_realtime.dart, repositories/http_api_client.dart, state/order_controller.dart, features/orders/order_tracking_page.dart, main.dart, pubspec.yaml/lock, test/order_realtime_test.dart ; backend/src/modules/drivers/drivers.service.ts et test/drivers.test.cjs.
Validation : build TypeScript réussi ; tests backend drivers/maps : 48 réussis, 1 intégration PostgreSQL ignorée. 16 tests Flutter réussis (temps réel, cartes, détail commande, navigation). Analyse ciblée : aucune erreur ni avertissement, 2 informations de style. Analyse globale : 58 diagnostics, notamment anciens probes Admin copiés sous express/docs/testing avec imports introuvables ; pas déclarée verte. API redémarrée, health/ready confirme PostgreSQL et Redis disponibles.
Limites : aucun trajet GPS physique ni échange Mapbox réel testé ; MAPBOX_PUBLIC_TOKEN et MAPBOX_SERVER_TOKEN restent vides. Les tests cartes utilisent des fournisseurs simulés. Le worker d’événements n’a pas été démarré : diffusion instantanée des changements de statut dépend de ce worker ; interrogation REST de secours active sans lui. La diffusion GPS directe ne dépend pas du worker. Aucun changement de schéma, aucune donnée métier créée.
Prochaine étape : renseigner localement les clés Mapbox, activer le worker avec sa configuration complète et valider une livraison autorisée Dely → Express sur appareils réels.
Validation complémentaire : compilation Web réussie dans express/build/web-tracking (45,4 secondes). Aperçu Flutter sur 8080 recompilé par hot restart ; aucun navigateur client connecté au moment du redémarrage, donc rendu visuel non vérifié. La revue automatique avait initialement refusé l’entrée terminal faute d’identification ; nouvelle tentative acceptée après vérification en lecture seule du processus Flutter sur 8080.

## 29 octobre 2026 — lancement Express et message de configuration

- Périmètre : CLIENT Express et outillage VS Code racine.
- Objectif : corriger le lancement sans injection de `.env` signalé par capture.
- Réalisé : profils VS Code Web avec préparation Firebase et injection explicite du `.env` existant ; écran de blocage sans détails techniques. Validation URL, HTTPS release et absence de secours inchangées.
- Fichiers : `.vscode/{launch,tasks}.json`, `express/.vscode/{launch,tasks}.json`, `express/lib/main.dart`, `express/test/environment_test.dart`, `README.md`, journaux projet.
- API / tables / événements : aucun changement.
- Vérifications : 4 tests Flutter environnement réussis ; 6 tests Python de préparation réussis ; analyse Dart des deux fichiers sans problème ; JSON des 4 configurations valide ; syntaxe Bash valide.
- Exécution : lanceur Express lancé avec `.env`, configuration publique Firebase régénérée ; compilation Web en cours au moment du contrôle. API locale non joignable sur le port 3000.
- Non vérifié : parcours navigateur et E2E backend ; suites complètes des applications.
- Décision : conserver le blocage de sécurité ; aucune URL de secours, aucun secret ajouté.
- Prochaine étape : vérifier Express sur le port 8080 après compilation et démarrer le backend pour les parcours réels.

## 29 octobre 2026 — carte Express de 40 plats persistants
- Périmètre : BACKEND catalogue et CLIENT Express.
- Demande : créer au moins 35 plats après vidage de la base ; propriétaire a choisi « Composer 40 plats avec des prix proposés ».
- Réalisé : 40 produits ACTIVE, 5 catégories (16 plats et bols, 8 grillades, 6 burgers, 6 pizzas, 4 menus), marque Miadounou Express et cuisine inactive. Prix proposés 2 500–9 500 FCFA, descriptions, options et propositions d’ingrédients enregistrés en PostgreSQL.
- Données non fournies : stocks à zéro, available=false, recettes/allergènes/prix à valider, images nulles. Cuisine inactive, capacité technique provisoire 1 (contrainte SQL positive), adresse/horaires/zones à renseigner. Aucun compte, commande, stock d’ingrédients, recette de production ou zone inventé.
- Fichiers : backend/data/catalogue-express.v1.json, backend/scripts/import-catalogue-express.cjs, backend/data/README.md ; express/lib/core/repositories/http_repositories.dart et express/test/http_catalog_repository_test.dart ; journaux racine/backend/express.
- Correction d’intégration : Express demande désormais 100 produits au lieu des 20 par défaut pour afficher les 40 fiches. Limite actuelle : pas de pagination au-delà de 100.
- Validation : 40 DTO/règles catalogue et prix de base contrôlés par le moteur serveur ; import transactionnel réussi, deuxième passage crée 0 et préserve 40 ; API réelle retourne 40 identifiants distincts et 5 catégories ; 4 tests Flutter réussis dont régression 40 produits et lecture de toutes les fiches via l’API réelle.
- Lancement : hot restart du serveur Express sur 8080 réussi en 3,5 secondes.
- Incidents résolus : première transaction annulée par kitchen_capacity_positive (capacité zéro), relancée avec capacité provisoire 1 et cuisine inactive. Premier test live lancé avant import terminé a échoué sur catalogue vide ; rejoué après import, réussi.
- Contrats/schéma : aucun changement. Tables alimentées : products, categories, brands, Kitchen. Import local idempotent préservant les modifications administrateur.
- Non vérifié : vente/paiement/livraison, prestataires, recettes réelles, rendu navigateur, suite globale. Aucune disponibilité commerciale réelle prétendue.
- Prochaine étape : valider carte/prix/recettes puis renseigner le stock et la cuisine réelle avant ouverture des commandes.

## 29 octobre 2026 — reconstruction du .env et diagnostic OTP
- Périmètre : BACKEND configuration locale ; finalisation des corrections CLIENT de connexion commencées avant la demande de nettoyage.
- Réalisé : backend/.env réorganisé en sections, 79 variables initiales vers 51 (34 entrées inactives/vide retirées, 6 limites de sécurité explicitées). Paramètres non configurés Twilio/CinetPay/Firebase serveur/Mapbox/antivirus retirés du fichier actif ; modèle .env.example conservé pour activation ultérieure. Secrets, URL de base et identifiants de stockage conservés exactement ; permissions 0600.
- Configuration ajustée : AUTH_DEV_OTP=false, BUSINESS_TIMEZONE=Africa/Abidjan, CATALOG_KITCHEN_ID lié à la cuisine existante de la carte de 40 plats. Paiement mock local conservé. Aucun changement des données métier.
- Sauvegarde protégée : /tmp/miadounou-backend-env-before-cleanup-1793296722373.env (0600).
- Vérifications : round-trip dotenv et égalité des secrets protégés ; validateEnvironment réussi ; IdentityConfig.devOtp=false ; docker compose config --quiet réussi ; configuration publique Express valide sans secret backend. API et worker natifs redémarrés.
- Brevo : réponse 401 explicitement motivée par une IP non reconnue. Le premier diagnostic attribuant ce refus à une clé invalide était trop général. La validité complète du compte/expéditeur et la réception ne sont pas prouvées ; autoriser l’IP dans Brevo avant nouvelle vérification. Aucun email ni SMS envoyé par l’agent, aucune protection Brevo désactivée.
- CLIENT : erreurs OTP affichées sans préfixe ApiException, instruction Brevo ni configuration serveur ; message d’indisponibilité et erreur adaptée aux statuts serveur/limitation ; notice promettant un envoi masquée après échec. Même présentation pour renvoi et vérification.
- Fichiers CLIENT : core/validation/auth_error_message.dart, core/repositories/http_repositories.dart, core/state/session_controller.dart, features/auth/phone_login_page.dart, features/auth/otp_page.dart, test/auth_flow_test.dart.
- Tests CLIENT : 29 réussis (auth_flow, auth_lifecycle, http_api_repositories) ; contrôles 320/360 px et texte 130 %, refus conservé des OTP de développement, aucun débordement reproduit par ces tests. Assertion clavier Firefox et débordement de la capture non reproduits dans le navigateur ; pas déclarés corrigés.
- Aperçu : rechargement à chaud expiré, serveur relancé sur 8080 avec compilation réussie. Modifications de schéma/contrat : aucune. Envoi réel, rendu final mobile et suites globales non vérifiés.
- Suite : autoriser l’IP de sortie du serveur dans Brevo, vérifier compte et expéditeur puis réception d’un code demandé par le propriétaire.


## 29 octobre 2026 — variables Express manquantes
- Demande : compléter express/.env sans modifier les valeurs existantes.
- Ajout : USE_DEMO_DATA, OTP_SMS_ENABLED depuis express/.env.example.
- Vérification : toutes les clés du modèle présentes ; valeurs préexistantes conservées à l’identique. Aucun secret affiché ni ajouté.
- Limites : MAPBOX_PUBLIC_TOKEN reste vide ; activation réelle des services non testée. Relance/recompilation nécessaire pour injecter les options. Aucun code ni contrat modifié.


## 29 octobre 2026 — préparation vérifiable des 40 plats
- Périmètre : CLIENT Express / ADMIN Flutter / Core API. Objectif : auditer les 40 plats et préparer leur ouverture sans inventer le stock ni valider des données commerciales à la place du propriétaire.
- État réel relu en base : 40 ACTIVE, 40 descriptions et 40 compositions minimales valides ; 0 disponible, 0 stock libre positif, 0 recette de production, 0 ingrédient, 0 photo, 0 zone. Cuisine inactive, adresse et horaires vides, capacité technique provisoire 1. Les prix restent proposés.
- Sauvegarde : backend/.tmp/backups/avant-preparation-catalogue-20261029.dump (143343 octets, permissions 0600), pg_dump complet ; catalogue pg_restore lisible. Restauration non exécutée. Aucune donnée métier de la base réelle modifiée dans ce lot.
- Réalisé : GET /admin/catalog/preparation, lecture protégée par catalog.read et périmètre cuisine ; tableau Admin Catalogue → Préparer la mise en vente (tableau grand écran, liste compacte mobile), fiches distinguant état/propositions, quantités indicatives brut/sec/cuit, allergènes non exhaustifs à confirmer, options conservées et brief photo par plat. Formulaire de portions réellement comptées sans valeur par défaut, permission inventory.write, registre existant de mutations, blocage après résultat incertain, suppression de l’affichage après changement de cuisine/session.
- Corrections techniques : préparation du catalogue/ingrédients/recettes autorisée pour une cuisine inactive, sans activer cette cuisine ; prévisualisation administrative priceOnly=true utilisant le même moteur de prix sans exiger un stock déjà ouvert. Les contrôles de commande restent inchangés. Express utilise imageUrl pour les photos ; aucun plat sans photo n’emprunte désormais l’image d’un autre plat. Illustration neutre en absence/erreur. Les options ne sont plus présentées comme une liste vérifiée d’ingrédients ; texte allergènes manquants explicite.
- Livrables : backend/data/catalogue-express-audit.html et .json (40 lignes détaillées) ; scripts/audit-catalogue-express.cjs en lecture seule et répétable ; backend/data/README.md. Aucun prix, identifiant, personnalisation ni disponibilité réelle écrasé.
- API/contrats : nouvel endpoint de lecture, ajout priceOnly au contrat de prévisualisation ; aucun schéma/table/événement modifié. OpenAPI exporté, copies Admin/backend identiques. Générateur de types habituel indisponible (timeout npm sur change-case) : ajout ciblé généré depuis OpenAPI par scripts/sync-preparation-types.cjs ; contrôle TypeScript et répétabilité à l’identique réussis. Aucune dépendance ajoutée au projet.
- Tests backend : build et suite complète 270 tests, 265 réussis, 5 intégrations optionnelles ignorées, 0 échec. Audit réel : 40 projections Admin/Express cohérentes, 270 choix d’options et 40 compositions minimales calculés par le moteur serveur. Vérification PostgreSQL catalogue isolée réussie : concurrence, permissions, versions et préparation sur cuisine inactive.
- Tests HTTP/PostgreSQL/Redis : première suite 16/16 réussie ; après ajout du test du nouvel endpoint, les 16 contrôles plateforme réussissent (dont accès authentifié, refus client/hors cuisine et invariance des stocks). Test migration isolé expiré sous pression mémoire durant compilation Flutter ; relance ciblée réussie sans changement des assertions ni des délais. Dernière unité manquante donc revalidée séparément. Paiements exclusivement simulés, aucune transaction réelle.
- Express : 5 tests ciblés réussis dont lecture réelle des 40 fiches après redémarrage API ; analyse des fichiers modifiés sans erreur ni avertissement, 9 informations de style préexistantes. Premier test live sans API a échoué puis a été rejoué avec succès après démarrage.
- Limites commerciales : aucune validation reçue pour prix/recettes/allergènes/quantités et cuisine ; aucune photo réelle autorisée fournie, aucune photographie générique substituée. Les propositions ne sont pas des recettes de production persistées.
- Limites techniques ouvertes : horaires Kitchen.schedules non appliqués automatiquement par le checkout ; consommation des ingrédients définie par produit, sans ventilation par variante/option. Leur résolution reste requise avant exploitation des compositions variables. Aucune aptitude production ni mise en vente des 40 plats déclarée.
- Prochaine étape : recevoir en une fois les prix définitifs, recettes/grammages et allergènes confirmés, photos autorisées, quantités comptées, adresse/horaires/capacité et zones/frais/délais ; finaliser les contrôles horaires/consommations d’options puis ouvrir quelques plats et faire une recette réelle complète.

### Clôture des contrôles de préparation — 29 octobre 2026
- ADMIN : 4 tests du bilan/formulaire réussis à 360 et 1280 px, plus le test existant de conflit de version catalogue réussi. Captures avec thème réel et navigation retour ; seule la police Arial est substituée par DejaVu Sans dans les captures de test. Espacement des champs corrigé après revue visuelle ; nouvelle revue sans point bloquant. Ce contrôle utilise des données synthétiques, pas une session propriétaire.
- Analyse Dart Admin des 4 fichiers concernés : aucun problème. Express : 15 tests supplémentaires du dépôt HTTP réussis, dont intégration prix/livraison et authentification ; ils complètent les 5 tests catalogue/live déjà documentés.
- Dernière relecture réelle : 40 plats, 270 choix tarifés, 40 projections Admin/Express concordantes, 0 plat activé avec stock positif. Les 40 partagent les 11 blocages détaillés dans le rapport HTML/JSON.
- Procédure répétable : audit en lecture seule ; aucune écriture métier réelle dans ce lot. La sauvegarde préalable reste disponible. Les journaux et rapports ne constituent pas une validation commerciale.
- Restent non réalisés : photos de produits réels, validation propriétaire, contrôle serveur des horaires, consommation différenciée des ingrédients par option, parcours client réel complet avec ces plats et prestataire de paiement réel. Aucun feu vert à l’ouverture commerciale.
- Accès vérifié en base : 0 compte ADMIN. Le tableau est intégré à l’Admin et testé avec des sessions synthétiques ; sa consultation réelle nécessite la création du compte propriétaire. Le rapport HTML local permet déjà de consulter les 40 fiches sans créer de compte ni modifier la base. Aucun compte inventé.
- API locale : health/ready répond ok, PostgreSQL et Redis up après le dernier audit.
- Aperçu Admin final : compilation Web réussie en 183,6 s ; serveur local lancé sur http://127.0.0.1:3001. La connexion réelle au tableau n’a pas été testée, aucun compte ADMIN n’étant présent.

### Préparation publication GitHub — 30 octobre 2026
- Demande utilisateur : publier les changements locaux des quatre composants. Comparaison avec main distant en conservant les fichiers distants absents de l’export local et les exclusions Git existantes.
- Contrôles réussis : compilation TypeScript ; fichiers de tests backend admin-catalog, catalog-preparation, identity/otp-delivery, notifications ; 21 tests Flutter Express ; 6 tests Flutter Admin.
- Suites complètes non confirmées après interruption ; les résultats ci-dessus correspondent aux tests ciblés terminés à la reprise. Dely ne présente aucune différence publiable.
- Secrets .env, compte de service Firebase, configurations Firebase générées, caches et builds exclus. Une clé Brevo trouvée dans backend/.env.example a été retirée avant publication ; le fichier d’exemple correspond à nouveau à la version distante, le .env local reste intact.
- Publication prévue sur les branches main avec vérification du parent attendu, sans réécriture de l’historique. Les identifiants finaux seront consignés après vérification distante.

### Publication GitHub vérifiée — 30 octobre 2026
- Publication sur main avec contrôle du parent attendu et sans force push : Express 9e639e92f495c5a9368355a0642af6907550cf8c (15 fichiers), Admin cda06ccfb7ef65fd6b4de3ff61fd39304387af89 (9 fichiers), Backend 3b45ffd52cfeacfb729bf57c3d7d854aa6d38020 (29 fichiers). Dely déjà à jour : ee52dcb4441b98176fba5bb6bd1d45a3c92c6b3b.
- Empreintes de tous les fichiers publiés et conservation des fichiers distants non modifiés vérifiées dans les nouveaux arbres ; branches main relues après publication.
- Vérifications : 21 tests Express, 6 tests Admin, compilation TypeScript et 4 fichiers de tests backend ciblés réussis. Suites complètes non confirmées après l’interruption ; CI GitHub non vérifiée.
- Secrets locaux, JSON du compte de service Firebase, fichiers Firebase générés, caches et builds exclus. Aucune modification de service externe ou déploiement.
- Ce reçu est local et ajouté après les commits ; les journaux de préparation sont inclus dans les commits publiés.


## Vérification Mapbox — 2026-10-30

- Périmètre : Express et Core API ; endpoints cartographiques utilisés pour Admin.
- Objectif : contrôler l’intégration après saisie des jetons locaux.
- Vérifié : jetons publics au format valide, pays ci, profil driving, style streets-v12, mode démonstration désactivé ; module Maps enregistré et écrans Express raccordés ; permissions GPS Android/iOS présentes.
- Tests : compilation TypeScript réussie ; fichier backend test/maps.test.cjs réussi ; 8 tests Flutter maps_test.dart/address_map_picker_test.dart réussis ; analyse Flutter ciblée cartes, sélection adresse et suivi : aucun problème. Quatre requêtes réelles Mapbox HTTP 200 : tuile Express, géocodage temporaire (1 résultat), Directions (1 itinéraire), image statique Admin. Aucun jeton imprimé.
- Limites : résultat du contrôle permanent et du test temps réel non récupéré (session outil perdue), donc non validés. Pas de parcours authentifié complet, de rendu visuel ni de test sur téléphone. Disponibilité API locale non confirmée hors sandbox.
- Configuration manquante : MAPS_DELIVERY_AREAS contient zéro périmètre ; coverage retourne configured=false, aucune zone géographique servie. API_BASE_URL Express pointe sur localhost, à adapter pour un téléphone physique.
- Fichiers modifiés : journaux PROJECT_STATE.md Express et backend uniquement ; aucun changement de code, contrat, table ou événement.
- Prochaine étape : définir les périmètres réels et valider le parcours adresse/livraison avec API démarrée et application recompilée ; confirmer le géocodage permanent.


## Correction du JDK Flutter Android — 2026-10-30

- Périmètre : outillage Flutter local, compilation Express Android.
- Cause : Java 25.0.3 utilisé avec Gradle 8.14.3 (Unsupported class file major version 69).
- Correction : flutter config --jdk-dir=/usr/lib/jvm/java-17-openjdk-amd64 ; configuration locale commune aux projets Flutter. Gradle/AGP et code applicatif inchangés.
- Vérifié : flutter doctor -v confirme OpenJDK 17.0.20.1, licences Android acceptées et téléphone détecté ; aucun problème signalé.
- Validation : compilation APK debug lancée avec --no-pub --dart-define-from-file=.env ; résultat à consigner.
- Aucun changement API, table ou événement.


## Lancement Android USB avec configuration — 2026-10-30

- Périmètre : Express Android et services locaux Core API.
- Cause de l’écran d’indisponibilité : garde main.dart lorsque API_BASE_URL compilée manque/est invalide ; lancement Android sans profil chargeant .env.
- Correction : profils VS Code racine/Express Android USB avec Dart defines ; script run-android-usb.sh préparant Firebase et adb reverse ; accès HTTP loopback limité au manifeste debug ; procédure README.
- Fichiers : .vscode/{launch,tasks}.json, express/.vscode/{launch,tasks}.json, express/scripts/run-android-usb.sh, express/android/app/src/debug/AndroidManifest.xml et res/xml/debug_network_security_config.xml, express/README.md et journaux.
- Vérifié : JSON/XML valides, bash -n réussi, script prepare-only réussi, APK debug compilé en 106,9 s avec .env, adb install -r réussi, activité lancée. Capture du téléphone : écran Zone de livraison avec zones visibles, message d’indisponibilité absent. Aucun choix de zone effectué par l’agent.
- Services : Docker Desktop redémarré, PostgreSQL/Redis disponibles ; API native démarrée, health/ready OK. USB redirige port 3000.
- Limite : téléchargement image MinIO refusé par le registre ; stockage non rétabli. Aucun test de paiement, de livraison complète ou de carte sur téléphone. Avertissements futurs Gradle/AGP/Kotlin non bloquants.
- API/tables/événements : aucun changement. Prochaine étape : utiliser le profil Android USB, garder API et services locaux actifs ; traiter séparément MinIO.


## Adresse réseau locale Express — 2026-10-30
- Demande : changer l’adresse dans l’environnement. express/.env vérifié : API_BASE_URL=http://192.168.1.166:3000/api/v1 et DEV_API_HOST=192.168.1.166.
- Lot Wi-Fi précédent : API écoute sur 0.0.0.0, origines CORS locales ajoutées, hôte HTTP debug explicitement autorisé côté Dart et manifeste Android ; profils VS Code Wi-Fi et USB adaptés.
- Vérifications précédentes : 4 tests environnement réussis, 1 ignoré ; JSON/XML valides ; API HTTP 200 sur IP LAN et serveur Web HTTP 200 sur port 8080. Chargement Web complet et nouvel APK non confirmés après interruption.
- Relancer/recompiler avec --dart-define-from-file=.env pour appliquer la valeur. Téléphone et PC sur le même réseau.

## Audit opérationnel Express — 31 octobre 2026

- Périmètre : CLIENT et dépendances BACKEND/INFRA ; demande de vérification, sans activation ni modification métier.
- Tests : suite Express complète, 73 réussis et 1 ignoré (core_api_live_test sans LIVE_API_TESTS). Analyse lib/test : aucune erreur ni avertissement, 41 informations ; analyse globale : 16 erreurs et 43 informations, les erreurs provenant du fichier documentaire docs/testing/admin_audit_probes_test.dart et de ses références Admin introuvables. L’analyse globale ne passe donc pas.
- Disponibilité actuelle : connexion refusée sur health/ready à 127.0.0.1:3000 et 192.168.1.166:3000, y compris hors sandbox. PostgreSQL et Redis Docker healthy ; seuls ces deux conteneurs tournent. Heartbeat worker Redis absent. Aucun téléphone détecté par adb. Aucun service redémarré pour cet audit.
- Lecture PostgreSQL dans une transaction READ ONLY : 8 cuisines actives, capacité 40 ; 16 produits actifs avec image, tous à Tiama ; les 7 autres cuisines ont 0 produit actif. 10 produits disponibles avec stock libre, 200 portions au total (stocks de test précédemment autorisés). 4 catégories, 28 zones served=true. Aucun stock ni statut modifié.
- Configuration : Express utilise l’API LAN et USE_DEMO_DATA=false ; jeton public Mapbox présent. Backend PAYMENT_PROVIDER=mock, AUTH_DEV_OTP=false. Le fichier de périmètres couvre 15 zones sur 28 ; 13 limites restent manquantes. Le checkout ne consulte toujours pas Kitchen.schedules.
- Email : GET Brevo /v3/senders HTTP 200 ; l’expéditeur configuré est maintenant enregistré et actif, contrairement au diagnostic historique. Aucun code envoyé ; réception réelle et parcours de connexion non testés. Aucun secret ni destinataire affiché.
- Push : diagnostic local Firebase réussi ; 0 appareil actif avec autorisation et token FCM en base, heartbeat worker absent. Livraison réelle non validée, aucun push envoyé.
- Fonctions avancées explicitement incomplètes dans l’interface : parrainage non exposé par le contrat, paiement groupé, paiement récurrent et transcription audio non activés.
- Non effectué : nouvelle compilation mobile, parcours connecté, appel Mapbox externe, paiement réel, commande complète, préparation/livraison et réception de notifications sur appareil. Aucun déploiement, changement de code, contrat, table ou événement ; seul ce journal est modifié.
- Conclusion : les tests locaux réussissent mais Express n’est pas entièrement opérationnel. Priorité : rétablir API/worker et vérifier le parcours réel ; compléter catalogues/stocks réels par cuisine, paiement fournisseur, horaires et périmètres ; traiter séparément les erreurs d’analyse des documents Admin.

## Corrections après audit — 31 octobre 2026

- API locale et worker rétablis comme services utilisateur systemd : lancement et redémarrage via scripts/project.sh services, API LAN HTTP 200, heartbeat worker récent. Les services restent actifs après fermeture du terminal ; relancer après une nouvelle session système. Procédure dans README racine.
- Analyse Flutter complète : zéro problème. Le document historique docs/testing/admin_audit_probes_test.dart, propre à Admin, est exclu explicitement. Quarante corrections de style/constructeurs appliquées à 18 fichiers ; garde mounted ajoutée dans VoiceOrderPage après interpretOrder avant lecture du contexte. Aucun comportement métier remplacé.
- Suite Express avec .env et LIVE_API_TESTS=true : 73 tests réussis, 1 test de configuration absente ignoré ; le test catalogue réel est activé. Aucun code OTP ni push réel envoyé par l’agent.
- Horaires contrôlés par le Core API au devis et à la commande : 07:00–23:00 pour les huit cuisines ; heure actuelle pour l’immédiat et heure de remise en cuisine pour une livraison programmée. Message français si fermé, aucune réservation de stock en cas de refus. Les jours/fuseaux et créneaux nocturnes sont testés.
- Backend : compilation et suite complète réussies (293 réussis/5 ignorés), 17 tests HTTP/PostgreSQL/Redis réussis en environnement isolé. Les OTP et paiements de cette recette restent simulés.
- Catalogues et stocks conservés : 16 plats actifs à Tiama, sept autres catalogues vides, 200 portions de test, 28 zones dont 13 sans périmètre GPS. Aucun prix/stock/adresse inventé.
- Restent externes/non validés : identifiants marchands CinetPay absents, paiement mock ; MinIO indisponible dans ses registres testés ; téléphone non connecté, réception réelle OTP/push et parcours natif complet non vérifiés. Pas de changement des fonctionnalités avancées encore annoncées comme indisponibles.
- Fichiers modifiés : analysis_options.yaml, 19 fichiers Dart sous lib/test, journaux et corrections backend décrites dans son PROJECT_STATE. Aucun contrat de succès ni schéma modifié, aucune publication GitHub ni déploiement pour ce lot.
- Compilation Android terminée : flutter build apk --debug --no-pub --dart-define-from-file=.env réussi (assembleDebug 186,5 s), build/app/outputs/flutter-apk/app-debug.apk. Avertissements futurs Gradle/AGP/Kotlin et SDK XML non bloquants ; dépendances Android inchangées. Pas d’installation ni de test natif complet faute de téléphone connecté.


## Synchronisation GitHub — 31 octobre 2026

- Demande explicite : envoyer tous les changements locaux ; le propriétaire confirme les quatre dépôts privés existants Hugobossdev/backend, admin, dely et express.
- Préparation : comparaison par empreintes Git avec les derniers arbres main ; arborescences distantes conservées, fichiers distants absents des exports locaux préservés. Rapports, captures et outils communs rangés dans backend/workspace, selon la convention déjà publiée.
- Périmètre : sources et documentation locales, notamment lots Admin L01–L06, corrections communes et évolutions Express antérieures non encore publiées. Aucun changement fonctionnel supplémentaire pour cet envoi.
- Validations déjà acquises : L06 — 346 succès backend, 143 Admin, 18 Dely, 17 plateforme/migrations, deux clients Dart HTTP, build Web JavaScript et 14 captures ; tests conditionnels et limites détaillés dans le rapport L06. GeniusPay Payout reste désactivé et à raccorder après activation.
- Confidentialité : fichiers .env réels, compte de service, configurations Firebase générées, bases de données, caches et builds exclus ; recherche de secrets dans les fichiers à publier sans afficher leurs valeurs.
- Publication : commits descendants des parents distants vérifiés, mise à jour de main avec contrôle du parent attendu, sans force push. Les identifiants et la relecture des arbres seront consignés dans le reçu de publication après l’envoi. Aucun déploiement ni activation de prestataire demandé.


## L09 — campagnes et promotions — 31 octobre 2026

- Périmètre : Core API/worker, Admin Flutter et Express ; vérification Dely sans modification de son code. Demande : « L09 — campagnes et promotions ». Plan préalable docs/plans/ADMIN_L09_IMPLEMENTATION.md à la racine.
- Réalisé : campagnes versionnées, aperçu de clients consentants et d’appareils client, validation explicite immédiate ou planifiée, audience figée, traitement par appareil, résultats partiels/échecs/inconnus, annulation et archivage. Droits marketing globaux vérifiés en transaction ; motifs, idempotence, audit et outbox. Ancien broadcast fermé (410).
- Consentement : Express recueille offers-v1 uniquement sur choix explicite, conserve le dernier état confirmé en erreur et ouvre les coupons depuis l’action canonique de notification. Historique promos:true insuffisant ; retrait/reconsentement invalident les anciennes audiences. Commandes/paiements préservés ; un message déjà pris en charge peut encore arriver. Dely exclu des offres client.
- Coupons : version et protection des récompenses personnelles, périodes/plafonds vérifiés, code utilisé immuable, devis périmé après édition. Coupon associé revérifié jusqu’à l’envoi ; utilisations toutes sources confondues, pas de conversion payée attribuée à la campagne.
- Fichiers : modules notifications/identity/admin/commerce, worker, schéma/migration/scripts/tests, détail marketing et formulaires/API Admin, préférences/repository Express, contrats et cadrage PRODUCT.md. Inventaire exact docs/testing/evidence/l09/changed-files.txt à la racine.
- API / données : 3 chemins ajoutés (preview/approve/cancel), 208 chemins OpenAPI synchronisés backend/Admin. Migration additive 202610310008_marketing_campaigns : MarketingConsent, CampaignRecipient, états UNKNOWN/CANCELED, versions et relations restrictives ; 21 migrations appliquées sur bases jetables. Les événements campagne ne publient pas de destinataires ni d’envois transactionnels génériques.
- Tests : 361 succès backend/5 ignorés conditionnels ; 176 Admin consolidés/2 ignorés, 75 Express consolidés/1 ignoré, 18 Dely, 17 plateforme/migrations. 20 scénarios HTTP/PostgreSQL/Redis et 1 test réel Dart par client Admin/Express, 5 appels au transport synthétique. Migration depuis données L08 prouve la conservation des coupons utilisés et brouillons. Reruns ciblés sans double comptage, détails dans le rapport.
- Qualité : build/typecheck/export backend, analyses Admin/Express et build Web JavaScript réussis. Dely : analyse lib/test code 0 avec une dépréciation antérieure ; analyse globale non verte à cause d’une sonde documentaire Admin hors projet et de cette dépréciation. 44 captures, revue indépendante puis cinq corrections jugées résolues, conformité à l’incumbent documentée. Aucun verdict navigateur/appareil extrapolé.
- Non effectué : publication GitHub L09, déploiement, migration métier, SMS/email marketing, Firebase réel, réception physique, attribution de ventes, navigateur multi-moteurs, émulateur/appareil, lecteur d’écran, grossissement système, charge. Wasm non validé ; avertissement CupertinoIcons antérieur.
- Décisions/limites : résultat inconnu sans relance automatique ; source d’exécution PostgreSQL, reprise de file bornée. Reprise de formulaire en mémoire de session. Thèmes conservés ; corrections locales de libellés/champs/contraste. Politique de conservation/anonymisation à définir, sans suppression automatique des nouvelles preuves. GeniusPay Payout désactivé en attente externe.
- Environnement : bases HTTP aléatoires supprimées, deux conteneurs et volume L09 retirés ; Docker Desktop rétabli arrêté avec l’autorisation antérieure concernant les deux services partagés. Aucune base métier migrée.
- Réversibilité : sauvegarde /tmp/miadounou-l09-20261031/before.tar, patch/empreintes et inverse à blanc dans les preuves. Ne pas remettre un ancien worker sur des campagnes en cours ; conserver consentements/destinataires/résultats et réconcilier les PROCESSING/UNKNOWN. Aucun rollback de base exécuté, verrous inchangés.
- Preuves : docs/testing/ADMIN_L09_VALIDATION.md et evidence/l09 à la racine ; backend/docs/api/ADMIN_MARKETING.md. Prochaine tranche : L10 — reporting, exports et catalogue avancé. La plateforme entière n’est pas déclarée prête pour la production.

## L11 et fonctions complémentaires — 1er novembre 2026

- Périmètre : TRANSVERSE, Core API / Admin / Express et compatibilité Dely.
- Objectif : finaliser L11 et les fonctions métier demandées avec les décisions explicites du propriétaire.
- Réalisé : routes Admin et dossiers, protections de contexte, menu clavier/responsive, Manrope locale ; devis Cake demande/proposition/acceptation avec paiement intégral avant production ; coûts matière historiques figés et couverture des rapports ; inventaire et préparation immuable des demandes de suppression.
- Fichiers : navigation/shell et formulaires Admin, Cake Express, modules commerce/admin/customers, schéma Prisma, trois migrations additives, contrats partagés, tests/sondes et documentation. Inventaire exact dans docs/testing/evidence/l11/changed-files.txt à la racine.
- API / tables : neuf nouveaux chemins Cake/préparation, CakeQuote, PrivacyPreparation, StockMovement.unitCostMinor/orderId ; définition des rapports l11-v2. Prix, permissions, capacité et transitions restent serveur.
- Vérification : 374 tests backend, 196 Admin consolidés, 81 Express, 18 Dely ; 17 plateforme/migration, 8 groupes HTTP L11, 9 groupes de rapports L10, trois clients Dart réels. Analyses et builds Web release réussis, 60 captures. Ignorés et limites détaillés dans le rapport L11.
- Décisions : GeniusPay Payout toujours non activé, versements bloqués ; paiement Cake intégral avant production ; politique de conservation obligatoire, sans durées légales inventées.
- Non fait : aucun effacement effectif (aucun exécuteur/endpoint), aucune recette Payout, appareils réels, matrice complète navigateurs/lecteurs d’écran et charge de production. La configuration de conservation seule n’active rien.
- État : qualification locale, revue indépendante ship limitée aux deux corrections évaluées. Pas de déploiement ni migration partagée. Ressources jetables supprimées, Docker restauré arrêté.
- Prochaine étape : valider le lot sur l’environnement de recette et les appareils cibles ; faire approuver les durées/catégories et le traitement des copies externes avant un lot d’effacement ; activer GeniusPay Payout et obtenir son contrat/sandbox avant raccordement.

## Audit fonctionnel Express — 1er novembre 2026

- Périmètre : CLIENT ; lecture des contrats et services Core API concernés. Demande : « Analyse les fonctionnalités de express ». Analyse de l’implémentation actuelle, distincte d’une recette de production.
- Objectif du lot : inventorier les parcours disponibles, distinguer raccordement HTTP, démonstration et fonctions partielles, vérifier les écarts concrets et la suite locale.
- Fonctionnalités réellement terminées pendant ce lot : audit uniquement ; aucun correctif applicatif, activation, déploiement, migration ou changement de données métier.

### Inventaire vérifié dans le code

| Domaine | Fonctionnement présent | Limites observées |
| --- | --- | --- |
| Accès et compte | Onboarding, navigation invitée, OTP email/SMS, création après vérification, nom de profil, renouvellement et déconnexion | Jetons et état d’onboarding en mémoire ; pas de restauration de session après redémarrage. L’activation effective des fournisseurs OTP n’est pas retestée. |
| Catalogue | Catégories, recherche serveur, fiches, images, variantes, disponibilités, favoris serveur | Une seule page de 100 produits ; aucune pagination au-delà. Carrousel promotionnel statique, identifiants de produits de démo et offres non chargées depuis les campagnes. Les sections populaires/recommandées ne sont pas des statistiques de commandes par zone. |
| Food Builder | Groupes min/max, incompatibilités, quantités, prix indicatif, allergènes, préférences et notes par article, validation serveur avant ajout | Dépend du catalogue/configuration ; les préférences alimentaires du compte ne filtrent pas ce parcours. |
| Cake | En mode réel, liste paginée de devis, demande depuis produits/adresses serveur, date/heure, options, message, lien d’image, proposition de cuisine, acceptation/annulation et paiement | Paiement intégral avant production ; disponibilité dépend des produits Cake, de la cuisine et du fournisseur. Référence par URL, pas d’import de photo depuis l’appareil dans ce formulaire. Ancien configurateur à prix locaux réservé au mode démo. |
| Panier | Ajout simple/configuré, quantités, retrait, panier invité en mémoire, persistance HTTP authentifiée, coupons, devis serveur avec adresse | Synchronisation après connexion et remise à zéro lors du changement de compte incomplètes ; consignes générales non transmises à la commande. |
| Adresses et livraison | Création/édition/suppression, adresse par défaut, repères, carte, GPS, recherche/géocodage, couverture et zones via API | Dépend de Mapbox et des périmètres configurés. Les zones de démo initiales restent dans SessionController en cas d’échec du chargement ; l’écran Zone ne présente pas zonesError. |
| Checkout et paiement | Devis serveur, création idempotente, intention de paiement, ouverture HTTPS, reprise et annulation | Créneaux génériques affichés sans transmission de requestedTime. Fournisseur local PAYMENT_PROVIDER=mock ; espèces désactivées en mode réel. Aucun paiement réel validé durant cet audit. |
| Commandes | En cours/historique, détail, récapitulatif de facture, suivi production/livraison, WebSocket et rafraîchissement de secours, position/itinéraire du livreur | Liste limitée à 100 sans pages suivantes ; recommander ne reconstitue pas les variantes/options ; caches conservés à la déconnexion. |
| Assistance | Tickets, réclamations liées à une commande, messages et statuts | Livraison des réponses et parcours complet avec opérateur non testés ici. |
| Fidélité et offres | Solde/historique, récompenses, échange en coupon et validation au devis | Parrainage explicitement non disponible ; les avantages affichés sur sa page ne constituent pas un mécanisme actif. |
| Notifications | Boîte de réception, lus/non lus, FCM, permission et enregistrement d’appareil, consentement explicite aux offres | Réception réelle non testée ; canaux de notification SMS/email désactivés dans l’interface (distincts des OTP). |
| Confidentialité | Export JSON paginé des sections prévues et demande de suppression avec ticket | Demande de suppression seulement ; aucun effacement automatique effectif. |
| Groupe | Créer/rejoindre une session, code et participants côté serveur | Pas de panier collectif synchronisé dans ce parcours : les suggestions alimentent CartController individuel. Paiement groupé indisponible. |
| Programmation et abonnements | Créneaux hebdomadaires enregistrés/activables ; catalogue de formules, demande, statut et pause | Pas de commande automatique ni paiement récurrent ; création de créneau sans composition des articles dans l’écran actuel. |
| Assistant et voix | Recommandations par filtre de budget ; interprétation textuelle serveur | Pas d’IA générative constatée ; choix d’envie sans effet serveur, microphone sans capture ; seul le premier produit interprété est affiché et l’ajout simple ne reprend pas sa quantité. |
| Avis, préférences et langues | Écrans présents | Avis non enregistrés et exemples statiques dits « vérifiés » ; préférences alimentaires en mémoire sans application au catalogue ; sélection English sans système de traduction global, Ewe désactivé. |

### Écarts prioritaires et preuves

1. **Priorité 1 — données chargées conservées après déconnexion.** `SessionController.signOut()` nettoie la session/adresses mais les contrôleurs globaux de commandes, panier, engagement, support et favoris ne sont pas réinitialisés. `OrdersPage` recharge seulement si son état est idle. Sonde widget reproduite : après suppression des tokens et passage invité, la commande synthétique du précédent client reste visible sans nouvel appel HTTP. Il s’agit de données déjà chargées côté client ; aucun contournement des permissions serveur n’est allégué. Sources : `lib/main.dart`, `lib/core/state/session_controller.dart:215`, `lib/features/orders/orders_page.dart:28`.
2. **Priorité 1 — programmation du checkout non appliquée.** La liste `kDeliverySlots` est statique et `deliverySlot` reste un libellé local ; `HttpPricingRepository.quote()` n’envoie pas `requestedTime`, pourtant prévu et contrôlé côté Core API. Choisir « Demain » ne programme donc pas la commande ordinaire. Le nouveau parcours Cake transmet bien sa date séparément. Sources : `lib/features/checkout/checkout_page.dart:16`, `lib/core/repositories/http_repositories.dart:656`, backend `commerce.service.ts` et `commerce/README.md`.
3. **Priorité 1 — consignes générales perdues.** `cart.orderInstructions` est affiché dans le récapitulatif, mais `POST /orders` transmet seulement quoteId/paymentMethod ; le backend accepte pourtant instructions. Les notes propres aux articles et celles des adresses sont distinctes et bien sérialisées. Sources : `lib/core/state/cart_controller.dart:33`, `lib/features/checkout/checkout_page.dart:193`, `lib/core/repositories/http_repositories.dart:979`.
4. **Priorité 1 — confirmation d’avis trompeuse.** « Publier mon avis » vide le champ et affiche « Avis enregistré » sans repository ni HTTP ; les avis statiques apparaissent sous « Avis vérifiés » également en mode réel. Sonde widget reproduite sans aucun fournisseur/repository injecté. Source : `lib/features/support/support_pages.dart:575`.
5. **Priorité 2 — reprise de panier et de commande incomplète.** Le panier est initialisé avant authentification ; le succès OTP recharge favoris/fidélité/notifications mais ne recharge ni ne fusionne le panier serveur. Recommander recherche le produit par son nom, force variant=null et modifiers=[], convertit le détail ancien en note : aucune reproduction fidèle des personnalisations. Sources : `lib/main.dart:113`, `lib/features/auth/otp_page.dart:50`, `lib/features/orders/reorder_page.dart:35`.
6. **Priorité 2 — préférences et promesses de contenu.** Préférences alimentaires non persistées ni appliquées, langue non traduite, humeur sans effet sur les recommandations, bannières promotionnelles figées, catalogue/historique plafonnés. Ces fonctions doivent être raccordées ou leur portée annoncée précisément avant qualification commerciale.

### Vérifications et suite

- Tests effectués : `flutter test --no-pub --concurrency=1 --reporter expanded` : **81 réussis, 1 ignoré** (`core_api_live_test`, LIVE_API_TESTS absent). `flutter analyze --no-pub` : **aucun problème**. Deux sondes temporaires supplémentaires : **2 réussies**, reproduisant les défauts avis/déconnexion ; elles décrivent l’état défectueux observé et ne sont pas des tests de correction.
- Accès au cache SDK : première tentative de tests bloquée en lecture seule ; relance autorisée hors sandbox réussie. Fichiers de preuve dans `docs/testing/evidence/functional-20261101/` : suites, analyse, sondes et source des sondes archivée en `.dart.txt` pour ne pas polluer l’analyse documentaire.
- Environnement lu sans divulgation de secrets : Express USE_DEMO_DATA=false, OTP_SMS_ENABLED=true ; backend AUTH_DEV_OTP=false, PAYMENT_PROVIDER=mock. Sonde GET `/api/v1/health/ready` sur l’hôte LAN configuré : connexion refusée, y compris hors sandbox. Disponibilité limitée à cet instant ; aucun service redémarré.
- Tests non effectués : recette connectée de bout en bout, nouveaux builds Android/iOS/Web, paiement marchand, OTP livré, push reçu, Mapbox réel, cuisine/livraison, navigateur/appareil réel. Aucun niveau de couverture en pourcentage ni état production déduit des tests locaux.
- Fichiers modifiés : ce journal, journal central `../docs/PROJECT_STATE.md` depuis le dossier Express, quatre fichiers de preuve. API / tables / événements modifiés : aucun.
- Décision : maintenir cet audit séparé des corrections ; le journal historique L11 décrit l’implémentation des devis Cake plus récente que la décision de cadrage L10.
- Prochaine tâche recommandée : corriger d’abord isolation des données par session, transmission date/consignes et avis ; fiabiliser panier/recommande ; ensuite remettre l’API de recette à disposition et valider le parcours complet avec paiement/fournisseurs et appareils cibles.


## 2026-11-01 — Plan de correction Express C01–C06 (implémentation)

- Périmètre : Express, Core API et modération Admin ; Dely conserve son contrat.
- C01 : controllers privés recréés à chaque identité, données masquées immédiatement à la déconnexion ; choix fusion/conservation/remplacement du panier invité ; sauvegardes versionnées, retour serveur et reprise de requête incertaine avec clé stable.
- C02 : date/heure réelle vers le devis, consignes vers la commande, invalidation/expiration du devis, prix des lignes issus du snapshot serveur ; création séparée du paiement et reprise par identifiant ; résultat lu sur le serveur.
- C03 : avis réel unique par commande livrée possédée, note 1–5/commentaire 1–240, auteur public « Client vérifié », publication après modération ; états PENDING/PUBLISHED/REJECTED/HIDDEN, version, motif, audit et périmètre cuisine ; export et inventaire vie privée étendus.
- C04 : recommande par endpoint serveur avec confirmation de remplacement et contrôle de version ; catalogue et commandes paginés.
- C05 : promotions fictives réservées à la démo, zones réelles sans substitution, français actif et sélecteurs localisés ; préférences alimentaires locales clairement indiquées ; assistant par budget, interprétation de tous les articles/quantités, erreurs et limites des modules avancés explicites.
- C06 : migration additive `202611010004_order_reviews` appliquée uniquement sur `miadounou_platform_test`, Redis 15 ; Docker Desktop démarré après autorisation. Les 18 tests HTTP/PostgreSQL/Redis passent, y compris commande → paiement mock → KDS → livraison → avis/modération. Aucun fournisseur réel activé ni migration de la base de développement.
- Vérifications intermédiaires : backend 376 réussis/5 ignorés ; Express 96 réussis/1 ignoré avant les derniers contrôles visuels ; Dely 18 réussis. Qualification finale et détails consignés dans `docs/testing/EXPRESS_CORRECTIONS_20261101.md` à la racine de l’écosystème.
- Revue Impeccable : captures WidgetTester 360/768/1280 ; corrections locales du contraste et du préremplissage du créneau demandées par le relecteur indépendant ; verdict de reprise encore attendu à cette étape.
- Limites : session en mémoire conservée ; appareils natifs, paiement marchand, OTP/push externes non qualifiés. Déploiement applicatif et migration partagée restant des opérations distinctes.


## 2026-11-01 — Corrections Express C01–C06 : qualification finale

- Implémentation terminée dans Express, Admin et Core API. La reprise d’une recommande après réponse incertaine réinitialise aussi les anciens créneau, coupon et consignes une fois le serveur confirmé.
- Suites : Express **100 réussis / 1 ignoré**, Admin **200 / 2**, backend **376 / 5**, intégration isolée **18 / 0**, Dely **18 / 0** ; aucun échec. Les 9 tests ciblés du panier ont été rejoués après le dernier ajustement, sans double comptage. Analyses Express et Admin : aucun problème.
- Revue indépendante finale : **ship limité aux constats F1/F2**, contraste local des actions/erreurs et préremplissage du créneau corrigés. 27 captures WidgetTester aux largeurs 360/768/1280, dont 21 Express et 6 Admin ; compte rendu UI et preuves reliés au rapport.
- Contrats OpenAPI/types backend et Admin synchronisés. Migration additive `202611010004_order_reviews` appliquée seulement à `miadounou_platform_test` sur PostgreSQL :5434, Redis 15 sur :6380 ; paiement mock et fixtures synthétiques. Aucun déploiement, migration de la base partagée ou activation de fournisseur réel.
- Rapport consolidé : `docs/testing/EXPRESS_CORRECTIONS_20261101.md` à la racine de l’écosystème ; documentation visuelle : `docs/testing/EXPRESS_UI_REVIEW_20261101.md` ; preuves : `docs/testing/evidence/express-corrections-20261101/`.
- Prérequis de déploiement : migration de la base cible avant backend/clients. Validation sur appareils Android/iOS, OTP/push/Mapbox externes et paiement marchand restant hors qualification locale ; session en mémoire conservée.


## 2026-11-01 — Réanalyse Express après migrations et relance

- Périmètre : audit fonctionnel Express et contrats backend concernés ; aucun correctif applicatif ni écriture métier sur la base partagée. Rapport central : `docs/testing/EXPRESS_REANALYSE_20261101.md` ; preuves `docs/testing/evidence/express-reaudit-20261101/`.
- État actuel pris en compte : 26 migrations déployées sur `miadounou`, API et worker relancés dans la session précédente. API LAN configurée dans Express désormais joignable, HTTP santé OK et dépendances PostgreSQL/Redis disponibles.
- Vérifié pendant cette passe : analyse Flutter sans problème ; suite Express avec `.env` et `LIVE_API_TESTS=true` **100 réussis / 1 ignoré**, catalogue réel activé, scénario configuration absente ignoré. Quatre sondes diagnostiques confirment des défauts, sans les corriger ; une sonde backend confirme le refus de fournisseur avant accès DB.
- R1/P1 : requête privée en visiteur (favori, validation du Food Builder) reçoit 401, déclenche une expiration de session inexistante et peut effacer le panier invité. R2/P1 : réponse de création perdue puis expiration/recalcul du devis produit deux POST de création avec clés distinctes ; risque de doublon si le premier a été validé, sans double commande réelle créée par l’audit. R3/P2 : les classements de l’accueil utilisent les six premiers produits à défaut de badges ; actuellement les mêmes six produits indisponibles dans les trois listes.
- Configuration bloquante C1 : client réel envoie `paymentMethod=cinetpay`, backend `PAYMENT_PROVIDER=mock` ; refus 400 confirmé. Aucune activation de fournisseur effectuée.
- Données publiques courantes : 16 produits dont 10 disponibles avec stock de test, aucun configurable ; 16 statuts allergènes UNVERIFIED ; 28 zones desservies ; endpoint avis public 200, liste vide.
- Limites : pas de nouvelle recette authentifiée sur base partagée, OTP/push/paiement réel, appareils ou build release. Session en mémoire conservée conformément au périmètre retenu. Prochaine tranche : R1/R2, alignement explicite de l’environnement de recette, R3 et données de personnalisation, puis recette complète sur appareils.


## 2026-11-01 — Express R1/R2/R3 et paiement mock explicite (plan appliqué)

- **Date / périmètre :** 1 novembre 2026 ; Express, Core API, contrats partagés et services locaux.
- **Objectif :** préserver le panier invité, récupérer une création incertaine sans doublon, supprimer les classements inventés et permettre la simulation locale choisie par le propriétaire.
- **Terminé :** 401 visiteur sans expiration ; favori vers connexion/retour produit ; FAQ sans tickets privés en visiteur ; Food Builder local avec validation serveur lors du transfert. Tentative de création figée dans le repository de session, reprise visible dans panier/checkout sans devis valide, URL canonique de commande, retrait confirmé des seules quantités commandées. Paiement commun ordinaire/Cake/historique, mode fourni par l’API, résultat typé, succès/échec simulés explicites et état serveur relu ; libellé sans débit dans les commandes. Accueil « À découvrir » / « Prêts rapidement » et état indisponible honnête.
- **Fichiers :** repositories/client HTTP, modèles paiement/commande, contrôleurs cart/catalog/order, écrans invités, accueil, checkout et commandes ; backend commerce/payments/controller/DTO ; tests et contrats OpenAPI/types. Liste complète dans le rapport lié.
- **API / tables / événements :** GET `/checkout/payment-options`, POST `/payment-intents/:id/simulate` authentifiés CUSTOMER ; simulation réservée au propriétaire, mock et développement/test, montant serveur, événement stable et transaction du webhook signé réutilisée. Aucune table ni migration ajoutée. Contrats backend/Admin identiques.
- **Vérifications :** Express : 123 réussis/1 ignoré ; backend : 382 réussis/5 ignorés ; intégration isolée PostgreSQL/Redis : 19 réussis ; Admin : 200 réussis/2 ignorés ; Dely : 18 réussis. Ciblés UI : 20 réussis, 24 captures à 360/768/1280 px. Revue indépendante : F1/F2 résolus, verdict `ship` local ; documentation vérifiée. Analyse Flutter finale sans anomalie ; preuves détaillées dans le rapport.
- **Exploitation :** API et worker locaux redémarrés ; PID 150087/150095, services actifs, 0 redémarrage automatique au contrôle. API prête (PostgreSQL/Redis up), route capacités : 401 sans authentification, heartbeat 15:06:09 → 15:07:44 UTC. Aucun nouveau déploiement de migration nécessaire.
- **Décisions / limites :** simulation locale assumée et indiquée, aucun débit marchand. Reprise en mémoire pendant la session, pas de persistance après arrêt du processus. Aucun changement du catalogue partagé, stocks, prix ou allergènes. Pas de test sur appareil physique, de geste natif ou d’encaissement réel ; aucune déclaration de préparation à la production.
- **Prochaine étape recommandée :** recette sur appareils Android/iOS des parcours validés localement ; activation du prestataire réel uniquement dans un lot explicitement configuré et testé.
- **Rapport et preuves :** [Corrections Express](../../docs/testing/EXPRESS_RECOVERY_20261101.md).


## 2026-11-02 — Connexion Express Web à l’API locale

- Date / périmètre : 2 novembre 2026 ; Express Web et services Core API locaux.
- Objectif : corriger `loadZones failed` / `ERR_CONNECTION_TIMED_OUT` vers `192.168.1.166:3000`.
- Diagnostic vérifié : le PC utilise désormais `10.131.100.68` ; l’ancienne IP LAN ne répond plus. API et worker systemd inactifs, aucun serveur sur :3000 ; PostgreSQL :5434 et Redis :6380 déjà en écoute. Express Web utilise le loopback :8080.
- Terminé : `express/.env` pointe vers `http://localhost:3000/api/v1` pour le navigateur du PC. Backend recompilé avec Node 24 ; API et worker relancés avec le script existant, actifs et sans redémarrage automatique au contrôle. Serveur Flutter arrêté puis relancé avec le fichier corrigé.
- Fichiers modifiés : `express/.env`, `COMMANDES_LANCEMENT.md`, journaux central/Express/backend ; artefacts de compilation régénérés. API / tables / événements : inchangés ; aucune migration ni import de données.
- Vérifications : compilation TypeScript réussie ; HTTP 200 pour health/ready (PostgreSQL et Redis up), delivery/zones (28), catalog/categories (4), catalog/products (16). En-tête CORS présent pour `http://127.0.0.1:8080`. Tests Flutter existants environnement + catalogue réel : 5 réussis, 1 ignoré (configuration absente, incompatible avec le .env injecté), aucun échec.
- Tests non effectués : suite complète, parcours authentifiés, appareils physiques, fournisseurs externes.
- Décision / limites : localhost convient au navigateur du PC et au lanceur Android USB avec redirection ; pour un appareil Wi-Fi, configurer l’IP actuelle du PC et les autorisations de développement correspondantes. Configuration des autres applications conservée. Les services systemd restent transitoires et doivent être relancés après une nouvelle session système.
- Prochaine étape : rouvrir Express sur http://127.0.0.1:8080 ; suivre le dépannage ajouté au guide si le réseau change à nouveau.
- Contrôle final : pré-requête CORS HTTP 204 ; compilation Flutter Web terminée et service disponible sur http://127.0.0.1:8080. Écran d’accueil initial (onboarding) affiché dans le navigateur intégré, aucune entrée error/warn remontée lors du contrôle. Catalogue réel validé par le test Flutter ; parcours navigateur au-delà de cet écran non effectué.


### 2026-11-02 — Libération du port Express pour le terminal utilisateur

- Le lancement manuel échouait car le serveur Flutter PID 7834, lancé par Codex pendant la vérification précédente, occupait encore 127.0.0.1:8080.
- Arrêt propre via `q` dans la session Flutter existante ; sortie 0. Liaison temporaire au port 8080 réussie puis refermée ; API health/ready toujours HTTP 200.
- Aucun code ni paramètre modifié, aucun nouveau serveur Flutter lancé. L’utilisateur peut reprendre `bash scripts/project.sh express` dans son terminal.
- Pas de nouvelle suite applicative : intervention limitée au cycle de vie du processus local. Journaux central et Express actualisés.

### 2026-11-02 — Diagnostic du crash Chromium et validation de la fiche produit

- Périmètre / objectif : Express Web ; crash « code 9 », badges à 360 px et assertion clavier.
- Diagnostic : deux processus Chromium tués par le noyau pour épuisement mémoire à 14:58:03 et 14:58:18. Le `Wrap` des badges et le test de mise en page étaient déjà présents à l’inspection ; validés sans nouveau changement Dart.
- Fichiers modifiés : guide central `COMMANDES_LANCEMENT.md`, journaux central et Express, six captures régénérées dans `docs/testing/evidence/product-layout-20261102/`. API / tables / événements inchangés.
- Tests : `flutter test --no-pub test/product_detail_layout_test.dart --dart-define=CAPTURE_PRODUCT_LAYOUT=true` : 6/6 réussis à 320/360/768 px, composable/signature. Captures signature aux trois largeurs et composable à 360 px inspectées. Analyse statique de la fiche produit et du test : aucune anomalie.
- Non effectué : suite complète, reproduction sur Chromium de l’utilisateur ou appareil physique, lancement/mesure du mode profile. Fixtures locales uniquement pour les captures.
- Décision / risques : aucune modification du SDK local 3.47.9, aucun masquage de l’assertion ViewInsets. Correctif moteur amont identifié : c59df99ac2d443e93ba5c42fe2c6b4c1009e9a6b ; absent du code local inspecté, à qualifier séparément sur les trois apps. Aucun processus utilisateur arrêté ni nouveau serveur lancé.
- Prochaine étape : libérer de la mémoire en fermant les applications inutilisées, effectuer un hot restart puis recharger après sélection du profil mobile DevTools. Le guide présente aussi `bash scripts/project.sh express --profile` comme aperçu compilé optionnel, sans gain mémoire mesuré ni promesse de correction du clavier.


## 2026-11-02 — Mémoire du build Android Express

- Date / périmètre : 2 novembre 2026 ; CLIENT Express, configuration de compilation Android locale.
- Objectif : corriger « Gradle build daemon disappeared unexpectedly » pendant le lancement sur le téléphone 23090RA98G.
- Diagnostic confirmé : le noyau Linux a tué le PID Java 13201 à 15:32:51 pour épuisement mémoire ; ce PID correspond exactement au daemon Gradle du log utilisateur. Machine : 7,6 Gio de RAM et 2 Gio de swap. Preuve conservée dans `express/docs/testing/evidence/android-build-20261102/oom-kernel.log` depuis la racine de l’écosystème.
- Terminé : tas Gradle 3 Gio → 1536 Mio, metaspace 1 Gio → 512 Mio, cache de code 256 → 128 Mio ; un worker au lieu de deux, parallélisme désactivé conservé ; Kotlin dans le processus Gradle au lieu d’un daemon séparé ; JVM de build libérée après compilation. Les allocations natives et Flutter restent hors de ces plafonds.
- Fichiers modifiés : `express/android/gradle.properties`, `COMMANDES_LANCEMENT.md`, journaux central et Express, preuves de diagnostic/build. Aucun changement d’API, table, événement ou logique Dart.
- Vérifications déjà effectuées : syntaxe Bash du lanceur USB valide ; téléphone connecté et architecture arm64-v8a confirmée ; API locale health/ready HTTP 200. Firebase Android régénéré par le script existant depuis `.env`, sans divulgation de valeurs.
- Validation Android : `flutter build apk --debug --target-platform android-arm64 --no-pub --dart-define-from-file=.env` réussi, sortie 0, assembleDebug 161,8 s ; APK de 129 Mio dans `express/build/app/outputs/flutter-apk/app-debug.apk`. Aucun nouvel OOM noyau depuis le début du build ; mémoire disponible remontée à environ 2,9 Gio après fermeture du processus Gradle.
- Validation téléphone : lanceur USB avec `--no-pub --no-resident --use-application-binary=build/app/outputs/flutter-apk/app-debug.apk`, sortie 0 ; installation en 13,6 s, moteur Flutter chargé et processus `com.miadounou.express` PID 29860 actif. Redirection adb tcp:3000 → tcp:3000 confirmée ; aucun processus Flutter de contrôle maintenu après ce lancement. Preuves `build.log` et `run.log` dans le même dossier que le diagnostic OOM.
- Limite du contrôle visuel : téléphone en veille (`mWakefulness=Dozing`), capture noire ; écran et navigation non qualifiés. Des messages constructeur/GPU sont présents dans logcat ; aucune assertion Dart ni exception fatale repérée dans l’extrait inspecté, sans conclusion sur tous les parcours. Déverrouiller le téléphone pour poursuivre la recette.
- Tests non effectués : suites fonctionnelles complètes, build release/iOS et parcours commande/paiement ; ce lot porte sur les ressources de compilation.
- Décisions / limites : conserver les versions Gradle 8.14.3, AGP 8.11.1 et Kotlin 2.2.20. Leurs avertissements de fin de support et le décalage SDK XML restent visibles ; aucune validation contournée. La montée de versions doit être qualifiée séparément. Le profil mémoire peut ralentir les compilations et ne garantit pas de supporter des applications lourdes simultanées.
- Prochaine étape : utiliser `bash express/scripts/run-android-usb.sh` depuis la racine pour charger `.env` et rediriger l’API ; éviter plusieurs compilations concurrentes.

## 2026-11-03 — Analyse catalogue et personnalisation Express

- Périmètre : CLIENT, parcours catalogue/recherche/fiche/ajout rapide/Food Builder/panier ; inspection du backend catalogue et appels publics en lecture seule. Aucune correction ni publication demandée dans ce lot.
- État réel : 16 produits, 10 disponibles, 4 catégories ; aucun composable, variante, groupe d’options ni gâteau public. Bol et gâteau préparés précédemment restent des brouillons ; la création d’ingrédients et de recettes de test dans l’Admin ne les expose pas dans Express.
- Fonctions vérifiées : catégories reçues, pagination, filtres/tri, variantes et prix, contraintes et incompatibilités, annulation d’édition sans perte, remplacement sans doublon, recherche désordonnée/effacée et navigation Cake conservée après connexion.
- Écarts : allergènes absents de l’encart d’ajout rapide pour les listes vides (4 plats disponibles concernés), contraste blanc/corail 3,24:1, préférences de piment contradictoires à l’édition, notes des plats classiques non éditables depuis le panier, recherche sensible aux accents et suggestions anciennes, section composable vide, erreur réseau traitée comme plat disparu, boutons de quantité 32 px sans nom sémantique.
- Tests : `flutter analyze --no-pub` sans problème ; 25 tests existants réussis ; 9 sondes finales confirment les défauts observés. Captures 390 px avec Manrope inspectées. Calibration du banc de test documentée, sans modification de l’application.
- Fichiers : rapport central `docs/audits/EXPRESS_CATALOGUE_PERSONNALISATION_20261103.md` et preuves `docs/testing/evidence/express-catalog-personalisation-review-20261103/` depuis la racine de l’écosystème, ce journal et journal central. Aucun endpoint, contrat, table, événement, stock ni statut modifié.
- Non testé / suite : pas de lecteur d’écran/appareil, paiement, production ni performance réelle. Corriger et revérifier les écarts avant ouverture des composables ; conserver la décision de publication séparée.


## 2026-11-03 — Corrections de traçabilité Express L1–L5 autorisées

- Périmètre : Express et backend central, selon le plan explicitement autorisé.
- Terminé : L1–L5, provenance et politique TEST, fraîcheur et contexte cuisine, états et montants fidèles, préférences compatibles, contenus/politiques documentés. Détail et fichiers dans le journal central `../../docs/PROJECT_STATE.md`, le rapport `../../docs/audits/EXPRESS_DATA_TRACEABILITY_CORRECTIONS_20261103.md` et le manifeste des preuves.
- Contrats : extensions additives, OpenAPI/déclarations backend/Admin synchronisés. Aucune route, table, migration ni donnée métier modifiée ; aucun brouillon publié.
- Vérification : Flutter 163 tests réussis (2 optionnels ignorés), 21 cas de traçabilité repris et 2 tests visuels complémentaires ; analyse sans problème. Backend compilé, contrats vérifiés, 8 fichiers de tests isolés réussis. Les passes recoupées ne s’additionnent pas. Captures 390/1280 px inspectées.
- DB/API : preuve READ ONLY réussie à 16 h 47 UTC/Abidjan ; dernière tentative bloquée par indisponibilité des services. Cycle Admin en mémoire, pas de transaction réelle. Aucun paiement, commande, migration, seed ni relance de service.
- Risques / suite : déploiement backend avant Express ; recette sur services disponibles/appareils ; A15 stock implicite 100 conservée pour un lot de migration distinct. Stocks TEST/allergènes non vérifiés non validés automatiquement.


## 2026-11-03 — Retrait des données opérationnelles TEST/DEMO

- Instruction propriétaire exécutée sur la base locale : 56 ingrédients, 18 recettes TEST, 3 fournisseurs fictifs et 56 mouvements supprimés ; 200 portions TEST retirées de 10 produits. Produits/brouillons approuvés, clients, adresses, panier et historique préservés.
- Express utilise uniquement HTTP ; mode démo non réactivable par drapeau, anciens tarifs Cake/promotions statiques retirés. Fixtures déplacées sous test/ ; seed/import TEST désactivés ; modèle de proposition Cake approuvé conservé séparément.
- Contrats et schéma inchangés ; aucune migration, publication, commande ou paiement. Seules données ciblées, versions/révisions et traces de nettoyage modifiées.
- Tests : Flutter 166 réussis (2 optionnels ignorés), 6 tests environnement avec drapeau démo forcé, analyse sans problème ; backend compilé, 83 scénarios réussis dans 5 fichiers, dont 8 de nettoyage. DB/API READ ONLY : 16 publics, 0 disponible, 42 non publics refusés, aucun marqueur opérationnel TEST restant.
- Rapport/manifeste : ../../docs/maintenance/TEST_DEMO_REMOVAL_20261103.md et ../../docs/testing/evidence/test-demo-cleanup-20261103/. Sauvegarde privée ciblée réalisée avant la transaction. Docker Desktop relancé ; aucune API principale/worker ou migration lancé.
- Limites/suite : saisir des stocks réels avant remise en vente. Historique et fixtures de test légitimes conservés hors parcours applicatifs.


## 2026-11-03 — Passage du paiement Express à PayDunya

- Périmètre / objectif : paiement partagé backend–Express, PayDunya sélectionné par le propriétaire.
- Livré : adaptateur PAR, webhook authentifié puis confirmation serveur, validation du montant et de la référence, règlement transactionnel idempotent, prévention des factures multiples après réponse perdue, reprise de la facture confirmée ; ancien CinetPay conservé pour l’existant. Client Express et route de retour compatibles, état PROCESSING reprenable, libellés et URL sécurisés. Contrats backend/Admin synchronisés.
- Fichiers / preuves : manifeste ../../docs/testing/evidence/paydunya-20261103/files-changed.json ; rapport ../../docs/maintenance/PAYDUNYA_INTEGRATION_20261103.md ; configuration ../../backend/docs/api/PAYDUNYA.md.
- API / données : webhook PayDunya additionnel et enums étendus ; schéma et migrations inchangés. Aucune mutation métier ni transaction réelle, aucun retour de données TEST/demo dans les parcours. .env privé sélectionnant paydunya/live ; clés et URL publiques absentes, paiement explicitement indisponible.
- Tests : backend compilé, 85 tests isolés réussis ; Flutter complet 171 réussis, 2 optionnels ignorés ; quatre cas PayDunya et première sélection de 40 cas repris sans additionner les passes ; analyse sans problème ; typecheck strict et copies de contrats identiques/idempotentes ; six captures nouvelles à 390/1280 px.
- Non testé / limites : prestataire réel, PostgreSQL concurrent, Admin authentifié, appareils et déploiement ; API/worker non relancés. Remboursements automatiques PayDunya indisponibles, restent PENDING pour rapprochement opérateur. Encaissements tardifs ou création incertaine sans preuve : rapprochement requis, aucune fausse confirmation ou simulation.
- Suite : renseigner les variables privées et URL HTTPS réelles, déployer backend avant Express, valider le compte et les liens applicatifs lors d’une recette distincte autorisée ; intégrer un contrat de remboursement approuvé avant exploitation financière complète.


## 2026-11-03 — Chargement des zones Android rétabli

- Périmètre / objectif : corriger `loadZones failed: ApiException(null): Le serveur est indisponible` dans Express Android, sans données de secours.
- Cause vérifiée : appareil USB autorisé et redirection tcp:3000 déjà correcte ; PostgreSQL/Redis sains, API arrêtée puis redémarrage bloqué par PAYDUNYA_NOTIFY_URL manquante avec des identifiants partiels. La validation du paiement bloquait toute l’API locale.
- Terminé : liste des paramètres PayDunya requis centralisée ; configuration incomplète autorisée pour démarrer l’API en développement/test, avec paiement unavailable et nouvelles commandes refusées. Staging/production et configurations complètes restent stricts. Valeurs privées préservées, aucune clé ou URL inventée. API recompilée et relancée seule via miadounou-api.service, Node 24 ; worker laissé inactif.
- Fichiers : backend/src/modules/commerce/paydunya-config.ts, backend/src/config/env.validation.ts, backend/test/paydunya.test.cjs, backend/docs/api/PAYDUNYA.md ; rapport docs/maintenance/ANDROID_ZONES_RECOVERY_20261103.md, preuves docs/testing/evidence/android-zones-recovery-20261103/, journaux central/backend/Express.
- API / tables / événements : contrats, routes, schéma et sources Flutter inchangés. Aucun paiement, commande réelle, publication, seed, migration ou message déclenché par l’agent. API active avec sa maintenance interne existante ; pas de worker financier lancé.
- Vérifications : compilation TypeScript réussie ; 7 tests PayDunya, 4 environnement et 1 commerce ciblé réussis (12 au total). HTTP 200 live/ready, PostgreSQL/Redis up ; 28 zones et 16 produits observés côté PC ; HTTP 200 et 28 zones avec kitchenId depuis le téléphone vers localhost:3000 via adb reverse. Configuration PayDunya test : trois URL absentes, capacités unavailable ; aucun appel prestataire. Preuves expurgées, aucune valeur privée exportée.
- Non effectué / limites : rendu de l’écran après réessai non observé ; aucune source client changée, pas de nouvelle analyse/suite Flutter ni de compilation Android. Identifiants PayDunya présents mais non vérifiés ; notification/retour/annulation à renseigner avant recette sandbox.
- Suite : appuyer Réessayer/Actualiser les zones dans Express ou remettre l’application au premier plan ; conserver l’API et le tunnel USB actifs. Compléter PayDunya séparément sans masquer les erreurs réseau par des données fictives.


## 2026-11-03 — PayDunya : finalisation du parcours sandbox local

- Périmètre / instruction : backend partagé, Express Android et identification Admin ; propriétaire ayant renseigné les clés, demande de finaliser le paiement en développement.
- Terminé : les URL d’action sont facultatives uniquement en test + development/test. Nouveau POST /api/v1/orders/:id/payment/refresh propriétaire CUSTOMER, clé UUID et quota Redis 20/min ; contrôle du token enregistré auprès de PayDunya, montant/référence/mode/compte vérifiés, même règlement sérialisable/idempotent que l’IPN. Aucun token, montant ou statut client n’est accepté comme preuve et aucun contrôle ne crée de facture.
- Contrats : environment facultatif sur capacités/intention, paymentEnvironment projeté sur commandes à partir du snapshot JSON ; mode enregistré avant création distante. OpenAPI/types backend et copies Admin synchronisés, typecheck strict et génération idempotente réussis. Routes existantes, pagination, enveloppes et schéma conservés ; aucune migration.
- Éléments établis sur le vrai sandbox : clés acceptées, facture technique 200 FCFA créée et relue, état PENDING, référence et mode test confirmés. Minimum de 200 FCFA appris de la réponse 4003 : refus avant commande/intention, sans augmenter artificiellement le total. Deux origines officielles strictement validées (paydunya.com observée réellement, app.paydunya.com compatible documentation). Deux factures techniques créées pendant l’ajustement, aucune commande DB métier ni paiement réel. Token de contrôle privé sous backend/.tmp/paydunya-dev-check/, empreinte seule exportée.
- Express : mode test visible, vérification au retour au premier plan et bouton Vérifier le paiement ; pas de navigation prématurée vers une confirmation, erreur conservée, message de confirmation explicite après preuve serveur. Mode inconnu si absent, cache/copy compatibles. Admin identifie les paiements sandbox sans modifier le prestataire brut. Registre sandbox dans customer_payments_test / paydunya_test_clearing, distinct des encaissements réels.
- Fichiers : sources paiement/configuration/contrôleur/service/DTO, configuration exemple/Compose, génération types/contrats, modèles/repository/écran Express et tests, modèle/libellé Admin et test ; documentation et journaux. Liste et empreintes : docs/testing/evidence/paydunya-dev-final-20261103/files-changed.json ; rapport docs/maintenance/PAYDUNYA_DEV_FINAL_20261103.md.
- Vérification : compilation TypeScript ; 92 tests backend réussis dans cinq fichiers. Flutter complet final 174 réussis, 2 optionnels ignorés, commande terminée avec succès ; 44 ciblés et 7 PayDunya repris séparément, passes non additionnées. Première passe globale ayant affiché les réussites mais terminé par signal rejouée séquentiellement. Analyses Express et Admin sans problème ; 2 tests Admin réussis. Captures 390/1280 px, erreurs et confirmation test inspectées. Contrats stricts/identiques/idempotents validés.
- Environnement exécuté : NODE_ENV=development, PAYMENT_PROVIDER=paydunya, PAYDUNYA_MODE=test, clés conservées dans le .env privé sans modification ni export ; trois URL laissées vides, capacités redirect/test. API seule relancée, santé PostgreSQL/Redis HTTP 200 ; worker laissé inactif. 16 produits / 0 disponible et 28 zones observés, sans imposer les anciens effectifs.
- Téléphone : reconnexion USB confirmée par le propriétaire ; tunnel 3000 rétabli, application installée ouverte, Flutter attach puis hot restart réussi en 14 131 ms ; détachement laissant l’app active. Code Dart de la session mis à jour et zones lues depuis le téléphone HTTP 200 / 28 zones. Première tentative native interrompue sur téléchargement Gradle, puis compilation APK debug ARM64 hors ligne réussie en 10 min 11 s (197 tâches, 16 exécutées). APK installé par adb install -r, données conservées, démarrage à froid et accès aux 28 zones HTTP 200 vérifiés. Preuves android-build-result.json et android-runtime.json ; avertissements Gradle/AGP/Kotlin existants à traiter séparément.
- Non effectué / limites : aucune commande/stock/recette/brouillon métier créé, modifié ou publié pour tester ; aucun débit réel, transfert, remboursement, migration, seed ni notification externe déclenché par l’agent. Succès/échec des commandes validés en mémoire, facture distante laissée en attente ; pas de recette client complète sur un produit disponible. Remboursements automatiques PayDunya indisponibles ; création incertaine et encaissement tardif restent soumis au rapprochement. Staging/production stricts, test interdit, URL live obligatoires.
- Suite : utiliser un panier de produits disponibles validés dans Admin, ouvrir PayDunya test puis revenir dans Express ou Vérifier le paiement. Les données métier de démonstration ne sont pas réintroduites. APK autonome disponible dans express/build/app/outputs/flutter-apk/app-debug.apk et installé sur le téléphone ; préparer séparément URL publiques et contrat de remboursement pour le réel.


## 2026-11-06 — Correction des écarts catalogue Express (F01–F08)

- Périmètre : CLIENT. Relecture des huit écarts de `docs/audits/EXPRESS_CATALOGUE_PERSONNALISATION_20261103.md` contre le code actuel.
- Déjà corrigés dans le code (constatés, non retouchés) : F01 avertissement allergènes toujours affiché à l'ajout rapide ; F03 préférences/piment structurés ; F04 « Modifier » disponible pour tout plat non Cake ; F05 recherche sans accents côté serveur et suggestions issues du catalogue ; F06 section « À composer » masquée si vide ; F07 état d'erreur distinct sur la fiche.
- Corrigés dans ce lot : F02 contraste (`AccessibleActions` appliqué au catalogue, à l'ajout rapide, à la fiche produit et au bouton d'ajout, corail `#AD351E`) ; F08 boutons de quantité avec zone tactile de 44 px, libellés et infobulles (« Augmenter la quantité », « Diminuer la quantité », « Retirer l'article »).
- Fichiers : `lib/shared/widgets/product_widgets.dart`, `lib/features/catalog/catalog_page.dart`, `lib/features/catalog/product_detail_page.dart`, `lib/features/cart/quick_add_sheet.dart`, nouveau test `test/quantity_stepper_a11y_test.dart`.
- Vérifications : `flutter analyze` sans problème ; `flutter test` : tous réussis (2 ignorés), dont 2 nouveaux.
- Non fait : aucune donnée catalogue modifiée (allergènes UNVERIFIED, stocks TEST, produits composables en brouillon : décisions métier via l'Admin) ; pas de contrôle visuel ni sur appareil.


## 2026-11-06 — Parcours navigateur et corrections de l'accueil/Explorer

- Parcours Express Web vérifié dans le navigateur intégré (mode profile, API locale) : zone, accueil, catégories, catalogue, fiche, ajout panier, quantité 1→2 (3 500 → 7 000 FCFA), redirection vers la connexion. Non fait : compte client/OTP, paiement PayDunya test.
- Corrigé : images de catégories distinctes (`lib/core/repositories/http_repositories.dart`) ; bloc « Compose ton repas » et section « À composer » limités aux produits composables disponibles (`lib/core/state/catalog_controller.dart`). Analyse sans problème, suite Flutter réussie.
- Constats : le mode release web refuse `http://` (seul https accepté) ; utiliser `bash scripts/project.sh express --profile` pour tester en local. Les 18 produits appartiennent tous à la cuisine Hôtel Tiama — Plateau ; seules les 4 zones de cette cuisine ont une offre, les 24 autres affichent « Aucune offre pour cette zone ». À décider côté métier (rattacher des produits aux autres cuisines ou limiter les zones proposées).


## 2026-11-06 — Corrections du parcours commande (zone, adresse, panier)

- Constatés pendant le parcours navigateur : message « ajouté au panier » qui reste affiché et recouvre le bouton du bas ; adresse du checkout perdue au changement de zone ; « Revalider les articles » sans effet pour un plat d'une autre cuisine.
- Corrigé : les SnackBars avec action ne persistent plus (`persist: false`, 4 s) sur fiche, ajout rapide et Food Builder ; `SessionController` sélectionne l'adresse enregistrée de la nouvelle zone (par défaut d'abord) au lieu de n'en laisser aucune ; `CartController.revalidateContext(catalog:)` remplace un plat simple (sans variante ni options) par le même plat (même nom) de la cuisine courante et renvoie le nombre d'articles restants ; la page panier l'annonce et demande de retirer les autres.
- Fichiers : `lib/features/catalog/product_detail_page.dart`, `lib/features/cart/quick_add_sheet.dart`, `lib/features/builder/food_builder_page.dart`, `lib/core/state/session_controller.dart`, `lib/core/state/cart_controller.dart`, `lib/features/cart/cart_page.dart`, nouveau test `test/cart_zone_fixes_test.dart`.
- Vérifications : `flutter analyze` sans problème ; suite complète réussie (3 nouveaux tests). Non fait : nouveau contrôle visuel dans le navigateur après ces corrections.
- Limites : le remplacement se fait par nom de plat ; un plat personnalisé ou avec variante reste signalé comme incompatible. La commande de test `2f347c1e-dfe9-47fd-81f4-4fc6d92897c2` reste en attente de paiement PayDunya sandbox.


## 2026-11-06 — Vérification des fonctions de personnalisation

- Constat code/tests : Food Builder (6 étapes), Cake (demandes de devis), notes par plat, préférences et incompatibilités couverts par les suites existantes (`catalog_builder_fixes_test`, `cake_quotes_test`, `catalog_operations_test`) ; tous réussis.
- Constat navigateur (Bol à composer, zone Adjamé — Tiama, accès direct `#/food-builder/<id>`) : étapes Base, Protéine, Sauce, Garnitures (max 3 respecté, 4e option grisée « Limite de choix atteinte »), Niveau de piment, Préférences/récapitulatif ; sélections par défaut ; suppléments (+1 500 bœuf, +500 avocat) ; prix indicatif recalculé 2 500 → 4 500 FCFA ; récapitulatif exact ; avertissements allergènes présents.
- Corrigé : pour un plat indisponible, le bouton final et l'encadré disaient « Choix obligatoires manquants » ; ils disent désormais « Produit indisponible » (`lib/features/builder/food_builder_page.dart`, test `test/builder_unavailable_label_test.dart`).
- Non vérifié : ajout au panier d'une composition et demande de devis Cake réels, car « Bol à composer » et « Gâteau personnalisé » sont indisponibles (brouillons non publiés) et n'existent que dans la cuisine Hôtel Tiama.
- Constat : accès direct à la composition d'un produit indisponible possible par URL ; seule l'étape finale le bloque.


## 2026-11-10 — Corrections de la revue design (frontend Express)

- Accessibilité : `tooltip` ajouté aux 12 `IconButton` sans nom (commandes, suivi, recherche, catalogue, catégories, groupe, connexion, composition, récompenses, compte).
- Textes client : suppression du jargon et de l'anglais visibles (« Dark kitchen », « Food Builder », « Cake Builder », « Core API », « backend », « validation serveur ») ; titre de composition « Compose ton plat », lien « Créer mon gâteau ». Pastilles techniques « Catalogue chargé/connecté au backend » et « Catalogue API actif » retirées (`CatalogDataBadge` supprimé).
- Accueil : sections vides (catégories, encart de composition, carrousels) masquées au lieu de laisser des trous ; vignette gâteau avec icône de repli ; encart et logo sans dégradé.
- Largeur : nouveau `ReadableWidth` (760 px max, centré, MediaQuery ajustée) monté dans le `builder` de `MaterialApp.router`.
- Divers : poignée sur les feuilles du bas (thème, sauf ajout rapide qui a la sienne) ; squelette de chargement immobile si « réduire les animations » ; tailles 14.5 → 14 et 10 → 11 ; photos de démonstration renommées (`assets/images/*.jpg` sans `_null_<id>`) ; description du `pubspec.yaml`.
- Vérifications : `flutter analyze` sans problème ; `flutter test` 234 réussis, 3 ignorés (comme avant) ; captures 390×844 dans `docs/testing/evidence/express-polish-20261108/design-20261110/`. `dart format lib` a aussi reformaté `session_persistence.dart` et `delivery_proof_card.dart` (mise en forme seule).
- Non fait, dépend du propriétaire : icône d'application (toujours `assets/icons/dreamflow_icon.jpg`), logotype dessiné, vraies photos des plats ; mode sombre écarté (exigence produit « toujours clair »). Non vérifié sur appareil iOS/Android ni au lecteur d'écran.

## 2026-11-10 — Corrections de l'audit UX et fonctions complémentaires (frontend Express)

- Périmètre : CLIENT (Express) uniquement. Aucun contrat API, table ou événement modifié ; aucune dépendance ajoutée.
- Connexion : champ du code avec libellé « Code à 6 chiffres », `AutofillHints.oneTimeCode`, ouverture automatique du clavier, envoi automatique au 6ᵉ chiffre, erreur annoncée (`liveRegion`) ; champ téléphone avec `AutofillHints.telephoneNumberNational`.
- Panier : retrait d'un article (glissement ou bouton) suivi d'un message « Annuler » pendant 5 s (`CartController.restoreItem`, à la position d'origine, revalidé par le serveur comme toute sauvegarde) ; raison affichée au-dessus de « Commander » quand il est désactivé (`checkoutBlockedReason`).
- Réseau : `NetworkStatus` alimenté par `HttpApiClient` et `HttpCatalogRepository` (échec avant réponse = injoignable, toute réponse = joignable) ; bandeau « Hors connexion » global (`NetworkBannerHost`) avec « Réessayer ». Pas de plugin de connectivité.
- Images : `FoodImage` décode à la taille affichée (`cacheWidth`), réserve l'espace avec un squelette pendant le chargement, fondu à l'arrivée (désactivé si animations réduites), exclue de l'arbre d'accessibilité (le nom du plat est toujours affiché à côté).
- Suivi : statut annoncé à chaque changement (`liveRegion`), vibration courte au changement d'étape, tirer pour actualiser. Tirer pour actualiser aussi sur le catalogue.
- Messages d'erreur : `userErrorMessage` (`core/validation/user_error_message.dart`) remplace les affichages bruts d'exception (`$e`, `e.toString()`) : 17 dans les écrans (compte, récompenses, recherche, profil, adresses, carte, assistance, commandes, ajout rapide, fiche produit, pages complémentaires) et 9 dans les contrôleurs (catalogue, fidélité, notifications, zones, adresses, commandes, assistance), dont le texte est affiché par les écrans.
- Divers : confirmation avant déconnexion ; retour haptique (ajout au panier, paiement confirmé, code vérifié/refusé) ; libellés 11 → 12 px (hors barre d'onglets et attribution carte) ; couleurs en dur rattachées à `AppColors` (nouveau `primaryLight`), sauf couleurs de marque des opérateurs de paiement ; `DemoDataBadge` supprimé avec ses 8 appels (il ne s'affichait plus depuis le retrait du mode démo, commit 85f2136).
- Fonctions ajoutées : recherches récentes (`RecentSearches`, 8 termes max, sur l'appareil, effacées à la déconnexion, par terme ou en bloc) ; page Paramètres enrichie (notifications, effacement de l'historique, confidentialité, « Nos engagements », centre d'aide, licences) et accessible depuis le menu Compte (« Paramètres et à propos »).
- Décision respectée : Parrainage, Commande de groupe, Commande par texte, Préférences alimentaires et Langue restent masqués du Compte et des Paramètres (`test/navigation_test.dart`, « account hides features that are not ready for launch »).
- Fichiers créés : `lib/core/network/network_status.dart`, `lib/shared/widgets/network_banner.dart`, `lib/core/state/recent_searches.dart`, `lib/core/validation/user_error_message.dart`, `test/ux_audit_fixes_test.dart`.
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 3 ignorés (234 + 10 nouveaux ; même nombre d'ignorés qu'avant).
- Tests non effectués : aucun rendu vérifié à l'écran pour ce lot (ni navigateur, ni appareil, ni lecteur d'écran) ; remplissage automatique du code SMS et vibrations non vérifiables hors appareil réel ; pas d'E2E avec le backend.
- Incohérences / risques connus : le bandeau « Hors connexion » reflète la joignabilité du serveur vue par les requêtes, pas l'état du réseau du téléphone ; il n'apparaît qu'après un premier échec. Pas de cache disque des images (demanderait une dépendance : décision du propriétaire). `dart format lib` a reformaté quelques lignes de `home_page.dart`.
- Prochaine tâche recommandée : vérification sur appareil Android/iOS (code SMS, TalkBack/VoiceOver, 375 px), puis décision sur le cache disque des images.

## 2026-11-10 — Refonte visuelle : démarrage animé, accueil, catalogue, Explorer (frontend Express)

- Périmètre : CLIENT (Express) uniquement. Aucun contrat API, table ou événement modifié ; aucune dépendance ajoutée ; aucun module supprimé.
- Décision : demande explicite du propriétaire de refaire le design (démarrage animé, catalogue, autres écrans). Elle prime sur la phrase de `PRODUCT.md` « Aucun nouveau système visuel ni redesign global n'est adopté » (non modifiée : à mettre à jour par le propriétaire s'il confirme). L'identité est conservée : thème clair, corail `#F45D3B`, encre `#AD351E`, ivoire `#FFF9F5`, Manrope. Seule la présentation change.
- Démarrage (`splash_page.dart`) : une séquence de 1,3 s jouée une fois — l'assiette arrive, son bord corail se trace, trois accompagnements se posent dessus, puis le nom et la promesse. Sortie à 1,6 s (1,4 s avant) une fois la session relue (délai maximal de 6 s inchangé). La barre de progression n'apparaît que si la lecture de session dépasse la séquence. « Réduire les animations » : composition finale affichée d'emblée.
- Animations partagées (`shared/widgets/motion.dart`, nouveau) : durées et courbes communes (`AppMotion`), entrée échelonnée jouée une seule fois par écran (`EntranceGroup` / `EntranceItem`, rien n'apparaît en fondu au défilement), retour tactile des cartes (`PressableScale`). Toutes s'effacent si « réduire les animations » est actif.
- Cartes produit (`product_widgets.dart`) : photo en tête, pastille sur la photo, prix jamais tronqué (rétrécit au besoin), bouton d'ajout avec cible de 44 px et nom accessible (« Ajouter <plat> »), plat épuisé signalé par un libellé et une photo atténuée. `ProvenanceNotice` compact : plus de ligne vide quand tout est vérifié (textes d'alerte inchangés).
- Accueil (`home_page.dart`) : l'adresse de livraison passe en tête (une seule zone tactile), encart « Compose ton repas » illustré par le premier plat composable, catégories en assiettes rondes dont le nom n'est plus coupé au milieu d'un mot, hauteur des carrousels calculée d'après le contenu. Corrigé : « Voir tout » d'un carrousel de catégorie ouvre désormais le catalogue filtré sur cette catégorie (avant : tout le catalogue sous le titre de la catégorie). Retiré : icône de filtres décorative dans le champ de recherche.
- Catalogue (`catalog_page.dart`) : catégories avec vignette (celle d'arrivée défile jusqu'à être visible), tri en premier, compteur de résultats annoncé aux lecteurs d'écran, « Réinitialiser » dès qu'un filtre est actif, liste qui rejoue son entrée à chaque changement de filtre ou de tri.
- Explorer (`categories_page.dart`) : catégories en vignettes photo avec nom et nombre de plats (3 colonnes à partir de 600 px) ; l'icône de recherche de la barre, redondante avec le champ, est retirée ; l'espace vide sous la grille quand aucun plat n'est composable est supprimé.
- Présentation (`onboarding_page.dart`) : la photo de chaque étape suit le glissement. Barre d'onglets (`app_shell.dart`) : onglet courant sur une pastille, icône en encre `#AD351E` (5,8:1 sur la pastille ; le corail donnait 2,9:1), libellés qui rétrécissent au lieu d'être coupés à 320 px.
- Fichiers créés : `lib/shared/widgets/motion.dart`, `test/redesign_capture_test.dart` (captures sur demande, `--dart-define=CAPTURE_REDESIGN=true`).
- Fichiers modifiés : `lib/features/startup/splash_page.dart`, `lib/features/startup/onboarding_page.dart`, `lib/features/home/home_page.dart`, `lib/features/catalog/catalog_page.dart`, `lib/features/catalog/categories_page.dart`, `lib/features/shell/app_shell.dart`, `lib/shared/widgets/product_widgets.dart`, `lib/shared/widgets/data_notices.dart`.
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 4 ignorés (les 3 d'avant + le test de captures, sur demande). Captures relues à 390×844, 320×640 et 768×1024 avec le catalogue de démonstration : `docs/testing/evidence/express-redesign-20261110/` (démarrage à trois instants, présentation, accueil, Explorer, catalogue, catalogue filtré).
- Tests non effectués : aucun appareil Android/iOS, aucun lecteur d'écran, aucune mesure de fluidité réelle ; taille de texte agrandie non capturée pour les nouveaux écrans (seul le test existant de la présentation la couvre) ; pas d'E2E avec le backend. La séquence de démarrage n'est vérifiée que sur trois images fixes, pas en mouvement.
- Incohérences / risques connus : les photos du démarrage, de la présentation et de l'encart gâteau restent les photos de démonstration embarquées (`AppImages`) — à remplacer par celles de la cuisine. Le texte blanc sur photo repose sur un voile sombre (calcul le plus défavorable, photo blanche : 5,7:1 pour le titre), non mesuré sur de vraies photos. L'écran natif de lancement (Android/iOS) n'a pas été aligné sur le fond ivoire. Fiche produit, panier, paiement, commandes et compte n'ont pas été refaits : ils héritent seulement des nouvelles cartes.
- Prochaine tâche recommandée : relecture sur appareil réel (fluidité du démarrage, TalkBack/VoiceOver), puis même traitement pour la fiche produit et le panier.

## 2026-11-11 — Refonte visuelle : fiche produit et panier (frontend Express)

- Périmètre : CLIENT (Express) uniquement, suite du lot du 10 novembre. Aucun contrat API, table ou événement modifié ; aucune dépendance ajoutée ; aucune action retirée.
- Fiche produit (`product_detail_page.dart`) : photo plus haute (320 px) sur laquelle la page remonte en feuille arrondie ; le nom du plat prend place dans la barre une fois la photo défilée ; pastille au-dessus du nom ; variantes en choix pleine largeur (libellé à gauche, « Inclus » / supplément / « Épuisé » à droite, annoncées comme boutons radio) au lieu de pastilles ; portion affichée avec les autres repères ; « Composition détaillée à confirmer par la cuisine » en phrase et non plus en pastille ; « Photo du plat à venir » remontée sous le nom ; cœur des favoris animé ; libellé « Ajout en cours… » pendant l'ajout ; bouton d'ajout et prix « À partir de » toujours sur une ligne (ils rétrécissent à 320 px). Les deux encadrés d'avertissement (informations à vérifier, allergènes) sont conservés tels quels.
- Panier (`cart_page.dart`) : ligne d'article refaite (photo 80 px, nom sur deux lignes, prix sous le nom) ; les vérifications en attente d'un article (prix, allergènes, stock de test) sont dites en entier sur une ligne discrète au lieu d'un encadré par article ; actions « Modifier » / retirer alignées à droite et renvoyées sous la quantité sur petit écran (à 320 px, leur largeur calculée dépassait celle de la carte ; débordement non observé avant modification) ; carte « Récapitulatif » titrée ; barre du bas sur une ligne (nombre d'articles et total à gauche, « Commander » à droite), total en fondu quand il change ; entrée échelonnée des articles à l'ouverture.
- Texte client modifié : « Total serveur » devient « Total confirmé » (même condition : devis serveur reçu) ; « Total indicatif » inchangé.
- Fichiers modifiés : `lib/features/catalog/product_detail_page.dart`, `lib/features/cart/cart_page.dart`, `test/redesign_capture_test.dart` (captures produit et panier ajoutées).
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 4 ignorés (inchangé). Captures relues à 390×844, 320×640 et 390×1500 avec le catalogue de démonstration : `docs/testing/evidence/express-redesign-20261110/` (`product-classic`, `product-configurable`, `product-classic-320`, `product-classic-full`, `cart`, `cart-320`, `cart-full`).
- Tests non effectués : aucun appareil Android/iOS, aucun lecteur d'écran ; états non capturés pour ces deux écrans : plat épuisé, variante épuisée, panier vide, panier à resynchroniser, code promo appliqué, texte agrandi (les tests existants les parcourent sans exception, sans contrôle visuel) ; pas d'E2E avec le backend.
- Incohérences / risques connus : dans le panier, l'avertissement par article n'a plus de titre « Informations à vérifier » ni d'encadré (les phrases sont identiques) — à confirmer par le propriétaire si la mise en avant précédente était voulue. Paiement, commandes, suivi et compte ne sont pas refaits.
- Prochaine tâche recommandée : relecture sur appareil réel, puis même traitement pour le paiement et le suivi de commande.

## 2026-11-11 — Refonte visuelle : commander, paiement, commandes et suivi (frontend Express)

- Périmètre : CLIENT (Express) uniquement, suite des lots des 10 et 11 novembre. Aucun contrat API, table ou événement modifié ; aucune dépendance ajoutée ; aucune action retirée. La logique de paiement (création, tentatives, sondage, reprise) et le temps réel du suivi ne sont pas touchés : seul l'affichage change.
- Nouveau widget partagé `lib/shared/widgets/choice_tile.dart` : ligne de choix exclusif (bordure, pastille radio, fond doux quand elle est choisie, contenu propre au choix ouvert en dessous). Il remplace le rendu des variantes de la fiche produit (aspect inchangé) et sert au créneau et aux moyens de paiement.
- Commander (`checkout_page.dart`) : carte d'adresse avec « Modifier » / « Choisir » ; créneau en deux choix (« Au plus tôt » / « À une date souhaitée ») au lieu d'un interrupteur, « Modifier la date et l’heure » restant dans le choix sélectionné ; récapitulatif titré avec le nombre d'articles ; barre du bas sur une ligne (total à gauche, « Choisir le paiement » à droite). Ce qui bloque le paiement est dit au-dessus du bouton (adresse manquante, zone non desservie, devis à confirmer) au lieu de remplacer son libellé ; seul « Calcul du devis… » reste dans le bouton.
- Paiement (`server_payment_page.dart`, `payment_method_picker.dart`) : montant en grand en tête, puis l'encadré d'environnement (simulation / test / PayDunya, textes inchangés), puis les moyens de paiement en lignes de choix ; le numéro et le code Orange Money s'ouvrent dans la ligne du moyen choisi ; erreurs en encadré avec « Actualiser » ; résultat final (confirmé, échoué, annulé, remboursé) en carte avec pictogramme. Pastilles d'opérateur dans la police de l'application ; libellé du champ « Code de paiement Orange Money » raccourci en « Code de paiement ». Clés de test et libellés des boutons inchangés.
- Commandes (`orders_page.dart`) : onglets en contrôle segmenté ; carte de commande refaite (statut et date, photos des plats superposées avec « +N », contenu, référence, total, « Suivre » en bouton plein pour une commande en cours, « Facture » sinon) ; pastille de statut avec point coloré et libellé foncé (le libellé vert sur fond vert donnait environ 3,9:1 par calcul, sous le seuil de 4,5:1) ; erreur de pagination en encadré.
- Suivi (`order_tracking_page.dart`) : carte de tête avec le statut serveur en grand, barre d'étapes « Étape N sur 7 », état de la connexion et dernière lecture ; chronologie verticale avec un pictogramme par étape (faite : cochée ; en cours : entourée ; à venir : grise) ; articles et informations réunis dans « Récapitulatif ». Titre de page « Suivi de commande » (la référence est dans la carte de tête).
- Détail de commande : en-tête statut + date + référence ; « Suivre la commande » et les actions (reprendre le paiement, annuler) remontées sous l'en-tête pour une commande en cours ; mention « Paiement simulé — aucun débit » quand le serveur le signale. Titre de page « Commande ».
- Confirmation après paiement (`payment_page.dart`) : la page de détail s'ouvre avec un bandeau « Paiement confirmé » (ou « Paiement simulé confirmé » / « Paiement de test confirmé », avec « Aucun débit réel »), affiché uniquement si le serveur indique la commande payée et non annulée.
- Accueil : bandeau « Commande en cours » restylé (`active_order_banner.dart`). Message de carte indisponible avec pictogramme (`delivery_map.dart`).
- Textes client modifiés : « Total serveur » → « Total confirmé » sur la page Commander (aligné sur le panier) ; « Livrer à une date souhaitée » → « À une date souhaitée » ; libellés de blocage de la page Commander reformulés (voir ci-dessus).
- Fichiers modifiés : `lib/shared/widgets/choice_tile.dart` (nouveau), `lib/features/catalog/product_detail_page.dart`, `lib/features/checkout/checkout_page.dart`, `lib/features/checkout/server_payment_page.dart`, `lib/features/checkout/payment_method_picker.dart`, `lib/features/checkout/payment_page.dart`, `lib/features/orders/orders_page.dart`, `lib/features/orders/order_tracking_page.dart`, `lib/features/orders/active_order_banner.dart`, `lib/features/orders/delivery_map.dart`, `test/redesign_capture_test.dart`. `dart format` a été lancé sur `lib/features/orders/` : d'autres fichiers du dossier ont pu être reformatés (espaces uniquement).
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 4 ignorés (inchangé, dont les tests de paiement, de reprise de création, de détail de commande et les contrôles de contraste et de zones tactiles existants). Captures relues à 390×844, 320×640 et en pleine hauteur avec des données de démonstration : `docs/testing/evidence/express-redesign-20261110/` (`checkout*`, `payment*`, `orders*`, `tracking*`, `order-detail-full`, `order-confirmed`, `home-active-order`). Pour ces captures, le test donne aux moyens de paiement et à la commande en cours des valeurs fictives (mode simulation, statut « preparing ») : ce ne sont pas des données serveur.
- Tests non effectués : aucun appareil Android/iOS, aucun lecteur d'écran ; aucun paiement réel ni sandbox PayDunya ; états non capturés : attente de validation sur le téléphone, paiement externe, échec de tentative, création incertaine, carte Mapbox avec position du livreur, livreur affecté, code de remise, commande annulée ou en échec de livraison, liste périmée, texte agrandi (les tests existants en parcourent une partie sans exception, sans contrôle visuel) ; pas d'E2E avec le backend.
- Incohérences / risques connus : sur la page de suivi, la pastille à côté de « Progression » et le statut de tête viennent de deux calculs différents (statut client du serveur d'un côté, états paiement/livraison de l'autre) — déjà le cas avant, ils peuvent différer sur des données de démonstration sans statut serveur. Compte, connexion, adresses, constructeurs de repas et de gâteau, assistance ne sont pas refaits.
- Prochaine tâche recommandée : relecture sur appareil réel du parcours panier → paiement → suivi, puis même traitement pour le compte.

## 2026-11-11 — Refonte visuelle : compte (frontend Express)

- Périmètre : CLIENT (Express) uniquement. Aucun contrat API, table ou événement modifié ; aucune dépendance ajoutée ; aucune entrée de menu retirée ni ajoutée.
- Compte (`account_page.dart`) : en-tête de profil avec les initiales du client connecté (pictogramme pour un invité), nom en plus grand ; pour un invité, « Se connecter » est dans la carte de profil ; tuiles Commandes / Favoris / Points alignées à gauche, chiffres en plus grand, libellé qui rétrécit au lieu d'être coupé à 320 px ; entrée échelonnée de l'en-tête et des tuiles.
- Tuile de menu partagée (`AppMenuTile`, `brand_widgets.dart`) : pictogramme en corail d'action sur fond doux par défaut (au lieu de l'encre grise). Le changement s'applique aux 20 usages (compte, paramètres, assistance) ; une couleur passée par l'appelant est conservée.
- Textes client modifiés : « N adresse(s) enregistrée(s) » devient « Aucune adresse enregistrée » / « 1 adresse enregistrée » / « N adresses enregistrées » ; « N points cumulés » s'accorde (« 0 point cumulé », « 1 point cumulé »).
- Fichiers modifiés : `lib/features/account/account_page.dart`, `lib/shared/widgets/brand_widgets.dart`, `test/redesign_capture_test.dart`.
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 4 ignorés (inchangé). Captures relues avec l'utilisateur de démonstration « Client Démo » : `docs/testing/evidence/express-redesign-20261110/` (`account`, `account-guest`, `account-full`, `account-320`, `settings`). Le test de captures compte 36 prises, toutes réussies.
- Tests non effectués : aucun appareil Android/iOS, aucun lecteur d'écran ; pages d'assistance non capturées après le changement de teinte des tuiles (le test de captures ne fournit pas leur contrôleur) ; déconnexion et modification du profil non rejouées visuellement.
- Incohérences / risques connus : connexion / OTP, adresses, constructeurs de repas et de gâteau, recherche, favoris, fidélité, assistance et avis gardent leur mise en page précédente (ils héritent seulement des widgets partagés modifiés).
- Prochaine tâche recommandée : relecture sur appareil réel de l'ensemble du parcours refait ; décider ensuite s'il faut traiter connexion, adresses et constructeurs.

## 2026-11-11 — Refonte visuelle : constructeur de repas (frontend Express)

- Périmètre : CLIENT (Express) uniquement. Aucun contrat API, table ou événement modifié ; aucune dépendance ajoutée. Les règles du constructeur (min/max, incompatibilités, prix indicatif, validation serveur avant ajout) ne sont pas touchées.
- Constructeur de repas (`food_builder_page.dart`) : titre de l'étape en grand sous la barre de progression (« Étape N sur M ») au lieu d'un libellé répété ; chaque étape s'ouvre en haut de page (auparavant la liste gardait sa position de défilement en changeant d'étape) et entre une fois ; variantes en lignes de choix (`ChoiceTile`) avec leur prix ou « Épuisé » ; options en corail d'action quand elles sont choisies, case ou radio vide visible sur fond blanc, état coché annoncé aux lecteurs d'écran ; compteur de groupe avec chiffres foncés ; ce qui manque à l'étape est dit au-dessus du bouton (« Sauces : entre 1 et 2 choix ») ; boutons du bas qui rétrécissent au lieu de passer sur deux lignes.
- Encadré « Informations à vérifier » : toujours présent en entier à chaque étape ; il reste en tête à la première et à la dernière étape, et passe sous les choix aux étapes intermédiaires.
- Contrôleur (`food_builder_controller.dart`) : la phrase d'exigence d'un groupe est extraite dans `requirementOf` ; `missingRequirements` renvoie les mêmes textes.
- Fichiers modifiés : `lib/features/builder/food_builder_page.dart`, `lib/features/builder/food_builder_controller.dart`, `test/redesign_capture_test.dart`.
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 4 ignorés (inchangé). Captures relues à 390×844, 320×640 et en pleine hauteur avec le bol de démonstration : `docs/testing/evidence/express-redesign-20261110/` (`builder-step1`, `builder-step1-320`, `builder-step3-full`, `builder-last-full`).
- Tests non effectués : aucun appareil Android/iOS, aucun lecteur d'écran ; états non capturés : produit à variantes, option incompatible ou épuisée, limite de choix atteinte, modification depuis le panier, produit indisponible (les tests existants en parcourent une partie sans exception, sans contrôle visuel) ; validation serveur de la composition non rejouée.
- Incohérences / risques connus : le déplacement de l'encadré « Informations à vérifier » sous les choix aux étapes intermédiaires est à confirmer par le propriétaire. Le constructeur de gâteau n'est pas refait.
- Prochaine tâche recommandée : relecture sur appareil réel ; connexion, recherche, adresses et constructeur de gâteau restent dans leur mise en page précédente.

## 2026-11-11 — Refonte visuelle : connexion et code de vérification (frontend Express)

- Périmètre : CLIENT (Express) uniquement. Aucun contrat API modifié ; aucune dépendance ajoutée. L'envoi et la vérification du code ne sont pas touchés.
- Connexion (`phone_login_page.dart`) : choix SMS / Email en contrôle pleine largeur (moitié active sur pastille blanche, libellé plus gras ; SMS grisé quand il est désactivé par configuration) à la place du bouton segmenté sombre ; l'encadré gris « Vérification par email / SMS » devient une ligne d'aide sous le champ (même phrase, titre retiré) ; compteur « 0/254 » masqué (la limite reste appliquée).
- Code de vérification (`otp_page.dart`) : pictogramme du canal au-dessus du titre ; l'encadré gris « Code à usage unique » devient une ligne d'aide (même information).
- Adresses (`addresses_page.dart`) : bouton radio dans les couleurs du reste de l'application (corail d'action / gris lisible). Aucun autre changement.
- Fichiers modifiés : `lib/features/auth/phone_login_page.dart`, `lib/features/auth/otp_page.dart`, `lib/features/address/addresses_page.dart`, `test/redesign_capture_test.dart`.
- Tests effectués et résultats : `flutter analyze` sans problème ; `flutter test` 244 réussis, 4 ignorés (inchangé, dont le parcours de connexion email et SMS). Le test de captures compte 45 prises, toutes réussies ; `login`, `otp`, `addresses`, `search`, `favorites` ajoutées dans `docs/testing/evidence/express-redesign-20261110/`.
- Tests non effectués : aucun appareil Android/iOS, aucun lecteur d'écran ; aucun code réel reçu par SMS ou email ; la capture `otp` est prise sans demande de code en cours (état désactivé) ; formulaire de téléphone et erreurs de connexion non capturés.
- Incohérences / risques connus : recherche, favoris, fidélité, constructeur de gâteau, assistance, avis et création de profil gardent leur mise en page précédente (ils héritent des cartes et tuiles partagées déjà refaites).
- Prochaine tâche recommandée : relecture sur appareil réel de tout le parcours refait avant d'aller plus loin.

## 2026-11-18 (soir) — Avis et parrainage (audit complet)

- Avis (`reviews_page.dart`) : aucune étoile présélectionnée ; envoi sans note refusé (« Choisis une note de 1 à 5 étoiles. »), vérifié dans `test/corrections_ui_test.dart`.
- Parrainage (`rewards_page.dart`) : promesse de 1 000 FCFA / 250 points, faux code et boutons désactivés retirés ; une phrase indique que le parrainage n'est pas ouvert.
- Tests : `flutter test` 286 réussis ; analyse ciblée sans erreur. Non vérifié à l'écran. Non commité.

## 2026-11-19 — Photo de référence du gâteau envoyée depuis l'app

- Devis gâteau : « Ajouter une photo » (galerie, `image_picker` 1.2) remplace le champ « lien HTTPS ». La photo part directement vers le stockage privé par lien signé (aucun jeton API envoyé au stockage), puis le serveur la vérifie ; le devis envoie `cake.referenceImageFileId`. JPEG ou PNG reconnus par leur signature, 5 Mo au plus. iOS : `NSPhotoLibraryUsageDescription` ajouté.
- Tests : `test/cake_reference_photo_test.dart` (3) ; suite complète relancée.
- Non testé : sélection réelle d'une photo sur téléphone ; stockage en production (non configuré sur Render).
- Correctif : le formulaire de devis gâteau était dans un `ListView` qui détruit les champs hors écran ; `Form.validate()` les ignorait alors (message sans option non signalé avant l'envoi). Passage à `SingleChildScrollView` + `Column`. Suite complète : 289 réussis, 4 ignorés.

## 2026-11-20 — Relecture des textes d'Express

- Périmètre : CLIENT (textes affichés).
- Fait : jargon retiré (« serveur », « sandbox », « consentement actif », « Périmètres GPS non configurés », « OTP » dans les erreurs) ; tutoiement partout (« vous contacte », « Votre livreur », « Demandez », « Réessayez ») ; « e-mail » et « livreur » partout (plus de « email » ni de « coursier ») ; tirets cadratins retirés des libellés ; horaires du support écrits « 9 h à 22 h » ; l'accueil ne promet plus un support « joignable à tout moment » ; prix de la proposition de gâteau au format FCFA (`Formatters.price`) au lieu de « 4700 XOF ».
- Tests : `flutter test` 289 réussis, 4 ignorés (assertions mises à jour pour les nouveaux libellés) ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : rendu à l'écran de chaque texte modifié.

## 2026-11-20 — Motif de l'échec de livraison expliqué au client (Express)

- Périmètre : CLIENT (suivi de commande), dépend du champ `failureReason` de `GET /orders/:id/tracking` (backend, tâche 4).
- Fait : `failureReason` lu dans le suivi (facultatif) ; l'encadré « Échec de livraison » dit le motif (client injoignable, adresse introuvable, commande abîmée, autre/absent/inconnu) puis l'étape suivante : commande en espèces (moyen « Espèces à la livraison », comme ailleurs dans l'app) « annulée, rien encaissé », sinon « Notre équipe va te contacter ». Bouton « Signaler un problème » conservé.
- Fichiers : lib/core/models/order_models.dart, lib/core/repositories/http_repositories.dart, lib/features/orders/express_tracking.dart, lib/features/orders/order_tracking_page.dart, test/delivery_failure_message_test.dart.
- Tests : `flutter test` 292 réussis, 4 ignorés (3 nouveaux : chaque motif en espèces et en ligne, motif absent ou inconnu, rendu de l'encadré) ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : rendu sur un appareil ; lecture du champ contre un backend réel (contrat suivi d'après le rapport de la tâche 4).

## 2026-11-20 — Échec d'une commande en espèces : motif affiché

- Périmètre : CLIENT (suivi de commande).
- Fait : une commande en espèces dont la livraison échoue est annulée par le serveur dans la même étape (statut client `cancelled`). L'encadré « Échec de livraison » (motif + « Ta commande est annulée, rien ne t’a été encaissé. ») s'affiche désormais dès que le suivi contient `failureReason`, à la place de « Commande annulée ».
- Fichiers : lib/features/orders/order_tracking_page.dart, test/delivery_failure_message_test.dart.
- Tests : lecture du suivi `customerStatus: cancelled` + `failureReason` par le vrai parseur HTTP, et page de suivi affichant le motif et la phrase espèces ; `flutter test` 294 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : rendu sur appareil, contre un backend réel.

## 2026-11-26 — Zones tactiles à 48 px (audit UX Express, UX-14 et UX-15)
- Périmètre : CLIENT (accessibilité).
- Fait : les boutons + et − du `QuantityStepper` passent de 44 à 48 px (builder, fiche produit, panier, ajout rapide) ; les onglets « En cours » / « Historique » de Mes commandes passent de 44 à 48 px (conteneur de 56 px). Le disque visuel des boutons reste à 32 px.
- Fichiers : lib/shared/widgets/product_widgets.dart, lib/features/orders/orders_page.dart, test/quantity_stepper_a11y_test.dart (seuil 48), test/a11y_purchase_flow_test.dart (+8 écrans : builder, commandes, compte, adresses, checkout, présentation, favoris, récompenses).
- Tests : `flutter test` 322 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : rendu sur appareil, TalkBack ; devis gâteau et centre d'aide toujours absents du test d'accessibilité (fournisseurs manquants dans le harnais).
- Rapport : docs/audits/EXPRESS_UX_AUDIT_20261126.md.

## 2026-11-26 — Zones sans plat : « Bientôt disponible » (audit UX Express, UX-01)
- Périmètre : CLIENT (choix de zone).
- Fait : une zone sans plat commandable (`served` faux ou sans cuisine, nouveau getter `DeliveryZone.orderable`) s'affiche « Bientôt disponible » et ne peut plus être choisie, sur la page Zone de livraison et dans la feuille de zone de l'accueil. Si aucune zone n'est commandable, la page affiche « Aucune zone n'est encore desservie. Reviens bientôt. » et désactive « Valider ma zone ». Sans zone retenue, la zone par défaut est la première commandable. Le formulaire d'adresse n'est pas modifié (une adresse en zone non desservie reste enregistrable et mène à la page « zone non desservie »).
- Fichiers : lib/core/models/order_models.dart, lib/core/state/session_controller.dart, lib/features/startup/zone_page.dart, lib/features/home/home_page.dart, lib/main.dart, test/zone_orderable_test.dart.
- Tests : `test/zone_orderable_test.dart` (5 cas) ; `flutter test` 327 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : rendu sur appareil, contre un backend réel.
- Rapport : docs/audits/EXPRESS_UX_AUDIT_20261126.md.

## 2026-12-02 — Audit UI/UX Express : corrections d'accessibilité
- Périmètre : CLIENT (accessibilité, animations).
- Fait : bouton d'envoi d'un ticket nommé pour les lecteurs d'écran (« Envoyer le message », « Envoi en cours ») ; étapes du Food Builder avec une zone tactile de 48 px (barre visuelle inchangée) ; libellés de la barre d'onglets en 12 px au lieu de 11 ; animations de la connexion, de la présentation et de `StepProgressBar` sur les jetons `AppMotion`, coupées quand « réduire les animations » est actif (la présentation saute directement à la page suivante) ; le message « ajouté au panier » reste affiché tant que la navigation accessible est active ; icône gâteau de l'accueil en `AppColors.action` (contraste ≥ 3:1 sur pêche). Accolades ajoutées à 4 `if` signalés par l'analyse.
- Fichiers : lib/features/support/support_pages.dart, lib/features/builder/widgets/builder_header.dart, lib/features/shell/app_shell.dart, lib/features/auth/phone_login_page.dart, lib/features/startup/onboarding_page.dart, lib/shared/widgets/brand_widgets.dart, lib/features/catalog/product_detail_page.dart, lib/features/home/home_page.dart, lib/features/auth/otp_page.dart, lib/core/repositories/http_repositories.dart, test/auth_lifecycle_test.dart, test/checkout_consumption_test.dart.
- Tests : `flutter test` 438 réussis, 4 ignorés (avant le dernier changement du bouton d'envoi) ; tests support/ticket 143 réussis après ce changement ; contrôle ponctuel (test temporaire supprimé) `labeledTapTargetGuideline` + `androidTapTargetGuideline` sur les 39 routes à 390 px : tout passe ; `flutter analyze` sans erreur ni avertissement (104 infos de dépréciation `material.dart`).
- Non vérifié : intérieur du Food Builder (le harnais l'affiche en chargement), rendu sur appareil, TalkBack/VoiceOver, paysage. Liens d'attribution de la carte toujours en 11 px avec une petite zone tactile.
- Suite (même jour) : `test/all_screens_smoke_test.dart` vérifie désormais sur chaque route, à 390 px ×1.0 et 320 px ×1.3, `androidTapTargetGuideline` (48 dp) et `labeledTapTargetGuideline` ; 78 cas réussis. Ce contrôle a détecté le bouton d'envoi du ticket sans nom avant correction.
- Suite (même jour) : lien d'attribution de la carte Google (`lib/core/maps/google_map_view.dart`) en 12 px au lieu de 11, annoncé comme lien, zone tactile de 48 dp autour de l'étiquette blanche, qui garde sa taille. Tests carte, adresse et suivi : 19 réussis ; `flutter analyze` sans erreur ni avertissement. Non vérifié : rendu réel de la carte (il faut une clé Google Maps et une session de tuiles, absentes des tests).
- Suite (même jour), intérieur du Food Builder : contrôlé à chaque étape (base, sauces, fiche « Ta composition », vérification) à 400 px, texte ×1.0 et ×1.4. Défaut trouvé et corrigé : puces d'option (`OptionChip`) de 44 à 48 px de haut ; boutons − / + de `OptionQuantityControl` de 44 à 48 px de large (non présents dans le jeu de test, corrigés par cohérence). Nouveau test dans `test/food_builder_premium_ui_test.dart` (`androidTapTargetGuideline` + `labeledTapTargetGuideline`), qui échoue bien si la puce repasse à 44 px. `flutter test` 440 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement. Non vérifié : Cake Builder, rendu sur appareil, TalkBack/VoiceOver.

## 2026-12-02 — Revue HIG Express : corrections
- Périmètre : CLIENT (accueil, barre d'onglets, Food Builder).
- Fait : l'onglet Panier n'est plus un disque orange surélevé, c'est un onglet comme les autres avec son badge de quantité (`lib/features/shell/app_shell.dart`) ; le carré logo de l'en-tête d'accueil est retiré, le nom « Miadounou » reste (`lib/features/home/home_page.dart`) ; dans le builder, un sous-titre de groupe identique à la ligne de règle (« Obligatoire · 1 choix ») n'est plus affiché deux fois (`lib/features/builder/widgets/builder_group_section.dart`).
- Essayé puis annulé : texte courant `bodyMedium` de 15 à 16. Le décalage de mise en page faisait échouer le contrôle de contraste de la fiche produit sur un texte à moitié caché derrière la barre du bas ; resté à 15 en attendant une revue visuelle sur appareil.
- Non fait : logos Orange Money, MTN, Moov et Wave. Le projet ne contient pas leurs fichiers officiels ; les pastilles texte restent en attendant ces fichiers.
- Non fait (décision produit) : mode sombre.
- Tests : nouveau cas dans `test/food_builder_premium_ui_test.dart` (échoue bien si le doublon revient) ; `flutter test` 441 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement ; captures de démo régénérées (63 cas).
- Non vérifié : rendu sur appareil iOS/Android, TalkBack/VoiceOver.

## 2026-12-02 — Bugs Express : panier, paiement, devis gâteau
- Périmètre : CLIENT.
- Fait : (1) panier : le `QuantityStepper` est désactivé pendant un enregistrement ou une mise à jour en attente (`onChanged` devient optionnel) ; avant, un deuxième tap rapide était refusé avec « Une mise à jour du panier est en cours. » et la quantité ne prenait qu'un pas. (2) page de paiement : la vérification périodique (toutes les 4 s) ne lance plus de nouvelle requête tant que la précédente n'a pas répondu ; avant, jusqu'à 4 requêtes simultanées sur réseau lent. (3) devis gâteau : la lecture de la photo choisie est protégée (écran quitté, fichier illisible → message « Impossible de lire cette photo. »), et le bouton passe en attente dès la lecture.
- Fichiers : lib/shared/widgets/product_widgets.dart, lib/features/cart/cart_page.dart, lib/features/checkout/server_payment_page.dart, lib/features/builder/cake_quotes_page.dart, test/quantity_stepper_a11y_test.dart, test/payment_channels_test.dart.
- Tests : nouveau test de vérification lente du paiement (1 requête à la fois ; il en mesure 4 sans la correction) ; nouveau test du stepper désactivé ; `flutter test` 443 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement.
- Non vérifié : la photo du devis gâteau n'a pas de test automatique (sélecteur d'images natif) ; rendu sur appareil.
- Reste ouvert (plausible, non reproduit) : à la déconnexion sur réseau très lent (> 5 s), la suppression de l'appareil côté serveur peut partir sans jeton, et l'appareil rester inscrit aux notifications (`SessionController.signOut`).

## 2026-12-03 — Refonte visuelle Express : palette « orange vif »
- Périmètre : CLIENT (thème et composants partagés ; aucun changement d'API, de route ni de règle métier). Marchand/Admin/Dely et backend non touchés.
- Fait : tokens `AppColors` remplacés par la palette du brief (orange `#FF6500`/`#FF8A00`/`#E94B00`, crème `#FFF3EA`, blanc, noir doux `#202020`, bordures `#F2DED3`) ; encre `#B83A00` et texte secondaire `#6B6563` dérivés pour tenir 4,5:1 ; titres en 800 (headline, titleLarge) et 700 (titleMedium, boutons) ; boutons pleins en orange profond avec libellé gras ; bouton « Commander » de la bannière en pilule blanche ; logo et disque panier en dégradé ; pastilles de catégorie et d'état vide éclairées (dégradé blanc → pêche, ombre douce) ; ombre douce teintée orange ; ombre sur les cartes plat et `AppCard` ; petites icônes porteuses de sens en orange profond (loupe, cœur, coches, glyphes) ; `BrandLogo` aligné sur l'en-tête d'accueil (sac, dégradé).
- Corrigé : sur les écrans transactionnels (checkout, paiement, fiche produit, builder…), `AccessibleActions` remplaçait le fond des boutons ; désactivés, ils tombaient en gris Material au lieu du pêche du thème. Les boutons suivent maintenant le thème.
- Animations ajoutées : quantité du `QuantityStepper` qui roule (`RollingAmount`), statut du suivi qui glisse à chaque changement (`AnimatedSwitcher`, coupé si « réduire les animations »). Existants conservés : entrées de cartes, transitions d'onglets et de pages, Hero, pop des favoris et du badge panier, prix qui roulent, coche de confirmation.
- Tests : `flutter test` 444 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement ; contrôles de contraste, cibles tactiles et libellés sur toutes les routes (390 px ×1.0, 320 px ×1.3) au vert.
- Captures : `docs/testing/evidence/refonte-20261203/avant` et `apres` (63 cas chacun) ; rapport `../docs/audits/EXPRESS_REFONTE_UI_20261203.md` (racine du projet).
- Non vérifié : rendu sur appareil iOS/Android réel, TalkBack/VoiceOver, police Manrope réelle (les captures utilisent les fichiers de test). Non commité.

## 2026-12-03 — Refonte Express : états sélectionnés en orange vif
- Constat : l'encre `action` est passée de `#B8360F` à `#B83A00`, identique à l'œil ; onglets Accueil/Explorer/Commandes/Compte, puces sélectionnées, cases, radios, interrupteurs, tuiles de choix et onglets « En cours / Historique » n'avaient donc pas changé.
- Fait : onglet actif de la barre basse sur pastille pêche animée, icône en orange profond, libellé en encre 800 (hauteur de barre inchangée) ; puces sélectionnées (thème + `AccessibleActions`), cases, radios, interrupteurs, bordures et coches de `ChoiceTile` et du Food Builder, pastilles d'options à libellé gras, boutons +/−, segments de progression terminés, radios d'adresse, appareil courant : orange profond `#E94B00` ; onglets Commandes : segment plein orange profond, libellé blanc gras. Petit texte (liens, prix, bulles de discussion, niveau de piment) laissé en encre `#B83A00`.
- Tests : `flutter test` 444 réussis, 4 ignorés (contraste, cibles, libellés au vert) ; `flutter analyze` sans erreur ni avertissement. Captures `apres/` régénérées ; planche `docs/testing/evidence/refonte-20261203/comparaison-etats-selectionnes.png`.
- Limite : libellés blancs gras sur `#E94B00` (3,8:1) conformes à la règle du grand texte gras, pas au 4,5:1 strict. Non vérifié sur appareil réel. Non commité.

## 2026-12-03 — Refonte Express : finitions « orange vif »
- Périmètre : CLIENT (style uniquement ; aucune route, API ni règle métier modifiée). Dely, Admin et backend non touchés.
- Constat (revue des 63 captures) : sélecteur SMS / E-mail de la connexion encore en pilule blanche à texte encre ; listes du compte et des paramètres avec icônes grises nues (lignes des paramètres hors carte) ; une dizaine d'icônes et bordures encore à l'encre `#B83A00`.
- Fait : `AppMenuTile` avec pastille pêche et icône orange profond par défaut (la couleur d'un appelant, ex. danger, reste prioritaire) ; paramètres « Préférences » et « Données sur cet appareil » regroupés en cartes ; sélecteur SMS / E-mail en segment plein orange profond, libellé blanc gras ; titre de statut du suivi, icônes du checkout, de la preuve de livraison, de la carte, du livreur, du récapitulatif et des groupes du Food Builder, bordure de recherche active : orange profond `#E94B00`. Logos des moyens de paiement laissés à leurs couleurs de marque.
- Tests : `flutter test` 444 réussis, 4 ignorés (contraste, cibles, libellés au vert) ; `flutter analyze` sans erreur ni avertissement. Captures `apres/` régénérées ; planche `docs/testing/evidence/refonte-20261203/comparaison-finitions.png`.
- Déploiement : le job `deploy-cloudflare` de `main` échoue faute du secret `EXPRESS_WEB_ENV` (et des secrets Cloudflare) ; le site en ligne a été publié à la main depuis la branche de refonte.
- Non vérifié : appareils réels, TalkBack / VoiceOver. Non commité.


## 2026-12-03 — Express : passe de finition (polish)
- Périmètre : CLIENT (libellés et formatage ; aucune route, API ni règle métier modifiée).
- Constat : même notion nommée différemment selon l'écran (créneau « Au plus tôt » au checkout, « Au plus vite » au suivi et au détail ; « Statut paiement » / « Moyen » au détail contre « Statut du paiement » / « Paiement » au suivi ; « Ouvrir une réclamation » au détail alors que l'aide renvoie au bouton « Signaler un problème ») ; points de fidélité sans séparateur de milliers (« 1000 pts » à côté de « 6 800 FCFA ») ; captures `cart-empty` et `orders-empty` fausses (squelette de chargement et commande de démo au lieu de l'état vide).
- Fait : libellés alignés sur le checkout et l'aide dans `order_tracking_page.dart` ; points groupés par `Formatters.groupedNumber` (fidélité, compte) ; `test/redesign_capture_test.dart` charge le panier vide et ouvre Commandes sans commande (`noOrders`). Captures `apres/` régénérées pour 8 écrans.
- Tests : `flutter test` 444 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement (infos de dépréciation `material.dart` du SDK seulement).
- Laissé tel quel, à décider : slogan « Bon goût, partout avec vous ! » au vouvoiement (l'interface tutoie) ; photos de démo incohérentes (« Frites maison » montre une viande, « Attiéké » des feuilles de manioc) ; « Modifier » du panier en noir, celui du checkout en encre orange.
- Non vérifié : appareils réels. Non commité.

## 2026-12-04 — Accueil : nouvelle image de bannière et photos des catégories
- Bannière « Compose ton repas » : image fournie par le propriétaire (bol de poulet, fond orange), recadrée sur la carte (1547×616) à la place de `compose-banner-chicken.webp` ; ratio mis à jour dans `home_page.dart`.
- Bande des catégories de l'accueil : photo ronde de chaque catégorie au lieu de l'icône (`CategoryBubble` en mode photo). Le mode icône reste disponible, non utilisé.
- Vérifié : captures 390 / 320 / 768 px, `all_screens_smoke_test` et `category_icon_test` au vert, analyse sans erreur. Déployé sur Cloudflare (version e96589fe).

## 2026-12-04 — Logo Miadounou intégré
- Logo fourni par le propriétaire (cloche, main, vapeur, nom en rouge) détouré du fond crème : `assets/brand/logo-mark.png` (symbole) et `assets/brand/logo.png` (symbole + nom), fonds transparents.
- App : le symbole remplace le carré orange au sac dans l'en-tête de l'accueil et dans `BrandLogo` (splash, connexion) ; le nom « Miadounou » passe au rouge du logo `AppColors.brandRed` `#DC0217` (4,7:1 sur crème).
- Icônes : `assets/icons/app_icon.png` (symbole sur crème) remplace `dreamflow_icon.jpg` ; icônes Android et iOS régénérées (`flutter_launcher_icons`), icônes web 192/512 et maskables, favicon ; couleurs du manifeste web passées du bleu Flutter au crème.
- Vérifié : captures accueil 390/320, connexion, splash ; `all_screens_smoke_test` et `a11y_purchase_flow_test` (95) au vert ; analyse sans erreur.
- Non vérifié : icône sur téléphone réel (pas d'icône adaptative Android dédiée).

## 2026-12-18 — Express : passe « unslop » (finitions de style)
- Périmètre : CLIENT (style uniquement ; aucune route, API ni règle métier modifiée). Dely, Admin et backend non touchés.
- Constat : app déjà conçue (marque, `DESIGN.md`, photos) ; écarts entre le code et `DESIGN.md` : ombre douce teintée orange, titres en 800 au lieu de 600, prix en 900, une quarantaine d'espacements hors grille (10, 14, 18, 3, 5), icônes en 17 et 19, courbes à rebond, aide de recherche coupée à 375 px, noms de catégorie coupés dans Explorer, même photo de repli pour trois catégories.
- Fait : `AppShadows.soft` en noir doux 5 % ; titres (`displaySmall`, `headline*`, `titleLarge`, `titleMedium`, barre de titre) en 600, prix en 700 ; espacements ramenés sur 4/8/12/16 ; icônes de 17 et 19 passées à 18 ; jeton `AppRadius.xl` (24) à la place de `AppRadius.lg + 4`, coins de case à cocher à 6 ; `Curves.easeOutBack` remplacée par `AppMotion.enter` (5 endroits) ; aide de recherche « Rechercher un plat » ; 16 px entre les catégories de l'accueil ; nom de catégorie d'Explorer sur deux lignes, un mot seul rétrécit au lieu de se couper ; photo de repli propre pour `cat_cakes` (gâteau) et `cat_bowls` (bol). `DESIGN.md` mis à jour (aide de recherche, marge du champ à 16 px).
- Décisions du propriétaire : titres en 600 comme `DESIGN.md` ; mot « EXPRESS » du logo conservé tel quel.
- Laissé tel quel : slogan « Bon goût, partout avec vous ! », fond crème, pilules, dégradés listés dans `DESIGN.md`, boutons en 700 et titre de bannière en 800 (contraste sur orange), libellé de l'onglet actif en 800.
- Tests : `flutter test` 614 réussis, 4 ignorés ; `flutter analyze` sans erreur ni avertissement (infos de dépréciation `material.dart` seulement) ; nouveau test « Explorer keeps a long one-word category name whole » dans `test/navigation_test.dart`.
- Vérifié à l'écran : accueil et Explorer en web à 375 px. Non vérifié : autres écrans à l'œil, 320 px et texte agrandi à l'œil, appareils réels, captures `apres/` non régénérées. Non commité.

## 2026-12-20 — Express : cartes de plats, fiche produit et vol de la photo
- Périmètre : CLIENT (présentation uniquement ; thème, couleurs, routes, API et règles métier inchangés).
- Constat : la direction proposée à partir de la version en ligne (photo sur la bannière, catégories en photo, fiche avec photo pleine largeur et bouton « Ajouter · prix ») existait déjà dans le code local depuis les lots du 4 et du 18 décembre, non déployés. Seul le reste a été fait.
- Fait : cartes des carrousels (`ProductTile`) avec photo de 148 px (au lieu de 128) et temps de préparation en pastille blanche sur la photo ; prix des cartes en 700 (au lieu de 600) ; fiche produit avec le prix sous le nom (il défile quand une variante le change) et total animé dans le bouton « Ajouter » (`RollingAmount`) ; la photo vole de la carte vers la fiche (`ProductPhotoHero`, coupé si « réduire les animations ») depuis l'accueil, le catalogue, Explorer, la recherche et les favoris.
- Fichiers : `lib/shared/widgets/product_widgets.dart`, `lib/features/catalog/product_detail_page.dart`, `lib/nav.dart`, `lib/features/home/home_page.dart`, `catalog_page.dart`, `categories_page.dart`, `search_page.dart`, `favorites_page.dart`, `test/navigation_test.dart`, `DESIGN.md` (racine).
- Tests : `flutter test` complet 624 réussis, 4 ignorés (les 10 échecs venaient d'un fichier de capture temporaire, supprimé) ; après le dernier réglage de graisse, `navigation_test`, `data_traceability_test` et `all_screens_smoke_test` : 226 réussis ; analyse sans erreur ni avertissement. Nouveau test « a catalogue card opens its dish page with the photo flight ».
- Vérifié à l'œil : captures de test 390 × 844 de l'accueil et de la fiche (données de démonstration).
- Non fait : bol détouré qui déborde de la bannière (pas d'image détourée) ; bannière, catégories, panier, commandes et compte laissés tels quels.
- Non vérifié : le vol de la photo en mouvement, navigateur et téléphone réels, photos distantes du catalogue de production. Non commité, non déployé.

## 2026-12-20 — Express : passe « apple-design », l'étape en cours qui bat
- Périmètre : CLIENT (mouvement et retour tactile uniquement ; thème, routes, API et règles métier inchangés).
- Constat (revue HIG : `motion.md`, `playing-haptics.md`, `feedback.md`, `branding.md`) : l'app est déjà animée (entrées de sections, vol de la photo, prix et quantités qui roulent, transitions, coche de confirmation, vibration au changement de statut). Deux états vivants restaient figés : l'étape « En cours » du suivi, identique entre deux lectures du serveur, et le cœur des favoris, qui sautait sans retour tactile alors que l'ajout au panier en a un.
- Fait : widget `Ripple` (`lib/shared/widgets/motion.dart`), deux anneaux orange qui quittent le disque puis s'effacent en 1,4 s, sans boucle, muet si « réduire les animations » ; dans `OrderTimeline`, l'étape en cours le joue quand elle devient active et à chaque lecture réussie du serveur (`beat` = `lastSuccessfulRead`) ; `HapticFeedback.lightImpact()` au basculement d'un favori (`toggleFavoriteOrSignIn`).
- Écarté : étirement de la photo de la fiche au tirage (la courbe blanche du bas se déformerait avec le zoom) ; parallaxe de la bannière (la photo n'a pas de marge à droite) ; défilement automatique de la bannière (contraire au contrôle laissé à la personne).
- Tests : `flutter test` complet 627 réussis, 4 ignorés ; nouveau `test/ripple_test.dart` (joue, se repose, rejoue ; immobile si inactif ou animations réduites) ; `flutter analyze` sans erreur ni avertissement. Les 24 captures de `express-traceability-fixes-20261103` réécrites par la suite ont été restaurées.
- Non vérifié : l'onde en mouvement à l'œil (ni navigateur ni téléphone), la vibration sur appareil réel.
- Suite : commité (`612e3ec`, branche `feat/express-onde-suivi`, PR 14 ouverte, non fusionnée) ; publié à la main sur Cloudflare le 21/12 depuis cette branche (`wrangler deploy`, version `c2d5bdda`), le `main.dart.js` en ligne est identique à la compilation locale. Le lot du 20/12 (cartes, fiche, vol de la photo) part avec ce déploiement.

## 2026-12-27 — Express : en-têtes de sécurité du site web (audit du 21/12, constat M1)

- Fait : `web/_headers` (CSP, HSTS, `X-Frame-Options`, `nosniff`, `Referrer-Policy`), copié dans `build/web` par `flutter build web` et servi par Cloudflare. La CSP autorise par empreinte les quatre scripts en ligne que `firebase_core_web` injecte (core et messaging, avec et sans Trusted Types) ; sans elles, Firebase ne s'initialisait plus et les notifications push web s'arrêtaient.
- Tests : nouveau `test/web_headers_test.dart`, qui recalcule ces empreintes depuis la source du paquet et échoue si l'une manque (contre-épreuve faite avec une empreinte faussée). Site compilé du 20/12 servi en local par `wrangler dev` avec ces en-têtes : les cinq en-têtes sur la page, les scripts et les routes de l'app ; dans Chrome, aucune violation au démarrage, Firebase initialisé, écran d'accueil affiché ; sondes : requête sur URL blob, WebSocket, worker blob et tuiles de carte autorisés, script étranger, script en ligne et iframe externe bloqués.
- Non testé : suite `flutter test` complète (elle réécrit 24 captures d'archive) ; écrans après connexion sous CSP (carte, photo de profil, paiement), l'API refusant l'origine locale ; Firefox et Safari, dont les empreintes « sans Trusted Types » sont calculées mais pas jouées.
- Risque : une montée de version de `firebase_core_web` change les empreintes ; le test échoue alors et affiche les nouvelles.
- Suite : branche `fix/en-tetes-securite-web`, non commité, non déployé. La fusion dans `main` publie le site (CI) : contrôler ensuite les en-têtes par un GET et l'initialisation de Firebase dans la console.
