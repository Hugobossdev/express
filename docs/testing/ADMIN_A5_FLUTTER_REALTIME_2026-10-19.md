# A5.2 — Flutter, reconnexion et polling — 19 octobre 2026

## Livré

Transport natif WebSocket Flutter Web et coordinateur Dart Engine.IO v4/Socket.IO limité au namespace adopté ; pas de dépendance ajoutée. Token seulement dans le handshake, URI dérivée de l’origine API sans credentials/query API. Abonnement cuisine orders.read confirmé par accusé ; global/profil interdit sans socket. Reconnexion 2/4/8/16/30 s, handshake 10 s et heartbeat selon serveur borné 120 s. Nouvelle connexion/cuisine/token rend les callbacks précédents obsolètes ; pause/logout/dispose arrêtent timers et réseau.

Relecture REST après reconnexion et invalidation ; jamais de mutation locale des commandes depuis l’événement. IDs dédupliqués sur fenêtre mémoire 512, bursts regroupés 150 ms ; une lecture active reçoit un rattrapage unique. Le polling existant reste indépendant même connecté (60 s, backoff REST jusqu’à 300 s). Le shell réutilise liveVersion pour les contrôleurs actifs, permissions/filtres/pages conservés. Bandeau connecté/secours/suspendu reflète le transport et la préférence réelle. La dernière lecture affichée vient du REST.

## Preuves automatiques

- Suite Admin : 146/146, dont 7 nouveaux tests temps réel. URL sans secrets ; authentification/ack/heartbeat ; doublons/bursts/événements invalides ; perte/reconnexion ; génération et jeton remplacés ; handshake manquant/refus de room ; REST single-flight/rattrapage ; polling sans socket, permissions, global, arrière-plan et logout.
- Analyse finale : aucune erreur/avertissement ; information de style préexistante operations_connection_test.dart:34.
- Build Web standard initial 66,5 s ; build standard final après ajustement du seul libellé de suspension 125,4 s. QA isolé 110,8 s ; police Cupertino manquante, avertissement préexistant. Build initial sous charge interrompu puis relancé séquentiellement ; aucun succès inventé pour cette interruption.
- Lint TypeScript et node --check scripts/verify-flutter-admin.cjs réussis. Modules serveur inchangés, nouvelle suite backend globale non exécutée ; résultats A5.1 historiques 259 réussis/5 ignorés.
- Premier --realtime échoué avant test sur PostgreSQL 5434 indisponible. Reprise sans compilation concurrente réussie : node scripts/verify-flutter-admin.cjs --realtime, test_live/admin_realtime_test.dart 1/1. API, IAM, PostgreSQL, Redis et Socket.IO réels avec fixture jetable et token MFA normal ; adaptateur dart:io de recette pour le même coordinateur Dart. Abonnement positif, coupure du transport, reconnexion et relecture, polling lorsque le transport n’est plus ouvert, pause et logout. Ce test ne remplace pas celui du transport natif Web.

## Navigateur Web

Build isolé sur localhost:8080, Core API loopback 61645, --browser-a5 monte explicitement attachRealtime. Chef de test avec password + TOTP normal, HTTP 200. Dashboard et bandeau « Temps réel connecté · contrôle périodique actif ». Commande event du lanceur publie seulement une invalidation synthétique au destinataire QA, pas une commande métier : dernier GET de 22:06:06 à 22:06:36 (heure locale), avant le cycle de 60 s. Ce délai entre relevés n’est pas une mesure de transport.

Switch désactivé : arrêt de la connexion ; switch réactivé : capture finale avec temps réel connecté. Le relevé DOM immédiatement précédent la capture montrait encore le secours ; la capture, rendue ensuite, confirme le retour connecté. La relecture après reconnexion est prouvée par les tests Dart/Socket.IO réels ; aucune mesure de convergence longue en navigateur déduite d’une image seule. Déconnexion : écran de login revenu. Aucun paiement, preuve documentaire ou GPS traité.

![Client Web connecté après reprise](screenshots/admin-a5-realtime-2026-10-19.jpg)

## Nettoyage et limites

Lanceurs terminés, bases miadounou_flutter_test_219871c97f454e0ea00fd17902374afd et miadounou_flutter_test_42c72a3d6cc94b2989f41ba0ef502308 supprimées ; vérification indépendante zéro restante. Aucun stockage S3/bucket utilisé. Sockets/Redis fermés par le lanceur, serveur statique arrêté, seul onglet de recette fermé ; onglets existants conservés. Build standard sans port QA 61645 confirmé.

Transport WebSocket seul, pas de long-polling Socket.IO ; REST est le repli. Vue toutes cuisines volontairement REST. Réception d’événements non garantie durablement, d’où relecture et polling. Matrice prolongée multi-utilisateurs/multi-cuisines, cycle de vie navigateur sur appareils variés, charge, reverse proxy/TLS déployés et reprise après arrêt physique restent ouverts pour la recette globale A5/A11. L’indisponibilité PostgreSQL locale observée n’a pas été masquée ; pas de modification d’infrastructure ni protection désactivée. A4.3c reste explicitement différé.
