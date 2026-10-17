# ADR 0001 — transition Admin Flutter vers Next.js

Date : 2026-10-16. Statut : **remplacé le 17 octobre 2026 par [ADR 0002](0002-admin-flutter-web.md)**, sur demande explicite du propriétaire. Ce document conserve l'historique technique ; ses choix Next.js/BFF ne sont plus la cible du projet et le dossier `admin-web/` est retiré.

## Décision

`admin/` conserve le prototype Flutter Web avec les parcours L01–L06. `admin-web/` porte le socle de la cible de production Next.js/TypeScript. Le backend NestJS et PostgreSQL restent la source unique des règles métier ; aucune migration massive d'arborescence ni duplication du moteur commerce/production/dispatch. Les portages complets de modules sont contrôlés par scénarios de parité dans L15 ; L07 ne prétend pas remplacer tous les écrans Flutter.

Le socle raccorde la connexion mot de passe + TOTP existante, le dashboard, les cuisines autorisées, la liste/recherche/pagination des commandes et la gestion auditée des profils sur les membres existants. Les autres modules sont explicitement non raccordés dans cette interface et leurs actions sont désactivées. Les rôles Core API ADMIN/STAFF sont conservés ; les profils métier sont un complément restrictif, pas de nouveaux rôles JWT.

## Sessions et sécurité

Le BFF appelle Core API côté serveur. Le navigateur reçoit un identifiant aléatoire opaque, cookie HttpOnly, SameSite=Strict, Secure et préfixe __Host en production, nom de cookie propre à chaque session pour qu’une réponse tardive de logout ne supprime pas le cookie d’une nouvelle connexion, durée maximale huit heures et limitée à l'expiration de session Core. Les jetons access/refresh et le secret CSRF restent dans une entrée Redis chiffrée AES-256-GCM avec une clé serveur de 32 octets, partagée entre instances BFF et absente du code/client. Une rotation de cette clé exige de nouvelles connexions. Redis est ici un stockage éphémère de session, jamais une source de vérité métier.

Le renouvellement coordonné par verrou Redis et remplacement atomique compare l'ancien jeton et l'entrée chiffrée ; une suppression pendant un refresh ne peut ressusciter la session. Le verrou a une durée supérieure au délai de l'appel Core ; un résultat incertain du refresh termine la session pour éviter la réutilisation d'un secret potentiellement tourné. Les mutations vérifient Origin et un secret CSRF constant-time avant tout appel ; le proxy ne propose qu'une liste autorisée de lectures et la modification de membre existante. La déconnexion quitte immédiatement l'UI, supprime la session serveur avant révocation distante et efface le cookie même si cette révocation échoue. Aucune action métier via GET. Aucun jeton dans les props client, localStorage ou sessionStorage.

## Contrats et présentation

Les schémas de réponse utilisés par ce socle sont décrits dans Core API via Swagger. `backend/scripts/export-openapi.cjs` exporte la source dans `packages/api-contracts/core.openapi.json` sans connexion DB ; openapi-typescript génère `core.d.ts`. Les projections typées documentent les champs existants consommés, sans supprimer les champs métier supplémentaires des réponses serveur. Les tokens visuels communs sont dans `packages/design-tokens/admin.css`, thème clair et format XOF entier centralisé. Pas de fonte distante obligatoire à la compilation.

Next.js 16.4.2 et React 19.3.1 sont fixés avec lockfile ; Node 22 retenu en CI. Versions/licences vérifiées sur npm ; Next.js couvre le correctif 16.4.1 du 14 octobre : [avis officiel](https://nextjs.org/blog/nextjs-security-update-october-14-2026), [installation officielle](https://nextjs.org/docs/app/getting-started/installation). ioredis MIT, openapi-typescript MIT, Playwright Apache-2.0. Aucune dépendance frontend n'impose de modifier Express/Dely.

## Validation et limites

Les tests métier backend, tests de session BFF, coordination Redis, tests navigateur avec un Core HTTP explicitement simulé et les builds seront rapportés dans PROJECT_STATE.md avec leurs résultats réels. La CI vérifie les migrations sur PostgreSQL, les contrats générés, TypeScript, lint, tests, build Next et le prototype Flutter. La recette d'un vrai compte avec MFA, les prestataires, le déploiement TLS et la parité complète ne sont pas acquis par la création de ce socle.

Validation finale : 17 octobre 2026. ESLint 10 avec règles Next, TypeScript et React Hooks compatibles remplace la configuration qui tirait des plugins limités à ESLint 9. Les sessions de test ont un espace de clés Redis distinct et des clés éphémères. Le détail des tests effectivement exécutés, du build et de la migration figure dans PROJECT_STATE.md.
