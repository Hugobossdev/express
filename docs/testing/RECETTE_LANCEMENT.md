# Recette de lancement — Express sur téléphone réel

Liste à cocher par le propriétaire avant l'ouverture publique (audit du 26/11, tâches T05 et T11). Chaque case cochée porte la date et l'appareil. Chaque défaut devient une ligne dans `docs/PROJECT_STATE.md`.

## A. Exploitation (avant la recette)

| ✓ | Point | Comment vérifier |
|---|---|---|
| ☐ | SasPay en mode live (`SASPAY_MODE=live`, clé `sk_live_`, secret du webhook) — **ou** décision écrite d'ouvrir en espèces (`CASH_ON_DELIVERY_ENABLED=true`, `DRIVER_CASH_LIMIT_XOF` fixé) | Paiement de 100 FCFA par canal (Orange, MTN, Moov, Wave) puis remboursement |
| ☐ | Envoi réel des codes (SMS Twilio ou e-mail Brevo) | `npm run otp:check` sur Render ; code reçu en moins de 60 s |
| ☐ | Firebase côté backend | `npm run push:check` sur Render |
| ☐ | Stockage S3 (R2) | Envoi d'une photo de référence gâteau ; envoi d'un document livreur |
| ☐ | Un livreur créé, documents validés, disponible dans une zone ouverte | Dely : le livreur reçoit une offre |
| ☐ | `TRUSTED_PROXIES` renseigné sur Render (sinon la limite par IP reste inactive) | Après redéploiement, l'API démarre sans erreur de configuration |
| ☐ | Sonde externe sur `/api/v1/health/worker` toutes les 5 min, alerte e-mail | Arrêter le worker : e-mail reçu en moins de 10 min |
| ☐ | Revue des variables `sync: false` de Render : présence, propriétaire, rotation | Liste écrite, hors dépôt |
| ☐ | Photos réelles des plats les plus commandés et des 5 plats sans photo | Fiche produit |
| ☐ | Clé de publication Android créée et sauvegardée (`docs/RELEASE_ANDROID.md`) | `keytool -printcert` sur l'AAB |

## B. Parcours client (Android réel, AAB de publication, API de production)

| ✓ | Étape | Résultat attendu |
|---|---|---|
| ☐ | Installation propre, présentation, choix d'une zone ouverte | Accueil avec des plats |
| ☐ | Choix d'une zone sans carte | Écran « zone non desservie » |
| ☐ | Panier sans connexion, fermeture de l'app, réouverture | Noter le résultat : le panier invité est perdu aujourd'hui (T14) |
| ☐ | Inscription par code réel, profil | Code reçu, compte créé |
| ☐ | Adresse par la carte et par l'autocomplétion | Adresse enregistrée dans la zone |
| ☐ | Plat personnalisé (Food Builder), devis, commande | Prix serveur affiché, commande créée |
| ☐ | Paiement réel, retour dans l'app | Commande « payée » sans action supplémentaire |
| ☐ | Suivi en direct jusqu'à « livrée » avec le livreur réel, code de remise | Chaque étape s'affiche ; remise acceptée |
| ☐ | Notifications aux étapes clés, app ouverte puis fermée | Reçues et ouvrent la bonne commande |
| ☐ | Avis, réclamation, réponse du support | Réponse visible dans le ticket |
| ☐ | Devis gâteau avec photo, proposition de la cuisine, acceptation, paiement | Commande gâteau payée |
| ☐ | Demande de suppression du compte | Texte « traitée sous 30 jours » ; demande visible côté équipe |
| ☐ | Déconnexion, connexion d'un second compte | Aucune donnée du premier compte |
| ☐ | TalkBack activé sur le parcours d'achat | Chaque bouton est annoncé ; aucun blocage |
| ☐ | Texte système à 200 % sur le parcours d'achat | Aucun texte coupé ni bouton inaccessible |

Validé le : ............ par : ............ appareil : ............
