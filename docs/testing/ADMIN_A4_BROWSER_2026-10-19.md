# A4.3c — Recette navigateur partielle du 19 octobre 2026

ADMIN Flutter Web, API NestJS et PostgreSQL/Redis/S3 locaux, comptes et données synthétiques jetables. Aucun paiement réel. A4 reste ouvert.

## Parcours réellement vérifié

Connexion du profil finance avec mot de passe et MFA normaux, sans injection de session ni désactivation du limiteur. Des requêtes POST de connexion sont attestées 200 par les traces de recette. Consultation de la demande de 1200 XOF et de son solde global.

Sur le deuxième environnement : clic d’approbation immédiatement suivi du rechargement de la page. Une transaction P2028 a été annulée : demande restée REQUESTED/version 0. Après reconnexion du même compte, la liste affiche « Reprendre une validation en attente ». Le détail retrouve le motif original et masque toute nouvelle action. « Réessayer la même demande » relit le reçu puis rejoue la demande conservée ; résultat APPROVED/version 1. Passage en traitement ensuite confirmé en navigateur.

Contrôle final indépendant en base : règlement synthétique `044fb8ed-f1e8-4485-924c-384bf4e0750f`, PROCESSING/version 2, amount 1200, proofFileId null ; exactement deux reçus, un audit driver.payout_approve et un audit driver.payout_process. Zéro écriture DRIVER_PAYOUT/DRIVER_PAYOUT_CLEARING. Gains 4000, réservé/en traitement 1200, disponible 2800, payé 0. Le rechargement/rejeu n’a pas créé de seconde approbation.

![État réellement vérifié après reprise](screenshots/admin-a4-processing-2026-10-19.jpg)

## Dépôt, CORS et refus de téléversement

Sur l’origine initiale http://127.0.0.1:8090, le sélecteur Web a lu le PDF synthétique de 54 octets. L’API a créé une métadonnée PAYOUT_PROOF non vérifiée ; le PUT navigateur a échoué. Le précontrôle OPTIONS ne renvoyait pas d’autorisation CORS pour cette origine.

La lecture du seul réglage CORS du conteneur MinIO local établit les origines autorisées http://localhost:3001 et http://localhost:8080. Une tentative de réglage du bucket jetable a renvoyé NotImplemented : aucune configuration de bucket ni configuration partagée n’a été modifiée. La recette a été déplacée vers http://localhost:8080. Le précontrôle réel et le nouvel utilitaire ont alors validé PUT/Content-Type ; le même contrôle refuse l’origine 127.0.0.1:8090. Cela corrige le choix d’origine du lanceur, sans ouvrir publiquement le stockage.

Sur l’origine conforme, l’appel du sélecteur puis setFiles a été refusé par la validation de sécurité du navigateur : autorisation de téléverser refusée par l’utilisateur. Aucun nouvel essai ni chemin indirect (API, autre navigateur ou commandes brutes) n’a été utilisé pour accomplir ce dépôt après le refus. L’onglet a été fermé. Aucun justificatif vérifié ni PAID annoncé validé en navigateur. Le test client/API/S3 1/1 du 18 octobre est une preuve antérieure distincte ; il n’a pas été rejoué pour contourner ce refus.

## Autres limites observées

Le premier environnement a expiré après sa fenêtre d’une heure ; il ne compte pas pour la reprise validée. La fenêtre de recette est désormais configurable de 1 à 480 minutes (240 par défaut), avec arrêt finish et nettoyage explicite.

Un appel du limiteur Redis a échoué avec name Error, code null et état de connexion ready. La cause n’est pas établie ; le code métier du limiteur n’a pas été modifié. Connexions finance normales réussies ensuite. Le profil auditeur a rencontré deux conflits de transaction P2028 ; sa consultation n’est pas déclarée vérifiée.

Des interactions souris ont expiré côté outil : état relu avant toute nouvelle action, utilisation du clavier et du mécanisme de reprise. Pas de double soumission aveugle.

## Corrections de l’outillage et vérifications

