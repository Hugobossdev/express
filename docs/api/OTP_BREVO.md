# OTP email — Brevo

Décision propriétaire du 15 octobre 2026 : Brevo remplace SendGrid pour l'email. Décision complémentaire : activer également les OTP SMS via Brevo. Express conserve l'email par défaut et propose le SMS ; les anciens adaptateurs restent compatibles. Aucune clé Twilio/SendGrid n'est nécessaire pour le parcours email.

## Configuration

Dans le fichier secret `backend/.env` :

```dotenv
BREVO_API_KEY=
BREVO_FROM_EMAIL=
```

Créer une **clé API** dans le compte Brevo, section **SMTP & API → Clés API**. Cette intégration HTTP utilise une clé API, pas une clé SMTP. Renseigner une adresse expéditrice vérifiée/autorisée dans Brevo, avec authentification du domaine selon les exigences du compte. Ne pas copier une ancienne clé SendGrid dans BREVO_API_KEY. Aucun secret dans Flutter ni dans le chat.

Références officielles : [authentification API Brevo](https://developers.brevo.com/docs/api-key-authentication), [emails transactionnels](https://developers.brevo.com/docs/send-a-transactional-email), [contrat d'envoi](https://developers.brevo.com/reference/send-transac-email).

## Activation locale

Depuis `backend`, après saisie :

```powershell
npm run otp:email:check
npm run otp:email:activate
```

Les alias `otp:check` et `otp:activate` ciblent aussi désormais l'email Brevo. Le contrôle ne transmet aucun message, n'affiche aucune valeur secrète et ne certifie pas les droits fournisseur. Si les valeurs manquent, arrêt sans modification des modes ni redémarrage.

Après validation, l'activation vérifie Docker, passe AUTH_DEV_OTP=false puis reconstruit API et worker et applique les migrations existantes avec Compose. Les paramètres SMS restent inchangés. Le contrôle health/ready confirme les dépendances de l'API, pas la délivrabilité email. Cette tranche ne remplace pas les prérequis de production (paiement, SMS Dely et autres services).

Express doit utiliser le repository HTTP, sans USE_DEMO_DATA=true. Une réponse contenant devOtp est refusée explicitement pour ne pas faire passer un code de développement pour un email envoyé.

## Contrat et protections inchangés

- `POST /api/v1/auth/otp/request` avec `{ "channel": "email", "email": "client@example.com" }`.
- Réponse : challengeId et expiresIn ; aucun code en mode réel.
- `POST /api/v1/auth/otp/verify` avec challengeId et code à six chiffres ; mêmes jetons qu'avant.
- Compte CUSTOMER créé/retrouvé après vérification ; profil via GET/PATCH me. Email normalisé, aucun rattachement automatique au compte d'un autre identifiant téléphone.

HMAC des codes, expiration cinq minutes, cinq essais, limites Redis par IP/destination, consommation transactionnelle unique, rôles privilégiés et DRIVER interdits pour email OTP. Un envoi échoué invalide le challenge et ne crée pas de compte. Aucun changement DB, session ou contrat Express/Dely/Admin pour remplacer le fournisseur.

## Envoi et vérification réelle

Le serveur appelle POST https://api.brevo.com/v3/smtp/email avec l'en-tête api-key, sender, to, subject et textContent. HTTP 201 signifie acceptation par Brevo, pas réception garantie. Les erreurs réseau/refus sont traduites en 503 sans exposer la clé ni le corps fournisseur.

Après configuration et redéploiement : demander un code dans Express avec votre adresse de test, contrôler réception/indésirables et activité Brevo, saisir le code, compléter le nom et se reconnecter avec la même adresse. Vérifier aussi code erroné, expiration et renvoi. Aucune adresse destinataire n'est choisie automatiquement.

Les clés et la réception réelles ne sont pas validées par les tests avec fetch simulé. Les jetons Express restent en mémoire ; un rechargement demande une nouvelle connexion. La liaison email/téléphone et la persistance de session restent hors de cette tranche.

### Demande acceptée mais email rejeté

Brevo peut accepter l'appel HTTP puis rejeter l'email de manière asynchrone. Un HTTP 200 de Core API ne prouve donc pas sa réception. Dans les événements transactionnels Brevo, l'erreur indiquant un expéditeur invalide impose de créer/valider l'adresse exacte de BREVO_FROM_EMAIL ou d'authentifier son domaine. Voir [créer un expéditeur dans Brevo](https://help.brevo.com/hc/fr/articles/208836149). Après correction, demander un nouveau code ; ne pas réutiliser le test rejeté. Le contrôle health/ready et la clé API valide ne remplacent pas ce contrôle d'expéditeur.

## Migration fournisseur / retour arrière

Renseigner les nouvelles variables Brevo puis reconstruire les applications backend. Les anciennes valeurs SendGrid locales ne sont ni affichées ni supprimées, mais ne sont plus utilisées ni transmises par Compose. Revenir à l'ancienne version fournisseur exige de restaurer explicitement son code/configuration puis de redéployer ; aucune migration SQL de retour arrière n'est nécessaire.


## OTP SMS Brevo

Configuration serveur (même clé API que les emails) :

```dotenv
SMS_PROVIDER=brevo
BREVO_SMS_SENDER=Miadounou
AUTH_DEV_OTP=false
```

L'expéditeur alphanumérique doit contenir au maximum 11 lettres/chiffres. Les droits SMS, crédits et restrictions du pays doivent être validés dans Brevo ; un expéditeur accepté pour l'email ne valide pas automatiquement les SMS.

Depuis backend : `npm run otp:sms:check`, puis `npm run otp:sms:activate`. L'activation conserve l'email, définit SMS_PROVIDER=brevo et reconstruit API/worker. Le contrôle des paramètres ne garantit pas la livraison.

Core API appelle POST /v3/transactionalSMS/send, avec type=transactional, destinataire international, expéditeur et code local. HTTP 201 signifie acceptation asynchrone ; erreurs/refus donnent 503 sans détails sensibles et invalident le challenge. Référence : [API SMS officielle](https://developers.brevo.com/reference/send-async-transactional-sms).

Contrat existant : POST /api/v1/auth/otp/request avec {"channel":"sms","phone":"+2250100000000"}, puis otp/verify avec challengeId/code. Les protections et la consommation unique sont communes à l'email. Aucun rattachement automatique entre un compte email et un compte téléphone : la liaison des identités nécessite un parcours dédié.

Express propose SMS par défaut dans les nouvelles compilations ; `--dart-define=OTP_SMS_ENABLED=false` permet de masquer ce canal. Redémarrer/recompiler l'application pour charger la nouvelle valeur. L'email reste le canal initialement sélectionné. Dely utilise le même adaptateur SMS central, sans modification de contrat.

Retour arrière ciblé : désactiver le canal dans Express ou restaurer explicitement SMS_PROVIDER=webhook/twilio avec ses paramètres et redéployer ; aucune migration SQL.

### Rejet asynchrone SMS

Un test peut retourner HTTP 200 côté Core API puis apparaître rejected chez Brevo. Contrôler le Sender ID approuvé pour chaque pays (notamment Côte d’Ivoire pour les tests locaux), les crédits SMS, l’activation du service et les logs détaillés. La seule présence de BREVO_SMS_SENDER ne vaut pas approbation fournisseur. [Enregistrement officiel](https://help.brevo.com/hc/en-us/articles/28255350696466-Register-a-Sender-ID-to-send-SMS-messages). L’API statistics/events peut omettre le motif ; ne pas en inventer un. Ne pas multiplier les renvois avant correction. Dernier essai local : rejet observé, réception et authentification SMS non validées.
