# MIADOUNOU EXPRESS — RÈGLE MAÎTRESSE IA

> **Version 1.1 — 2026-10-17 | Portée : projet entier (frontend + backend + infrastructure).**
> Ce document est la référence commune pour tout agent IA intervenant sur le projet (Codex, Dreamflow, assistants de code). Il décrit les décisions retenues et la méthode pour éviter les incohérences. Toute demande explicite plus récente du propriétaire du projet peut faire évoluer ces règles : documenter alors la modification.

## 0. RÈGLE NON NÉGOCIABLE

**MIADOUNOU EXPRESS est UN SEUL écosystème FoodTech composé de TROIS applications métier utilisant UN backend central et une source de vérité commune.** Ne jamais reconstruire le projet comme trois plateformes indépendantes. Ne pas changer son nom, son périmètre ou son architecture sans demande explicite.

**Identité officielle :**
- **Miadounou Express** : application **clients**, anciennement appelée « FastFood » dans certains documents.
- **Miadounou Dely** : application **livreurs**.
- **Miadounou Admin** : application **administration / cuisine / logistique / finance**.
- **Miadounou Core API** : backend mutualisé, source des règles métier.

**Promesse produit :** permettre au client de composer un repas, vérifier sa faisabilité, le commander, le payer, suivre sa préparation et sa livraison ; permettre au livreur d'accomplir sa mission ; permettre à l'administration de piloter toutes les opérations.

## 1. AVANT TOUTE INTERVENTION — NE PAS SE PERDRE

1. Identifier le **périmètre** demandé : `CLIENT`, `DELY`, `ADMIN`, `BACKEND`, `INFRA`, ou `TRANSVERSE`.
2. Lire **ce document**, puis les documents disponibles dans `docs/`, notamment `docs/PROJECT_STATE.md`, les spécifications, les contrats API et le code existant concerné.
3. Réutiliser les conventions et abstractions déjà en place ; **ne pas recréer** un service, modèle, widget ou endpoint existant sous un autre nom.
4. Décrire brièvement le résultat visé, les dépendances, les fichiers concernés et les tests avant une modification importante.
5. Réaliser **une tranche verticale vérifiable** à la fois. Ne pas tenter de générer simultanément les trois applications, le backend et toutes les fonctionnalités.
6. Après chaque lot, mettre à jour `docs/PROJECT_STATE.md` : fait, testé, non fait, blocages, prochaine étape et éventuelles décisions.
7. Si une information manque, consulter d'abord le projet. Ne pas inventer un état d'avancement, une API existante, une fonctionnalité terminée ou un test exécuté.
8. En cas de conflit avec le code réel ou une demande récente, **signaler le conflit** et proposer le changement minimal compatible ; ne jamais écraser silencieusement les fonctionnalités en place.

### Hiérarchie des références projet

