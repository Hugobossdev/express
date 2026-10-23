# A4.3c — Correction de l’attente du sélecteur Web — 19 octobre 2026

## Défaut et correction

Le propriétaire signale que le sélecteur a disparu après son choix, tandis que l’interface reste sur « Dépôt en cours… ». L’ancienne implémentation conservait un input fichier détaché et attendait indéfiniment change/cancel. Aucun fichier n’avait été reçu dans l’ancienne fixture : il ne faut pas fabriquer une confirmation à partir du seul geste de sélection. La cause exacte de la perte d’événement dans le navigateur contrôlé n’est pas prouvée ; le défaut d’attente infinie, lui, est présent dans le code.

Le champ natif est désormais rattaché au document jusqu’à résolution et retiré après terminaison. Les événements change/cancel et le retour de focus sont traités ; après le focus, une seconde laisse arriver change, puis les fichiers réellement sélectionnés sur ce même input sont lus. Aucune injection de fichier ni requête d’upload automatique supplémentaire. Une limite globale de deux minutes libère le formulaire si tous les événements manquent ou si la lecture ne termine pas ; le résultat tardif est ignoré. Les listeners et timers sont nettoyés une seule fois. Échec d’ouverture/lecture propagé au formulaire. Libellé « Sélection du justificatif… » distinct du transfert « Dépôt en cours… ».

Permissions, API, validations MIME/taille et preuve vérifiée obligatoire restent inchangées. Un timeout n’atteste jamais un paiement ni un dépôt. La sélection réelle reste nécessaire après correction. Aucun contournement du refus d’envoi navigateur précédent ; pas de nouveau setFiles ni envoi API/CLI de remplacement.

## Tests effectués

- 5 tests de cycle de sélection : échec d’ouverture/lecture ; focus sans change, lecture unique ; annulation ou sélection vide ; absence complète d’événement jusqu’à expiration ; lecture tardive après expiration sans seconde résolution.
- Nouveau test du formulaire Finance : attente du sélecteur, expiration, message d’erreur et bouton redevenu actif ; zéro requête HTTP et zéro PUT, événement tardif sans upload ni confirmation.
- Suite Admin finale : 139/139 (premier passage 138/138 avant ajout du test de formulaire).
- Ciblés : sélection 5/5 ; actions 12/12 ; premier passage combiné 15/15 avant les deux derniers ajouts.
- Analyse : aucune erreur ni avertissement ; information de style préexistante operations_connection_test.dart:34 seulement.
- Builds QA isolés réussis en 100,5 s puis 115,1 s après gestion des erreurs d’ouverture. Avertissement police Cupertino préexistant.
- Aucun backend changé, pas de nouvelle suite backend annoncée ; 255 réussis/5 ignorés de la tranche précédente restent historiques.

## État de la recette réelle

L’environnement précédent a atteint ses quatre heures et le lanceur a terminé avec sortie 0, suppression du bucket annoncée. Il n’existe donc plus de preuve sélectionnée à récupérer dans cette fixture. Nouvel environnement jetable démarré, build corrigé chargé dans le même onglet. Une connexion pendant compilations/tests a échoué sur limiteur Redis, délai mesuré 10013 ms, commandTimeout vrai, connexion ready ; sécurité maintenue, ne pas présenter le défaut de délai local comme totalement éliminé.

A4.3c n’est pas déclaré terminé sans nouvelle sélection manuelle effectivement reçue, vérification serveur, lecture privée et confirmation Web. Aucun dépôt de remplacement par API ou outil après le refus navigateur. La réserve auditeur Web validée précédemment reste acquise. Ne pas confondre tests automatiques de la correction et recette de paiement synthétique complète.
