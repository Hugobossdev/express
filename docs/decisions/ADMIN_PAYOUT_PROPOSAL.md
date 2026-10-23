# A4 — Proposition de règlement des livreurs

18 octobre 2026. **Mode adopté par le propriétaire : manuel avec référence et justificatif.** La confirmation est intervenue pendant l’exécution du lot A3. Aucun transfert ni changement de statut financier réalisé par ce document. Les détails techniques ci-dessous constituent la conception à implémenter et tester dans A4 ; ils ne sont pas présentés comme des fonctionnalités existantes.

## État vérifié

DriverPayout existe avec driverId, amount entier, status texte REQUESTED par défaut, référence technique unique et dates. Dely crée une demande sous idempotence et réserve le montant ; le calcul du disponible soustrait REQUESTED/APPROVED/PROCESSING/PAID des gains DRIVER_EARNING. Aucun cycle de validation/paiement Admin n’a été trouvé. La référence actuelle sert à l’idempotence : la conserver et ajouter une référence de paiement distincte plutôt que détourner ce champ.

## Mode retenu : enregistrement manuel après paiement externe

1. Liste et détail des demandes autorisés aux profils finance ; montrer acquis, réservé, en traitement et payé séparément.
2. Validation de la demande : contrôle du montant réservé, du livreur et des droits ; audit avec motif. APPROVED ne signifie jamais payé.
3. Début du traitement : PROCESSING, version/transition atomique et reprise persistante. Aucun transfert initié par cette interface.
4. Confirmation uniquement après paiement externe effectif : référence externe unique, date, moyen réellement utilisé, montant XOF et justificatif privé vérifié. Contrôle des droits, doublons, propriétaire/finalité du fichier et intégrité du montant. Le justificatif est une pièce de rapprochement, pas une validation automatique de son authenticité.
5. Confirmation PAID et écritures du registre dans une transaction avec audit/outbox. Ne pas modifier les gains historiques ni compter deux fois les montants déjà réservés/payés dans le calcul du disponible.
6. Refus/échec avant confirmation : motif obligatoire, preuve d’échec si traitement potentiellement engagé. Ne libérer la réservation que selon une règle explicite démontrant l’absence de paiement. Ne pas transformer un état incertain en échec par simple timeout.

Responsable proposé : utilisateur finance autorisé et identifié dans l’audit. Une double validation entre personnes distinctes est à décider avant de l’imposer ; ne pas créer un circuit impossible avec un seul utilisateur autorisé. Les nouvelles permissions, transitions exactes et comptes du registre doivent être adoptés/documentés avant implémentation.

Le stockage actuel des pièces livreur ne doit pas être réutilisé avec une mauvaise finalité. Prévoir un type privé pour la preuve de règlement et des routes finance autorisées, durée limitée, taille/MIME/validation conformes au stockage existant. Aucune pièce financière publique ni preuve en texte libre présentée comme un fichier vérifié.

## Variante prestataire

Nécessite le fournisseur et le pays de lancement, contrat et environnement de test, API de virement, authentification des confirmations, identifiant externe unique, gestion réponse perdue/webhook dupliqué et rapprochement. Aucun prestataire ne sera choisi ou inventé par le code de ce lot.

## Découpage après choix

A4.1 contrat/transitions et migration additive ; A4.2 service transactionnel/idempotence et preuves privées ; A4.3 liste/actions Admin et lecture des états Dely ; A4.4 tests concurrence, insuffisance, échec, preuve absente, rôle refusé, confirmation dupliquée et reprise ; A4.5 recette avec données et paiements de test identifiés. Déploiement réel ou paiement réel hors de cette proposition.

La recette A1/A2 reste ouverte en parallèle ; aucun résultat automatique du lot A3 ne la remplace.

## Avancement après décision

A4.1–A4.2 implémentés côté backend au 18 octobre : contrat effectif et limites dans ../api/ADMIN_MANUAL_PAYOUTS.md. Permission finance.payout, preuve PAYOUT_PROOF et registre distincts adoptés dans le code. A4.3 interface Finance reste à réaliser ; aucune fonction n’est annoncée disponible dans Admin avant ce raccordement. Le rejet après PROCESSING et la libération sur échec prouvé restent ouverts ; réservation conservée par défaut.
