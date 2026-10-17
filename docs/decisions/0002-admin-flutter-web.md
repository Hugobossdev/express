# ADR 0002 — Admin officiel Flutter Web et Core API NestJS

Date : 2026-10-17. Statut : adopté par demande explicite du propriétaire.

Miadounou Admin utilise Flutter Web/Dart dans `admin/`, comme les applications Flutter Express et Dely. Les trois interfaces utilisent Miadounou Core API NestJS/TypeScript et la même source de vérité PostgreSQL/PostGIS. Flutter Web peut être ouvert dans Dreamflow avec `APP_SCOPE=ADMIN`.

Cette décision remplace ADR 0001. Le dossier `admin-web/` Next.js et son BFF sont supprimés. Le code source retiré est archivé localement avant suppression ; les contrats OpenAPI et les modules NestJS restent conservés. Les imports TypeScript générés ne constituent pas une dépendance d'exécution de Flutter.

Le client Flutter réutilise AdminApiClient : connexion réelle mot de passe/TOTP, access/refresh conservés uniquement en mémoire, renouvellement coordonné et invalidation au logout ; pas de secret serveur, mot de passe ou jeton persisté dans le stockage Web. Un rechargement complet exige une nouvelle connexion. Les sessions et droits sont contrôlés par NestJS ; aucun transfert implicite de la sécurité cookie du BFF supprimé n'est affirmé.

API_BASE_URL est configurable à la compilation. En staging/production, utiliser HTTPS et une origine Admin explicitement autorisée via CORS_ALLOWED_ORIGINS. La permission et le périmètre cuisine sont revérifiés côté serveur pour toute action. Les réponses d'anciens contextes ne doivent pas réapparaître après un changement de cuisine ou de session.

Les modules déjà raccordés sont conservés ; les modules supplémentaires consomment les endpoints existants et leurs permissions. Les fonctions sans API restent indisponibles, sans données fictives en session réelle. Les limites backend recensées dans l'audit du 17 octobre restent applicables, dont KDS détaillé, paiements effectifs livreurs et suppression effective des comptes.

La CI Admin vérifie Flutter analyze, les tests et le build Web. Les tests backend et exports OpenAPI restent sous la responsabilité du Core API. Cette décision de stack ne constitue pas une validation de production.
