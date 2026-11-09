# IP à autoriser dans Brevo

Relevé du 15 octobre 2026 : Brevo signale la même IP de sortie pour le poste et le conteneur API Docker.

## Adresse à ajouter

**160.155.212.116**

Si Brevo demande un masque CIDR : `160.155.212.116/32` (cette adresse uniquement).

## Procédure

1. Ouvrir [les IP autorisées Brevo](https://app.brevo.com/security/authorised_ips).
2. Ajouter `160.155.212.116`, puis enregistrer.
3. Conserver la restriction IP activée ; ne pas autoriser toutes les IP.
4. Confirmer « IP autorisée » dans le chat pour retester l’accès et l’envoi.

## Vérification

- Poste de développement : Brevo `/v3/account` retourne HTTP 401 et indique cette IP non reconnue.
- Conteneur API Docker : même réponse et même adresse.
- Aucune clé API n’est incluse dans ce document.

L’IP peut changer si la connexion Internet ou le VPN change. Ce relevé concerne le développement local ; la production devra utiliser ses propres IP de sortie. L’autorisation IP ne remplace pas la validation du Sender ID SMS ni les crédits SMS.
