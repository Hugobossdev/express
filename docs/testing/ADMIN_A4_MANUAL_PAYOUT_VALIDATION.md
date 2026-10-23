# A4.3b — Validations manuelles et justificatifs privés

18 octobre 2026. ADMIN Flutter Web, backend partagé A4.1/A4.2. Aucun transfert d’argent ni compte réel. Interface implémentée et tests automatiques réalisés ; recette navigateur non validée.

## Parcours livré

Depuis Finance → Règlements livreurs → détail : approbation, rejet avant traitement, passage en traitement, confirmation d’un paiement externe. Motif et version obligatoires. Confirmation avec montant serveur, référence externe, moyen, date, preuve vérifiée appartenant à l’opérateur et reconnaissance explicite du paiement déjà effectué hors application.

En cas de réponse perdue : demande immuable et clé conservées, édition bloquée, reprise accessible depuis la liste. Relire le reçu, puis l’état actuel ; si absent, rejouer strictement la même demande. Une version serveur supérieure rend l’ancienne version inexécutable et autorise le rapprochement, sans nouveau POST. Aucun rejeu passé six jours. Journal local par API/acteur authentifié, sans secrets d’authentification, octets ou URL ; contient cependant le motif et la référence métier et doit être pris en compte pour les postes partagés. Le backend reste l’autorité, y compris sur un autre poste sans ce journal.

Justificatif : sélection Web sans dépendance ajoutée, PDF/PNG/JPEG de 1 octet à 5 Mio ; PUT séparé sans jeton, finalisation serveur, même identifiant lors d’une reprise de finalisation. Consultation temporaire en deux clics ; expiration et changement de session/arrière-plan effacent l’accès.

## Vérifications

- Tests ciblés initiaux : 23/23 (règlements, actions et dossiers livreurs après mutualisation du contrôle des URL). Premier passage : 22 réussis/1 échec dans l’assertion d’expiration, car pump avance l’horloge de test mais pas DateTime.now ; attente réelle limitée à trois secondes ajoutée au test, puis réussite.
- Tests actions finaux : 11/11, dont conflit/version sans second POST, refus de rejeu ancien, reprise de finalisation sur 320 pixels sans second dépôt, réponse perdue/même clé et corps, reconstruction du journal, séparation des comptes, quota/journal corrompu, session tardive, validation des fichiers, PUT sans bearer, permissions, confirmation avec preuve/attestation et ouverture/expiration privées.
- Première suite complète après implémentation : 127/127 ; suite finale avec trois cas supplémentaires : 130/130, sortie 0.
- Build standard final réussi en 97,6 secondes, ressources Web locales, avertissement de police Cupertino préexistant ; adresses des API QA absentes du fichier généré, contrôle effectué. Autre build standard 85,2 secondes et build de recette 95,1 secondes réussis. Analyse finale consignée dans PROJECT_STATE.md ; aucun ajout de dépendance.
- `node --check backend/scripts/verify-flutter-admin.cjs` et `npm run lint` backend réussis.
- `node scripts/verify-flutter-admin.cjs --payouts` : client Flutter réel 1/1 contre API NestJS, PostgreSQL/Redis et MinIO locaux, avec base et bucket aléatoires jetables. Approbation → traitement → vrai PUT du PDF synthétique → finalisation idempotente → téléchargement des mêmes octets → confirmation synthétique PAID/version 3. Gains 4000, payé 1200, réservé 0, disponible 2800 XOF ; deux écritures de règlement uniques contrôlées. Bucket et base supprimés, sortie 0. Métadonnées du fichier non simulées pour cette recette ; analyse antivirus production non validée par NODE_ENV=test.

## Tentative navigateur et limites

Mode ajouté `--browser-a4` au lanceur isolé : profils finance/auditeur avec MFA, demande et gain synthétiques, inspection des statuts/écritures et arrêt explicite. Refus des cibles PostgreSQL/Redis/S3 non locales ; bucket de test séparé, contrôles du nom avant nettoyage. Port de QA optionnel strictement numérique et toujours lié à 127.0.0.1 ; vérification préalable du limiteur de connexion, sans désactivation de sécurité.

Trois environnements navigateur ont été lancés : premier fermé immédiatement sur EOF et nettoyé ; deuxième et troisième arrêtés par finish avec suppression des bases. Pages servies en local sur 8081 puis 8082, build dirigé vers l’API jetable. Formulaire de connexion accessible affiché. Échecs : délai réseau, codes/identifiants expirés ou invalides, puis « Authentication throttling unavailable » persistant, y compris après redémarrage et initialisation du limiteur. Les contrôles indépendants Redis PING et Lua return 1 ont réussi. Cause non établie ; aucune désactivation MFA/limitation, aucun accès par injection de session. Aucun parcours Finance ni téléversement par le sélecteur Web déclaré validé en navigateur. Aucun statut changé dans ces tentatives : demande toujours REQUESTED/version 0 lors de l’inspection du deuxième environnement.

