# Express — restauration de session et préférences (E6)

Date : 20 octobre 2026. Implémentation locale, aucune mise en production.

## Comportement

- Android/iOS : seul le refresh token est conservé via `flutter_secure_storage` 11.2.0. L’access token reste en mémoire. Clés séparées par URL API ; aucun jeton dans SharedPreferences, journaux ou exemples.
- Web et autres plateformes : session mémoire, sans persistance de credentials. La restauration navigateur durable reste hors de cette implémentation mobile.
- Au démarrage, le routeur est retenu derrière `SessionBootstrap`. Le refresh token est renouvelé par `/auth/refresh`, sa rotation est enregistrée, puis `/me` établit le propriétaire. Les caches privés sont réinitialisés et le panier est chargé avant ouverture des routes.
- Réseau indisponible : écran avec réessai ou reconnexion, pas de connexion fictive hors ligne. Rejet du refresh token : effacement et parcours invité. Rejet en cours de session : purge des contrôleurs privés et retour à la connexion.
- Les écritures de jetons sont ordonnées. Un marqueur non secret est désactivé avant écriture/effacement, puis activé seulement après écriture sécurisée réussie. Un arrêt au milieu de cette opération exige une reconnexion plutôt que de restaurer une ancienne valeur. Réponses de refresh dépassées rejetées.
- Déconnexion : mémoire effacée immédiatement, suppression durable attendue, révocation serveur de l’ancienne session indépendante. Un échec réseau ne conserve pas la session locale ; un échec d’effacement local est affiché avec réessai.
- Onboarding et langue : préférences du terminal, séparées par environnement. Régimes/allergies sélectionnés : préférences locales indexées par identifiant de compte vérifié, rechargées à la connexion ; aucun transfert des choix invités à un autre compte. Elles ne sont pas synchronisées entre appareils et ne remplacent pas les informations allergènes vérifiées du catalogue. Notifications : contrat serveur existant inchangé.

## Dépendance et configuration native

Sources de référence : [paquet et licence BSD-3-Clause](https://pub.dev/packages/flutter_secure_storage), [sources du mainteneur](https://github.com/juliansteenbakker/flutter_secure_storage).

Version résolue : 11.2.0 ; Dart/Flutter locaux compatibles selon `pub get`. La version Android résolue déclare un minimum de 24, déjà utilisé par le projet. Son niveau Java 17 est conservé : la surcharge historique Java 11 est exclue pour ce plugin. Aucune biométrie imposée. Sur iOS : option Keychain `first_unlock_this_device`, entitlements de session référencés par les trois configurations Runner ; cible Podfile 15.1 conservée. Les sauvegardes Android sont désactivées ; règles XML excluant SharedPreferences du transfert et de la sauvegarde ajoutées pour éviter le transport des credentials chiffrés et de leur marqueur.

Le moteur Web du paquet n’est pas utilisé pour stocker les tokens. Aucun cookie de session ni BFF n’a été ajouté. iOS doit encore exécuter CocoaPods et vérifier le provisioning sur macOS ; le Podfile.lock n’a pas été fabriqué sous Windows.

## Validation

Suite Flutter : 92/92, dont 13 nouveaux tests. Couverture : rotation au redémarrage, panne réseau versus rejet, réponse tardive après logout, ordre des écritures A/logout/B, erreur de stockage, logout serveur indisponible, espace API et marqueur de l’adaptateur natif, préférences de comptes distincts, barrière d’ouverture des écrans privés, erreur après profil, refresh transitoire, expiration en cours de session et purge des états privés si l’enregistrement de la rotation échoue. Le stockage natif est simulé via le mécanisme de test du paquet : ces tests ne prouvent pas le chiffrement physique ni le comportement d’un appareil verrouillé.

Analyse finale sans erreur ni avertissement (51 informations de style préexistantes, sortie 0 avec --no-fatal-infos). Compilations Web et Android debug réussies avec USE_DEMO_DATA=false. La surcharge Java 11 du projet est exclue pour le plugin sécurisé, qui conserve son Java 17 requis. Avertissements de future fin de support des versions Gradle/AGP/Kotlin existantes ; détails dans PROJECT_STATE.md.

Non exécutés : application installée puis fermée/rouverte, appareil verrouillé/redémarré, panne réseau réelle, accès fournisseur OTP/FCM, build/signature iOS et publication. Une rotation serveur reçue mais perdue avant stockage peut imposer un nouvel OTP ; aucune garantie de récupération magique d’un refresh token consommé.

## Recette appareil à effectuer

1. Connexion OTP réelle, choix d’une préférence du compte A, fermeture complète, réouverture : vérifier /me, panier A et préférences A.
2. Déconnexion puis compte B : aucune donnée A ; fermeture/réouverture conserve uniquement B.
3. Démarrage hors ligne : aucun écran privé ; réessai après retour du réseau.
4. Révocation serveur puis réouverture : reconnexion demandée. Tester aussi l’expiration pendant l’utilisation.
5. Échec du coffre local, fermeture pendant rotation, restauration d’une sauvegarde : aucun credential obsolète réinstallé.