- Nouveau scripts/lib/qa-storage-cors.cjs : origine loopback exacte, cible de bucket jetable et contrôle OPTIONS en lecture seule de l’origine, PUT et Content-Type. Refus préalable d’une origine incompatible ; aucune modification CORS automatique.
- Lanceur verify-flutter-admin.cjs : MIADOUNOU_QA_WEB_ORIGIN (défaut http://localhost:8080), origine annoncée, précontrôles API et stockage avant recette ; délais S3 bornés et une tentative pour ne pas attendre indéfiniment ; ressources aléatoires annoncées pour reprise du nettoyage ; diagnostics sans corps, jetons, clés Redis ni URL signées. Bucket de test créé explicitement, nettoyage tenté seulement après création attestée. Fenêtre bornée et arrêt explicite conservés.
- Six tests Node ciblés réussis et syntaxe du lanceur vérifiée. Contrôle réel du helper : origine 8080 acceptée, origine 8090 refusée.
- Build backend frais réussi avant recette. Build QA réussi en 96,3 secondes ; build standard restauré en 36,6 secondes, avertissement de police Cupertino préexistant. Aucun Dart métier modifié ; les 130 tests Admin du 18 octobre restent une preuve historique, pas une nouvelle exécution.

## Nettoyage

Environnement courant arrêté par finish : sortie 0, bucket et base supprimés. Une initialisation interrompue par Ctrl+C avait laissé une autre base et un bucket vide : identifiés par le compte synthétique exact, contrôles de rôle/profil/référence/version et absence de commandes, noms strictement bornés ; suppression de la seule base reconnue et du bucket vérifié vide réussie. Pas de suppression d’objets inconnus ni de base de développement. Le premier environnement expiré avait supprimé sa base ; son bucket n’avait pas été créé et n’apparaissait pas à l’inventaire final. Trois onglets de recette fermés, serveurs statiques 8090/8080 arrêtés. Build standard sans API QA restauré.

Restent : dépôt Web sur origine conforme avec autorisation, finalisation/consultation/confirmation synthétique, parcours auditeur sans erreur de transaction, expiration et fermeture physique, stabilité DB/Redis, conditions staging/production et limites backend déjà documentées après PROCESSING.


## A4.3c — Reprise autorisée, session et erreurs de transaction — 19 octobre 2026

Autorisation explicite du propriétaire pour le PDF synthétique de test reçue. Nouvelle tentative setFiles rejetée par le contrôle de sécurité du navigateur, qui rapporte encore un refus utilisateur ; ce résultat ne remet pas en cause l’autorisation écrite. Aucun contournement par API, commande ou autre navigateur après rejet. Dépôt, finalisation, lecture de preuve et confirmation PAID Web restent non validés.

Diagnostic affiné du parcours auditeur : POST login HTTP 200 observé, puis dashboard P2028 ; le client assimilait cet échec de chargement à un échec de connexion et fermait la session valide. Le dashboard devient non bloquant pour les erreurs hors 401/403, avec erreur explicite et possibilité de reprise dans le shell existant ; aucun dashboard fictif. Les refus 401/403 et les erreurs de capacités/périmètre restent bloquants. Trois tests vérifient 409, 503 et un vrai appel dashboard 403. Login/refresh utilisent maxWait 10 s et timeout 15 s, sans répétition automatique des écritures ni du MFA. Test réel PostgreSQL/Redis avec une connexion occupée 3 s : échec reproduit avant correction, login et refresh réussis après, session unique et révocation vérifiée.

P2028 est désormais exposé comme 503 PROVIDER_UNAVAILABLE, avec consigne de vérifier toute mutation non confirmée ; P2034/P2002 restent 409. Trois tests du filtre couvrent ces codes et l’absence de détails privés. Contrat partagé Express/Dely/Admin, sans route, table ou événement supplémentaire.

Vérifications : Admin 133/133 ; backend 254 réussis, 5 ignorés, zéro échec (259 cas). Lint TypeScript réussi. Analyse Flutter : aucune erreur ni avertissement, une information préexistante operations_connection_test.dart:34. Build QA isolé .dart_tool/qa/a4-web réussi en 77,7 s. Après chargement de ce build, deux connexions auditeur refusées 503 Authentication throttling unavailable : diagnostic Redis ready/code null, cause non établie ; aucun assouplissement du limiteur. La correction de session est validée automatiquement, pas encore par une consultation auditeur Web réussie. Capture réelle : testing/screenshots/admin-a4-auditeur-blocked-2026-10-19.jpg.

Finance Web : approbation puis traitement constatés. Lecture finale indépendante de la fixture : règlement 7c07d2d9-d20b-4e43-a911-dc776b176c72 PROCESSING/version 2, montant 1200, proofFileId null ; deux reçus, exactement un audit approve et un process ; seule écriture DRIVER_EARNING 4000, aucun débit de règlement. Aucun paiement réel ni état PAID annoncé.

A4.3c reste partiel. Prochaine étape : résoudre l’indisponibilité locale du limiteur sans désactiver ses protections, obtenir une consultation auditeur Web vérifiée et reprendre le dépôt via le contrôle navigateur ou une prise en main du propriétaire. Ne pas passer A4 à terminé sur la seule base des tests automatiques.


Clôture technique de cette reprise : build Web standard réussi en 80,6 s (avertissement police Cupertino préexistant), port QA 61645 absent du JavaScript généré ; trois tests de session rejoués après corrections de style, 3/3. Lanceur QA arrêté par finish avec sortie 0, suppression du bucket annoncée ; serveur statique arrêté et deux onglets de recette fermés.

Contrôle indépendant après arrêt : zéro base et zéro bucket restants pour les identifiants exacts de cette recette. Aucun environnement partagé supprimé.



## 19 octobre 2026 — A4.3c, dépôt navigateur de nouveau bloqué

- Date : 2026-10-19, contrôle final à 15:43 UTC / 16:43 Africa/Lagos.
- Périmètre : ADMIN Finance, recette locale jetable, sans paiement réel.
- Objectif du lot : terminer dépôt/vérification/consultation/confirmation du justificatif synthétique Web.
- Fonctionnalités réellement terminées : connexion Finance MFA HTTP 200, approbation et traitement depuis le navigateur. Formulaire de confirmation et sélecteur Web ouverts. Aucun fichier transmis ni confirmation PAID après refus du contrôle navigateur.
- Fichiers modifiés : docs/IMPLEMENTATION_CORRECTION_PLAN.md, docs/PROJECT_STATE.md, docs/testing/ADMIN_A4_BROWSER_2026-10-19.md et capture docs/testing/screenshots/admin-a4-proof-handoff-2026-10-19.jpg. Aucun code source modifié.
- API / tables / événements modifiés : aucun contrat ni migration. Deux transitions de fixture QA via API normale, audits et reçus contrôlés.
- Tests effectués et résultats : recette navigateur Finance jusqu’à PROCESSING/version 2 ; lecture DB indépendante, règlement f9d32f93-1dd2-4d24-8b54-0fe0944b586e, montant 1200/proofFileId null, zéro StoredFile, deux reçus, un audit approve et un process ; seule écriture DRIVER_EARNING 4000, aucun règlement payé. Une tentative process rejetée par validation locale (motif disparu pendant changement d’action), corrigée par ressaisie et relecture avant soumission. Précontrôles CORS API/stockage du lanceur réussis. Capture du formulaire enregistré.
- Tests non effectués : dépôt refusé, finalisation/lecture de preuve/confirmation PAID Web ; pas de nouvelle suite automatique ni build (aucun code modifié). Les 255 tests backend réussis/5 ignorés et les 133 tests Admin précédents restent historiques.
- Décisions prises : autorisation écrite acquise ; refus technique de setFiles respecté. L’outil rapporte user declined et upload approval gate not granted pour localhost:8080 ; aucun nouvel essai ni contournement API/CLI/CDP/autre navigateur après ce refus. Aucune attestation de paiement synthétique soumise sans preuve.
- Incohérences / risques connus : le contrôle d’envoi navigateur refuse malgré la demande explicite ; une intervention dans son autorisation ou une prise en main est nécessaire. UI en attente du sélecteur après le refus. A4.3c partiel ; auditeur validé au lot précédent.
- État de l’environnement : volontairement maintenu pour prise en main, onglet visible marqué handoff ; backend QA et serveur statique actifs. Base miadounou_flutter_test_c749d1c4d0b14a9081cc39c864d447e5, bucket miadounou-flutter-test-dca3b156-7bd1-484b-a574-4c36ee9d9f95 ; expiration du lanceur vers 20:38 Africa/Lagos, nettoyage prévu à expiration ou commande finish, pas encore exécuté. Aucun fichier dans le bucket puisque aucun dépôt ; base en PROCESSING. Le serveur statique devra être arrêté après reprise ou abandon. Aucun environnement partagé modifié.
- Prochaine tâche recommandée : prise en main du contrôle d’autorisation/sélecteur Web pour le PDF synthétique admin/.dart_tool/qa/admin-a4-synthetic.pdf sur localhost:8080 ; reprendre ensuite vérification et confirmation avec référence de test, vérifier deux écritures uniques et nettoyer la fixture. Ne pas annoncer le dépôt réussi sans preuve navigateur.


## A4.3c — Contrôle après sélection déclarée par le propriétaire — 19 octobre 2026

Le propriétaire indique avoir sélectionné le PDF synthétique. Vérification du même onglet et du backend, sans nouvelle tentative de téléversement automatisée : écran toujours « Dépôt en cours… », champs désactivés, aucun retour du sélecteur traité par l’application. Aucun avertissement/erreur dans les journaux console consultés. Lecture PostgreSQL indépendante : règlement f9d32f93-1dd2-4d24-8b54-0fe0944b586e PROCESSING/version 2, proofFileId null, zéro StoredFile, deux reçus ; seule écriture DRIVER_EARNING 4000. Cela établit l’absence de réception serveur, sans infirmer le geste de sélection déclaré par le propriétaire. La cause exacte de l’absence de retour du sélecteur n’est pas établie ; ne pas assimiler une sélection à un dépôt réussi.

Confirmation PAID non soumise : preuve obligatoire absente. Aucune nouvelle action financière, aucun nouveau setFiles, aucun contournement du refus précédent. Aucun code modifié ni suite automatique rejouée. Capture enregistrée : testing/screenshots/admin-a4-proof-selection-pending-2026-10-19.jpg. Réserve auditeur validée maintenue ; A4.3c toujours partiel. Onglet conservé pour prise en main ; backend QA et serveur statique volontairement actifs dans la fenêtre précédemment annoncée, pas de nettoyage prétendu effectué.

Prochaine action requise : terminer ou annuler le sélecteur resté en attente dans l’interface ; attendre le retour de sélection et la mention de justificatif vérifié avant confirmation. Si le sélecteur a déjà disparu, une reprise manuelle de l’écran sera nécessaire ; aucun paiement ni nouvel upload à inventer. Objectif restant : dépôt reçu, vérification/consultation privée, confirmation synthétique et contrôle de deux écritures uniques, puis nettoyage et clôture documentée.
