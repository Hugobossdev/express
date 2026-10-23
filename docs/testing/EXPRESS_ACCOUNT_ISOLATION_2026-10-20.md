# Express — isolation des comptes

Date : 20 octobre 2026. Périmètre : CLIENT, première tranche de correction de l'audit fonctionnel E1.

## Comportement corrigé

- Les repositories et contrôleurs de l'application sont initialisés une seule fois par instance de `MiadounouApp`, au lieu d'être réinstanciés lors d'une reconstruction de son widget.
- `SessionController` invalide une génération de session et vide ses données privées dès le début de la déconnexion. Le branchement dans `main.dart` réinitialise panier, catalogue/favoris, commandes/tracking, assistance et engagement. Le catalogue public et les choix de langue/onboarding du terminal restent disponibles.
- La navigation revient à la connexion afin de démonter les écrans privés. Un nouveau parcours OTP est bloqué pendant le nettoyage distant, avec indication visible.
- `AccountState` rejette les réponses et erreurs d'une ancienne génération ou d'un contrôleur détruit. Les chargements annulés n'effacent pas l'état de la nouvelle session ; les mutations interrompues ne poursuivent pas leur chaîne de requêtes après invalidation détectée.
- Les tokens actifs sont retirés immédiatement. La révocation distante utilise une copie temporaire de la session précédente ; sa réponse ne réinstalle pas de tokens et ne purge pas les données du nouveau compte. Les OTP en vol sont invalidés avant de pouvoir installer leurs tokens.
- La reprise checkout conserve son isolation compte/API ; sa purge démarre avec l'identité sortante. Le test historique de déconnexion tardive attend désormais la réussite de la révocation isolée plutôt qu'une erreur artificielle de changement de session, tout en conservant les assertions sur les tokens et le marqueur du compte B.
- Les enregistrements FCM tardifs sont contrôlés par génération et version de session ; le retrait utilise les anciens identifiants et attend l'enregistrement déjà envoyé suivi par le service. La révocation distante attend ce nettoyage, sans retarder l'effacement des tokens locaux. La réception FCM réelle n'est pas certifiée par ces tests.
- À la connexion, le panier serveur est rechargé. Les articles invités ne sont pas transférés automatiquement ; la politique est annoncée sur l'écran de connexion. Un échec expose un bouton Réessayer et interdit les modifications jusqu'au rechargement.
- Un changement de panier/adresse invalide le devis immédiatement ; une réponse de devis ancienne ne remplace plus la plus récente. Cette protection ne clôt pas tout le constat E5 sur les sauvegardes concurrentes et le rollback.

## Vérifications

Suite Express finale : **64 tests réussis, 0 échec**, dont 12 nouveaux tests :

1. Catalogue public terminé et notifié après changement de compte pendant son chargement.
2. Devis ancien rejeté face à un devis plus récent ou à une réinitialisation.
3. Tokens retirés avant la fin de la déconnexion distante ; compte B conservé après échec tardif.
4. Réponse OTP tardive incapable de réinstaller une session.
5. Réponse commandes et erreur assistance anciennes incapables de remplir les stores réinitialisés.
6. Rollback tardif des favoris incapable de restaurer les données précédentes.
7. Notifications tardives rejetées avant publication et avant lecture du compteur.
8. Effacement immédiat des données privées, connexion bloquée pendant nettoyage, puis passage A → B.
9. Adresses tardives incapables de restaurer l'adresse sélectionnée.
10. Chargement du panier non vide de B sans écriture des articles invités/A.
11. Ancien chargement de panier incapable de repeupler le contrôleur réinitialisé.
12. Nettoyage du terminal avant révocation distante, tokens locaux retirés immédiatement.

Commandes : `flutter test --no-pub --concurrency=2 --reporter expanded` et
`flutter analyze --no-pub --no-fatal-infos`, exécutées via le snapshot du SDK
`C:/flutter` avec accès autorisé à son cache. Analyse : sortie 0, zéro erreur,
zéro avertissement, 51 informations préexistantes. Formatage Dart effectué.

Le premier passage ciblé a détecté deux erreurs de fixture (`products` est une
méthode) et une assertion historique devenue incompatible avec la révocation
isolée ; corrections apportées, puis 19/19 ciblés et suite globale verte.
Deux tests supplémentaires catalogue/devis ont ensuite porté la suite à 63,
puis le test d'ordre de révocation à 64. La suite complète a été relancée
après cette dernière correction : 64/64.

Compilation Web finale : **réussie en 92,2 s**, commande
`flutter build web --no-pub --no-wasm-dry-run --dart-define=USE_DEMO_DATA=false`.
La première compilation avait réussi en 125,7 s ; une compilation intermédiaire
a été interrompue après modification des sources puis remplacée par cette
compilation finale. Les messages de réduction des polices sont informatifs.
Contrôle de 19 fichiers : UTF-8 valide, aucun marqueur de conflit ni octet nul.

Non vérifiés dans cette tranche : recette visuelle avec deux comptes sur appareil,
Android/iOS, réception/révocation FCM fournisseur, paiements réels, backend/live
et parcours complet des trois applications. Aucune modification d'API, table,
migration, dépendance ou configuration externe.

## Suite de l'audit

E1 est corrigé dans le code et vérifié localement ; la recette terrain reste à
faire. E2 (créneaux/consignes), E3 (recommander), E4 (zones), E5 (reste de la
fiabilisation panier), E6 (restauration durable), E7 (fonctions avancées) et
E8 (états métier) ne sont pas annoncés clos par cette tranche.