1. Demande explicite actuelle du propriétaire et décisions validées ensuite.
2. Règles du présent `AGENTS.md` (si elles n'ont pas été remplacées explicitement).
3. Contrats API et migrations effectivement adoptés par le projet.
4. Spécifications fonctionnelles et ADR/documentation du projet.
5. Code existant testé et comportement actuellement déployé.
6. Propositions nouvelles de l'agent (non validées).

Les exigences supérieures de sécurité et les instructions de l'outil utilisé restent applicables.

## 2. PÉRIMÈTRE IMMUABLE DES 3 APPLICATIONS

### A. MIADOUNOU EXPRESS — CLIENTS

Plateformes cibles : **Flutter/Dart Android et iOS**.

Modules : onboarding, connexion/OTP, profil, adresses GPS + repère local, accueil, catégories, recherche, fiches produits, favoris, **Food Builder**, **Cake Builder**, panier, checkout, paiement, promotions, commandes, historique, suivi de préparation et livraison, assistance, évaluations, fidélité.

**Food Builder** : bases, protéines, accompagnements, sauces, quantités, exclusions, suppléments, règles min/max, dépendances, incompatibilités, allergènes et prix. Le prix côté client n'est qu'indicatif ; **le backend valide et recalcule** la configuration, le stock et le prix.

**Cake Builder** : taille, forme, parfum, décoration, message, image de référence, date, capacité de production et devis si nécessaire.

Priorité MVP : catalogue → personnalisation → panier → paiement → commande → suivi. Fonctions IA, groupes, abonnements et rendus 3D appartiennent aux phases avancées sauf demande contraire.

### B. MIADOUNOU DELY — LIVREURS

Plateformes cibles : **Flutter/Dart Android et iOS**.

Modules : inscription/contrôle de documents, véhicule, disponibilité, offres de missions, acceptation, navigation, arrivée cuisine, QR/retrait, trajet client, confirmation OTP/preuve, incidents, historique, gains, règlements, profil, support.

**Règles impératives** :
- Une mission ne peut être définitivement attribuée qu'à **un livreur actif** à la fois ; empêcher les doubles acceptations par transaction atomique.
- Le livreur ne peut pas confirmer « livrée » sans retrait et procédure de remise valide.
- Les gains sont liés aux missions réellement clôturées, avec écritures traçables ; ne pas confondre estimations, dus et payés.
- L'accès à la localisation dépend du consentement, des permissions et d'une mission/activité autorisée ; ne pas collecter le GPS en permanence par défaut.

### C. MIADOUNOU ADMIN — EXPLOITATION

**Interface officielle : Flutter Web + Dart (Web responsive), dans `admin/`.**
**Décision du propriétaire du 17 octobre 2026 :** Flutter Web remplace la cible Next.js. Dreamflow utilise ce même projet Flutter avec `APP_SCOPE=ADMIN`. `admin-web/` est supprimé ; ne pas le recréer ni introduire un BFF Next.js sans nouvelle demande explicite.
**Backend : Miadounou Core API NestJS + TypeScript**, mutualisé avec Express et Dely. Authentification, permissions, prix, stocks, paiements et transitions métier restent validés côté serveur. Le choix Flutter Web ne signifie pas que toutes les fonctionnalités sont terminées ou prêtes pour la production.

Modules : dashboard, commandes, **KDS (Kitchen Display System)**, catalogues, recettes, personnalisation, stocks, fournisseurs, cuisines, dispatch, flotte, géolocalisation autorisée, paiements, remboursements, finances, clients/CRM, fidélité, campagnes, service client, personnel, rôles, rapports, audit.

Le KDS gère les étapes et postes de production ; une commande est « prête » seulement quand tous ses éléments requis sont prêts et contrôlés. L'Admin ne doit pas devenir une application de commande client déguisée.

**Rôles possibles :** super admin, direction, chef, préparateur, stock, achats, dispatcher, finances, marketing, support, auditeur. Appliquer permissions granulaires côté backend et périmètre par cuisine si applicable.

## 3. ARCHITECTURE TECHNIQUE DE RÉFÉRENCE

- **Backend : NestJS + TypeScript**, monolithe modulaire en premier lieu (pas de microservices imposés prématurément).
- **API : REST, versionnée `/api/v1/`, OpenAPI**, contrôleurs client/driver/admin distincts, services métier mutualisés.
- **Temps réel : WebSockets authentifiés** pour statuts, KDS, affectations et tracking.
- **Données : PostgreSQL + PostGIS**, migrations versionnées, contraintes d'intégrité, index utiles.
- **Accès DB :** ORM retenu dans le projet (Prisma recommandé à la conception ; conserver l'ORM déjà choisi si fonctionnel), SQL ciblé pour PostGIS ou cas complexes.
- **Redis :** cache / coordination éphémère ; **BullMQ** pour tâches différées. Redis n'est jamais la source de vérité des commandes ou paiements.
- **Objets :** stockage S3 compatible pour images et justificatifs, avec droits et URL temporaires.
- **Mobile push :** Firebase Cloud Messaging.
- **Paiements :** adaptateurs pour fournisseurs réellement disponibles au pays de lancement ; confirmations serveur/webhooks authentifiés et idempotents.
- **Infrastructure :** Docker, CI/CD GitHub Actions, logs structurés, monitoring, alertes et sauvegardes vérifiées.
- **Devise de référence : XOF / FCFA**, montants en entiers (pas de flottants monétaires). Locale principale : français. La ville/pays de lancement et les tarifs restent **configurables**, pas codés en dur.

### Structure logique conseillée

```text
miadounou-express/
  AGENTS.md
  apps/
    miadounou-express/     # Flutter client
    miadounou-dely/        # Flutter livreur
    miadounou-admin/       # Flutter Web Admin officiel (dossier existant : admin/)
  backend/
    src/modules/
      auth/ users/ iam/ customers/ catalog/ recipes/
      customization/ pricing/ cart/ orders/ payments/
      kitchens/ production/ inventory/ suppliers/
      dispatch/ delivery/ tracking/ notifications/
      promotions/ loyalty/ support/ finance/ analytics/ audit/
  packages/
    api-contracts/ design-tokens/ shared-types/
  infrastructure/
    docker/ ci/ monitoring/
  docs/
    PROJECT_STATE.md
    architecture/ api/ product/ decisions/ testing/
```

**Ne pas forcer cette arborescence si un dépôt existe déjà** : adapter avec une migration ciblée, documentée et testée.

**Dreamflow :** travailler dans **un projet distinct pour chaque app Flutter** ; appliquer cette règle commune aux trois projets, en précisant `APP_SCOPE`. Le backend n'est pas généré comme une simulation secrète dans les interfaces Dreamflow.

## 4. SOURCE DE VÉRITÉ ET FLUX D'UNE COMMANDE

La même commande doit rester cohérente dans Express, Admin et Dely.

1. Client compose un panier. Le backend vérifie prix, contraintes, stock, zone, cuisine et délai.
2. Le backend crée la commande et la tentative de paiement. Ne pas démarrer une production payante avant confirmation du moyen de paiement applicable ou politique explicite de paiement à la livraison.
3. Le paiement est confirmé **côté serveur** par prestataire et contrôles anti-doublons.
4. La cuisine reçoit la commande dans le KDS ; elle suit les postes et étapes de production.
5. Le dispatch sélectionne un coursier éligible en fonction de la préparation, du trajet, de sa capacité et de sa disponibilité.
6. Dely confirme le retrait du bon colis (QR ou procédure sécurisée), puis la remise au client (OTP/preuve).
7. Express voit les états autorisés ; Admin supervise toutes les étapes ; les finances enregistrent paiements, remboursements, coûts et rémunérations.

### Ne jamais fusionner ces 4 machines à états

- **Commande :** existence, confirmation, annulation, complétion métier.
- **Paiement :** en attente, confirmé, échoué, remboursé/partiellement remboursé.
- **Production :** en file, en préparation, prête, remise au coursier.
- **Livraison :** non attribuée, proposée, attribuée, retrait, en trajet, livrée, en échec.

Les libellés exacts et transitions sont définis par les contrats API réellement adoptés ; **ne pas introduire des enums concurrents**. Tout changement de statut doit être autorisé, validé et enregistré.

### Invariants métier

- **Prix et disponibilité calculés par le serveur** ; ne jamais croire des montants envoyés par le frontend.
- **Snapshot de chaque article commandé** : recette/options/quantités/prix commandés restent consultables après modification du catalogue.
- **Stock et réservation cohérents** dans une transaction ou stratégie équivalente, sans survente ; annulations et pertes gérées distinctement.
- **Paiements, remboursements, création commande et dispatch idempotents** ; utiliser clés d'idempotence et identifiants uniques.
- **Événements fiables** : si émission après commit, préférer transaction outbox ou un mécanisme garantissant la reprise ; ne pas envoyer un statut fantôme.
- **Audit obligatoire** des interventions sensibles : remboursement, changement de prix, annulation administrative, validation livreur, rôle, ajustement financier.
- **Prix en XOF entiers**, calculs cohérents et explicites pour remises, frais, taxes éventuelles et totaux.
- **Allergènes :** information facultative (décision du propriétaire du 24/11/2026). Afficher les allergènes déclarés ; n'afficher aucune mention quand rien n'est déclaré ; ne jamais écrire « sans allergène » ni garantir l'absence de contamination croisée.
- **GPS :** visible uniquement aux personnes autorisées, limité à la finalité opérationnelle et soumis à une politique de rétention.
- **Chaque transaction financière suit un registre d'écritures** ; ne pas confondre chiffre d'affaires, encaissé, remboursé, gains coursier et marge.

## 5. API, ÉVÉNEMENTS ET CONTRATS

- Préfixes recommandés : `/api/v1/auth`, `/api/v1/public`, `/api/v1/client`, `/api/v1/driver`, `/api/v1/admin`, `/api/v1/webhooks`.
- Un endpoint n'expose jamais les données privées d'un autre client/livreur sans droit explicite.
- Valider et normaliser tous les DTO entrants ; réponses, codes HTTP, pagination, filtres et erreurs cohérents.
- Générer/maintenir OpenAPI et types clients depuis une source contractuelle unique ; **ne pas écrire trois contrats contradictoires**.
- Événements temps réel nommés et versionnés, par exemple `order.updated`, `kitchen.order.ready`, `delivery.assigned`, `delivery.location.updated`, `payment.confirmed` si ces noms correspondent au contrat adopté.
- Prévoir authentification WebSocket, autorisation d'abonnement aux rooms, reconnexion, rattrapage d'état et limitation des mises à jour GPS.
- Ne pas afficher des données simulées comme des événements ou paiements réels.

## 6. DESIGN SYSTEM ET UX — COHÉRENCE DES 3 APPS

**Style commun : clair, lumineux, propre, professionnel, premium**, jamais un thème sombre par défaut.

**Palette « Design 02 orange clair », décision du propriétaire du 27 novembre 2026** (remplace l'ancien corail `#F45D3B`) :
- Orange principal : `#F45116` (remplissages, icônes, marque ; jamais sous du petit texte blanc) ; orange profond : `#D93D12` (dégradés sous texte blanc large).
- Encre d'action : `#B8360F` (texte, liens, boutons pleins et états actifs : 5,9:1 avec le blanc, 5,5:1 sur crème).
- Fond client : `#FFF7F2` (crème chaude) ; fond Admin : `#F7F8FA`.
- Surface : `#FFFEFC` (blanc cassé) ; surface secondaire : `#FFE5D8` (pêche pâle).
- Texte principal : `#24211F` ; secondaire : `#705D55`.
- Succès : `#16865D` ; avertissement : `#EAA238` ; erreur : `#D94A55`.

**Palette « orange vif » de l'app client, décision du propriétaire du 3 décembre 2026** (Express uniquement ; Dely et Admin gardent la palette Design 02 ci-dessus tant qu'ils ne sont pas refaits) :
- Orange principal `#FF6500` (remplissages, logo, disque panier, progression) ; orange lumineux `#FF8A00` (dégradés) ; orange profond `#E94B00` (boutons pleins à libellé blanc gras, petites icônes porteuses de sens).
- Encre orange `#B83A00` : petit texte d'action, liens, libellé de l'onglet actif (5,3:1 sur crème). Les états sélectionnés (puces à libellé gras, cases, radios, interrupteurs, bordures de choix, icône de l'onglet actif sur pastille pêche) passent en orange profond `#E94B00`.
- Fond crème `#FFF3EA` ; cartes blanches `#FFFFFF` ; pêche `#FFE7D6` ; texte `#202020` ; bordures `#F2DED3`.
- Gris du brief `#817B79` réservé aux icônes et décors (3,8:1 sur crème) ; texte secondaire `#6B6563` (même teinte, 5,3:1).
- Source unique : `express/lib/theme.dart` (`AppColors`) ; détail dans `DESIGN.md`.
- Typographie : Inter ou Manrope ; espacement, rayons, boutons, badges et iconographie mutualisés autant que possible.

**Express** : identité culinaire riche et navigation client simple. **Dely** : actions terrain lisibles, gros contrôles et statuts évidents. **Admin** : dashboard SaaS dense mais lisible, tableaux, filtres, sidebar et KDS sur tablette.

Toutes les interfaces doivent gérer les états de chargement, vide, erreur, permission refusée et réseau faible. Les boutons doivent produire une action réelle ou clairement indiquée comme démonstration. Accessibilité, contraste et formats responsive obligatoires.

## 7. RÈGLES DE DÉVELOPPEMENT ET QUALITÉ

1. **Ne jamais repartir de zéro** sans demande explicite ; travailler sur la base existante.
2. Une fonction = responsabilité claire. Éviter les fichiers géants, la duplication et le code mort.
3. Ne pas modifier arbitrairement des noms de produits, tables, routes, variables d'environnement ou dossiers déjà utilisés.
4. Prioriser correction et compatibilité plutôt que multiplication de dépendances.
5. Ne jamais ajouter de secrets, de tokens ou de données personnelles réelles dans le code ou les exemples.
6. Utiliser des **mocks identifiés comme mocks** pour les écrans sans backend. Ne pas prétendre avoir intégré une API, un GPS, un paiement ou une IA réels si ce n'est pas le cas.
7. Séparer environnement développement, staging et production. Variables sensibles via environnement/secret manager.
8. Prévoir tests unitaires sur règles métier, intégration sur paiements/stock/dispatch et E2E sur parcours commande-livraison.
9. Exécuter lint, typecheck et tests disponibles ; **indiquer explicitement** les vérifications non exécutées.
10. Documenter migrations, scripts de retour arrière, contrats changés et conséquences sur les trois applications.
11. Ne pas supprimer un module existant pour simplifier une tâche. Ne pas casser les fonctionnalités validées pour rendre un écran plus joli.
12. Avant toute dépendance ou intégration extérieure, vérifier compatibilité, maintenance, licences et conditions d'utilisation.

## 8. PRIORITÉS PRODUIT — POUR ÉVITER LA DISPERSION

**P0 — Fondation** : monorepo / projets, auth, IAM, base de données, design system, conventions API, Docker, tests.

**P1 — Commerce** : catalogue, fiches produits, configurateur Food Builder, panier, adresses, prix, paiement et commandes.

**P2 — Exécution** : recettes, réservations de stock, KDS, dispatch, missions Dely, suivi, remise et incidents.

**P3 — Pilotage** : finance, remboursements, stocks avancés, support, CRM, promotions, reporting.

**P4 — Innovation** : Cake Builder avancé, commandes de groupe, abonnements, assistant IA, prévisions, multi-marques et multi-cuisines.

Une tâche demandée explicitement par le propriétaire peut avancer une priorité, mais ne doit pas casser les invariants P0–P2.

## 9. DEFINITION OF DONE — AUCUNE FONCTIONNALITÉ « TERMINÉE » SANS PREUVES

Une fonctionnalité n'est déclarée terminée que si :

- Son périmètre et son parcours utilisateur sont clairs.
- Elle respecte la nomenclature, les rôles et les contrats API.
- Les validations, erreurs, états vides et permissions pertinentes sont traités.
- Les tests adaptés existent et leur résultat est rapporté.
- Les effets sur les autres apps et les modules métier ont été vérifiés.
- Les données réelles et fictives ne sont pas confondues.
- La documentation et `docs/PROJECT_STATE.md` sont mises à jour.

Ne jamais écrire « prêt pour la production » sans vérifications de sécurité, infrastructure, paiement, traitement des données et tests de bout en bout effectifs.

## 10. PROTOCOLE DE RÉPONSE DE L'IA

Pour chaque demande de développement, répondre de façon structurée :

**Périmètre :** l'application/module concerné et ses dépendances.

**Plan court :** étapes concrètes sans réécrire le projet entier.

**Implémentation :** fichiers changés, points techniques importants, compatibilité maintenue.

**Vérification :** commandes/tests exécutés et résultats réels.

**État :** ce qui est terminé, ce qui reste, risques ou blocages.

Si une fonctionnalité en dépend d'une autre non implémentée, créer une interface typée et un mock explicite plutôt que d'inventer le comportement serveur.

## 11. INSTRUCTION DE FIN DE SESSION — MÉMOIRE DE PROJET

Avant de terminer une tâche, actualiser `docs/PROJECT_STATE.md` avec :

```text
Date :
Périmètre :
Objectif du lot :
Fonctionnalités réellement terminées :
Fichiers modifiés :
API / tables / événements modifiés :
Tests effectués et résultats :
Tests non effectués :
Décisions prises :
Incohérences / risques connus :
Prochaine tâche recommandée :
```

Ne jamais remplir ce journal avec des travaux supposés ou non vérifiés. Si l'outil n'a pas accès aux fichiers, produire le bloc à copier sans prétendre l'avoir enregistré.

## 12. RAPPEL FINAL À L'AGENT

> **Tu développes MIADOUNOU EXPRESS, une plateforme unique : clients + livreurs + administration, un backend central. Respecte l'existant, les noms, les frontières métier et les contrats. Avance module par module, vérifie chaque modification, garde le thème clair et professionnel, synchronise les trois applications par des API fiables et actualise l'état du projet à chaque étape. Ne simule jamais une fonctionnalité réelle en la faisant passer pour intégrée.**
