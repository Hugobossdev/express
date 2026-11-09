# Admin Flutter Web — raccordement et retrait de Next.js

Date : 2026-10-17. Périmètre : ADMIN / Core API / documentation / CI.

## Décision et architecture

`admin/` est l'interface officielle Flutter Web/Dart. `admin-web/` est supprimé à la demande du propriétaire. Une archive locale privée de 65 fichiers source a été vérifiée avant suppression, dans `.local-backups/`, hors Git. Les dépendances et caches Next.js ne sont pas archivés. ADR 0002 remplace ADR 0001 ; les documents et plans Next.js conservés sont explicitement historiques.

Le backend reste NestJS : aucun service de prix, paiement, stock, autorisation ou dispatch n'est déplacé dans Flutter. Aucune table, migration, route ou machine à états serveur n'est modifiée par ce lot.

## Raccordements

| Interface Flutter | Core API utilisé | Couverture du lot |
| --- | --- | --- |
| Connexion | `/admin/auth/login`, `/me`, `/admin/capabilities`, `/admin/kitchens` | MFA réelle, permissions et périmètre cuisine ; les profils sans dashboard ne sont plus bloqués à la connexion |
| Dashboard, commandes, KDS, catalogue, stock, recettes, finances, notifications | Endpoints existants | Connexions antérieures conservées, tests de non-régression |
| Food Builder | `/admin/catalog/products`, `/:id/configuration`, `/:id/preview` | Groupes/options, min/max, disponibilités, incompatibilités, allergènes, prix/préparation ; version/motif/clé à l'écriture, prévisualisation par le moteur commerce serveur |
| Cuisines et achats | `/admin/kitchens`, `/admin/suppliers`, `/admin/purchase-orders` | Lecture, création/édition fournisseurs et réception complète d'achat ; pas de création d'achat ni de cuisine proposée par cette interface |
| Dispatch | `/admin/dispatch/jobs`, détails et registre `/admin/mutation-intents` | Lecture, offres, attribution, transfert motivé ; reprise des écritures sensibles avec la même clé persistée côté serveur |
| Livreurs | `/admin/drivers`, `/:id`, `/:id/approve`, `/:id/reject` | Dossiers/historique et décisions motivées sur dossiers soumis ; consultation des justificatifs privés et carte non portées ici |
| Clients | `/admin/customers` | CRM en lecture avec statistiques serveur |
| Marketing | `/admin/coupons`, `/admin/campaigns` | Création/édition coupons/brouillons et archivage ; pas de lancement de campagne simulé |
| Personnel | `/admin/staff` | Création et édition rôle/profil/cuisine/activation sous contrôle IAM serveur ; MFA à provisionner selon les procédures Core API |
| Rapports et audit | `/admin/analytics`, `/admin/audit-logs` | Statistiques et journal serveur ; période par défaut, pas d'export simulé |
| Assistance | `/admin/support/tickets`, `/support/tickets/:id/messages`, `/:id/status`, `/admin/support/tickets/:id/account-review` | Conversations, statuts et étapes autorisées de revue ; aucune suppression effective de compte |

Les listes métiers utilisent leur pagination réelle : page/hasMore, offset avec ligne sentinelle, ou curseur pour les messages. Les choix de formulaire suivent toutes les pages du référentiel. Le droit à un module ne remplace pas la vérification serveur de chaque ressource. Le contrat actuel réserve le référentiel global des livreurs à ADMIN : les actions demandant ce choix sont masquées si cet accès est absent.

## Sessions et réseau

- AdminApiClient conserve access/refresh uniquement en mémoire et coordonne le renouvellement. Une nouvelle connexion est requise après rechargement complet ; aucun stockage Web de jetons ou mot de passe n'est ajouté.
- Permissions chargées depuis le serveur, refus et erreurs réseau affichés, aucun fallback vers le store démo en session réelle.
- Cuisine et génération de chargement contrôlées ; les réponses d'une ancienne sélection ne doivent pas remplacer les nouvelles. Les écritures de dispatch/réception utilisent le registre de reprise ; après un résultat incertain sur une autre écriture, l'opérateur est invité à relire avant toute nouvelle action.
- Synchronisation REST existante conservée ; aucune connexion WebSocket nouvelle n'est revendiquée.
- API_BASE_URL est configurable à la compilation. En déploiement, HTTPS et CORS_ALLOWED_ORIGINS explicite. Le script `admin/scripts/start-admin.ps1` valide l'URL et lance Flutter ou un build.

## Vérifications

- Vérification directe réussie : `node backend/scripts/verify-flutter-admin.cjs` depuis le dossier backend (commande effective `node scripts/verify-flutter-admin.cjs`). MFA et préflight CORS réels, serveur NestJS/HTTP, PostgreSQL et Redis locaux ; client Dart réel, toutes les listes opérationnelles et une création/lecture fournisseur. Un test Flutter réussi ; base aléatoire dédiée migrée puis supprimée. Aucun paiement ou compte de développement utilisé.
- Analyse Flutter finale : 0 erreur et 0 avertissement, 1 information de style non bloquante dans un test. Suite complète : 83 tests réussis ; après la correction finale de session, 6 tests ciblés réussis dont 1 nouveau (84 tests distincts au total). Build Web final réussi après cette correction ; avertissement de police Cupertino préexistant, non bloquant.
- Une première suite a donné 81 réussites et un échec : le test ancien exigeait le blocage de Dispatch. Ce scénario est actualisé pour exiger les données serveur sans données démo, puis rejoué dans la suite finale.

Non vérifiés ici : navigateur avec compte réel du propriétaire, prestataires de paiement/remboursement/FCM/Mapbox, staging et production, charge, sauvegarde/restauration. Les limites backend recensées dans ADMIN_BACKEND_AUDIT_2026-10-17.md restent applicables.

La CI Admin utilise Flutter analyze/test/build. Les contrôles backend existants restent en place. Les contrats communs et les autres applications sont conservés ; cette migration ne signifie pas qu'il existe une parité fonctionnelle exhaustive avec tous les écrans historiques Next.js.

- Backend vérifié pour aligner son export sur le code existant : npm test, 230 tests dont 225 réussis et 5 PostgreSQL optionnels ignorés ; npm run lint réussi. Le catalogue, le stockage/intercepteur et leurs tests sont synchronisés avec le code déjà présent dans le projet. OpenAPI et core.d.ts régénérés avec openapi-typescript 7.13.0 déjà adopté.
- Correction de l’export initial : les dix migrations SQL Prisma existantes sont désormais incluses ; les dumps SQL et sauvegardes restent exclus. Aucune migration nouvelle ni modification du schéma n’a été créée par ce lot.
