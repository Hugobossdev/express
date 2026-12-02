# Compte client Express : corrections ciblées — design

Date : 2026-12-02. Périmètre : CLIENT (`express/`). Aucun changement backend.

## Intention

Rendre fiables et honnêtes la connexion, l'inscription, le profil et la sécurité du compte, avec uniquement ce que l'API réelle permet. L'audit (notes de session `express-compte-audit.md`) montre une base solide : on corrige les écarts, on ne refait pas l'espace compte (déjà restructuré le 25/11).

## Approches

- **A, retenue par le propriétaire (« Fix 1–2, then A »)** : corrections ciblées dans les écrans existants, plus un écran « Appareils connectés » branché sur `GET /me/sessions` et `DELETE /me/sessions/:id`, qui existent déjà côté backend.
- B, écartée : refonte complète de l'espace compte. Trop de risque de régression pour un écran déjà sain.
- C, écartée pour l'instant : avatar et changement de contact côté backend. Cela change les contrats ; il faut une demande explicite.

## Décisions

1. Déconnexion : l'appareil push est supprimé avec le jeton d'accès encore valide (attente plafonnée à 5 s), puis la session serveur est révoquée. *(fait)*
2. Inscription abandonnée : au lancement, un compte connecté sans nom reprend sur `/inscription` (`SessionController.launchLocation`). *(fait)*
3. Profil : nom validé comme à l'inscription (2 à 100 caractères). Téléphone et e-mail affichés en lecture seule, comme des informations et non comme des champs, seulement s'ils existent, avec la note « pour changer de contact, écris à l'assistance ». `updateProfile` n'accepte plus que le nom : l'API n'en enregistre pas plus.
4. Notifications : suppression de l'interrupteur SMS local (le backend annonce `sms: false`) et des champs morts `notifSms`, `notifEmail`, `setNotificationPrefs`.
5. OTP : le délai d'expiration renvoyé par le serveur (`expiresIn`) est conservé et affiché en compte à rebours. Une fois expiré, « Vérifier » est désactivé et l'écran invite à renvoyer un code. Les règles serveur (5 essais, 3 demandes par 15 min) ne changent pas.
6. Appareils connectés : liste des sessions actives (date de connexion et dernière activité, badge « Cet appareil »). « Déconnecter » révoque une autre session puis recharge la liste ; sur la session courante, l'action passe par la déconnexion normale. États : chargement, erreur avec « Réessayer », liste. Accès depuis « Confidentialité et sécurité ». Route protégée.

## Hors périmètre (besoins backend à valider)

- Avatar : champ `avatarFileId` sur User, `PATCH /me { avatarFileId }` après `client/files`, et une URL signée en lecture.
- Changement de téléphone ou d'e-mail : `POST /me/contact/otp/request` et `/verify`, OTP sur le nouveau contact, unicité et audit.
- Langue anglaise : le backend accepte `en`, mais l'app est volontairement en français seul.

## Laissé au développeur

Libellés exacts, placement fin dans les écrans existants, réutilisation des widgets partagés (`AppCard`, `AppStateMessage`, `AppMenuTile`, `confirmDialog`).
