# A4.3c — Recette auditeur Web et limiteur local — 19 octobre 2026

Périmètre : Admin Flutter Web et authentification du Core API partagé. Environnements locaux jetables ; aucun compte réel, aucun paiement ni téléversement dans cette reprise.

## Diagnostic et correction

La première connexion auditeur de cette reprise a réussi avec le délai historique de 3 secondes : la panne antérieure n’était pas permanente. Le test réel Redis reproduit ensuite le mécanisme observé : après une pause de boucle événementielle locale de 3,2 secondes, un EVAL dépasse le délai de 3 secondes et retourne 503 alors que la connexion Redis reste ready. Le compteur Redis vaut déjà 1 : répéter automatiquement ce script serait incorrect. Ce mécanisme est compatible avec les échecs précédents ; faute de mesure historique, leur cause exacte n’est pas prouvée.

IDENTITY_REDIS_COMMAND_TIMEOUT_MS est maintenant une configuration validée entre 100 et 10000 ms, défaut inchangé de 3000 ms. Le lanceur --browser-a4/--browser-a3 fixe 10000 ms uniquement dans son processus local, après contrôles de cibles loopback et base jetable. Aucun .env réel modifié, aucun déploiement. À 10 secondes, le même blocage contrôlé de 3,2 secondes passe. Pas de nouvelle tentative EVAL ; quotas et anti-rejeu TOTP conservés. Pannes refusées en 503. Diagnostic du lanceur limité à durée, type, code et booléen commandTimeout ; pas de clé, corps, identifiant ou message brut.

## Recette Web réellement exécutée

Deux environnements successifs : accès auditeur réussi avant puis après recompilation du correctif. Sur le backend corrigé : connexion mot de passe + TOTP normal HTTP 200, dashboard chargé, Finances → Flux et rapprochement, onglet Règlements livreurs, liste et détail, puis actualisation du détail réussie. Profil ADMIN/auditeur : message explicite de consultation seule ; aucune commande de validation ni de consultation du justificatif. Les tests IAM backend vérifient les refus côté serveur ; l’absence de bouton n’est pas l’unique protection.

Détail affiché : montant 1200 FCFA demandé, gains 4000, réservé 1200, payé 0, disponible 2800. Lecture PostgreSQL indépendante après consultation : règlement 87c43807-4092-41a7-bcf5-a29b838ebd48 REQUESTED/version 0, proofFileId null, zéro audit financier et zéro reçu, seule écriture DRIVER_EARNING 4000. Aucune mutation financière déclenchée.

![Consultation auditeur vérifiée](screenshots/admin-a4-auditeur-verified-2026-10-19.jpg)

## Vérifications

- npm test : 260 cas, 255 réussis, 5 ignorés, aucun échec ; comprend la validation de configuration et les protections IAM/identité.
- npm run lint : réussi ; npm run build : réussi.
- TEST_IDENTITY_REDIS=true node --test test/live/identity-limiter.test.cjs : 1/1, exécuté explicitement contre Redis local /15 ; clés synthétiques aléatoires avec expiration, aucun FLUSH. Pause contrôlée : défaut 3 s → 503/ready/un seul EVAL/compteur 1 ; QA 10 s → succès, deuxième demande 429, même TOTP refusé, erreur d’adaptateur simulée → 503. L’outage simulé n’est pas présenté comme une panne réelle du serveur Redis.
- node --test test/identity/redis-timeout-config.test.cjs : 1/1 ; valeurs invalides et défaut vérifiés. Syntaxe du lanceur réussie.
- Aucun Dart modifié : build QA isolé et 133 tests Admin de la reprise précédente réutilisés, pas annoncés comme rejoués aujourd’hui. Build standard inchangé ; port QA absent vérifié à la clôture.

## État et limites

La réserve de consultation auditeur Web est levée. A4.3c global reste partiel : dépôt, finalisation, lecture privée et confirmation Web restent ouverts après le refus antérieur du contrôle navigateur ; aucun nouvel essai d’envoi dans cette reprise. Pas de promesse de stabilité en charge/production, pas de migration ni de transfert réel. La borne de 10 s évite le cas local reproduit ; elle ne rend pas Redis disponible en toute circonstance.

Clôture vérifiée : déconnexion auditeur revenue à l’écran de connexion, onglet fermé, serveur statique arrêté. Trois environnements créés dans cette reprise (dont un arrêté immédiatement à fermeture de stdin) terminés avec sortie 0 et nettoyage du lanceur ; inventaire indépendant : zéro de leurs trois bases et zéro de leurs trois buckets restants. Clés de test Redis aléatoires expirantes, aucun FLUSH. Build standard inchangé et port QA 61645 absent.