Onglet de recette fermé, deux serveurs statiques arrêtés. Build standard restauré séparément pour ne pas conserver une API supprimée. Pas de capture Finance attestant un parcours réussi. Le client réel/S3 et les tests widgets ne remplacent pas cette recette.

Restent : résoudre/reproduire l’échec d’authentification du serveur de QA depuis le navigateur ; parcours finance/auditeur, sélecteur natif Web et journal local après rechargement ; expiration et stockage dans les conditions staging/production, scan antivirus, interruption/fermeture physique et rapprochement multi-postes. Procédure d’échec prouvé après PROCESSING, double validation entre personnes distinctes et réconciliation de l’historique restent les limites déjà documentées du backend. A4 n’est pas annoncé prêt pour la production.

## Complément navigateur du 19 octobre 2026

La [recette navigateur partielle](ADMIN_A4_BROWSER_2026-10-19.md) confirme désormais l’approbation, le rechargement/reconnexion avec journal réel, la reprise puis le passage en traitement, sans doublon : deux reçus/audits et zéro écriture de règlement. Capture enregistrée. Le lanceur vérifie l’origine QA exacte (localhost:8080 par défaut) avec précontrôles CORS API/S3 ; six tests ciblés réussis. Le dépôt sur origine conforme a été refusé par la sécurité du navigateur (autorisation d’envoi refusée par l’utilisateur), sans contournement. Le parcours auditeur reste ouvert après deux P2028. Aucun PAID validé en navigateur ; les preuves du 18 octobre demeurent historiques et ne sont pas présentées comme des tests rejoués. Ressources de recette nettoyées et build standard restauré.


## A4.3c — Reprise autorisée, session et erreurs de transaction — 19 octobre 2026

Autorisation explicite du propriétaire pour le PDF synthétique de test reçue. Nouvelle tentative setFiles rejetée par le contrôle de sécurité du navigateur, qui rapporte encore un refus utilisateur ; ce résultat ne remet pas en cause l’autorisation écrite. Aucun contournement par API, commande ou autre navigateur après rejet. Dépôt, finalisation, lecture de preuve et confirmation PAID Web restent non validés.

Diagnostic affiné du parcours auditeur : POST login HTTP 200 observé, puis dashboard P2028 ; le client assimilait cet échec de chargement à un échec de connexion et fermait la session valide. Le dashboard devient non bloquant pour les erreurs hors 401/403, avec erreur explicite et possibilité de reprise dans le shell existant ; aucun dashboard fictif. Les refus 401/403 et les erreurs de capacités/périmètre restent bloquants. Trois tests vérifient 409, 503 et un vrai appel dashboard 403. Login/refresh utilisent maxWait 10 s et timeout 15 s, sans répétition automatique des écritures ni du MFA. Test réel PostgreSQL/Redis avec une connexion occupée 3 s : échec reproduit avant correction, login et refresh réussis après, session unique et révocation vérifiée.

P2028 est désormais exposé comme 503 PROVIDER_UNAVAILABLE, avec consigne de vérifier toute mutation non confirmée ; P2034/P2002 restent 409. Trois tests du filtre couvrent ces codes et l’absence de détails privés. Contrat partagé Express/Dely/Admin, sans route, table ou événement supplémentaire.

Vérifications : Admin 133/133 ; backend 254 réussis, 5 ignorés, zéro échec (259 cas). Lint TypeScript réussi. Analyse Flutter : aucune erreur ni avertissement, une information préexistante operations_connection_test.dart:34. Build QA isolé .dart_tool/qa/a4-web réussi en 77,7 s. Après chargement de ce build, deux connexions auditeur refusées 503 Authentication throttling unavailable : diagnostic Redis ready/code null, cause non établie ; aucun assouplissement du limiteur. La correction de session est validée automatiquement, pas encore par une consultation auditeur Web réussie. Capture réelle : testing/screenshots/admin-a4-auditeur-blocked-2026-10-19.jpg.

Finance Web : approbation puis traitement constatés. Lecture finale indépendante de la fixture : règlement 7c07d2d9-d20b-4e43-a911-dc776b176c72 PROCESSING/version 2, montant 1200, proofFileId null ; deux reçus, exactement un audit approve et un process ; seule écriture DRIVER_EARNING 4000, aucun débit de règlement. Aucun paiement réel ni état PAID annoncé.

A4.3c reste partiel. Prochaine étape : résoudre l’indisponibilité locale du limiteur sans désactiver ses protections, obtenir une consultation auditeur Web vérifiée et reprendre le dépôt via le contrôle navigateur ou une prise en main du propriétaire. Ne pas passer A4 à terminé sur la seule base des tests automatiques.
