# Admin L04 — périodes et définitions des indicateurs

Date : 16 octobre 2026. Core API NestJS unique ; interface Admin Flutter Web conservée comme prototype. Aucun état métier, paiement ou schéma de données modifié.

## Fuseau et contrat des périodes

`BUSINESS_TIMEZONE` configure le fuseau IANA commun du reporting. Il est validé au démarrage ; une valeur vide ou inconnue est refusée. Sans configuration, `UTC` conserve le comportement historique. Le fuseau du marché de lancement doit être choisi et configuré lors du déploiement ; le fuseau du navigateur ou de l'opérateur ne le remplace pas. Aucune valeur de l'environnement actif n'a été changée par L04.

`GET /api/v1/admin/dashboard` et `GET /api/v1/admin/finance` utilisent `ReportQueryDto`, qui conserve `PeriodDto` et ajoute `range=today|7d|30d|90d`.

- Dashboard sans bornes : jour civil courant dans le fuseau métier, jusqu'à l'instant de calcul.
- Finance sans bornes : 30 dates civiles, jour courant inclus, jusqu'à l'instant de calcul.
- `7d`, `30d`, `90d` commencent à minuit local de la première date, respectivement 6, 29 ou 89 dates avant le jour courant. Il ne s'agit pas de durées fixes de 168/720/2160 heures. Les changements d'heure de 23/25 heures et les transitions qui sautent minuit sont traités sans offset codé en dur.
- `from`/`to` explicites sont des timestamps ISO complets avec `Z` ou offset ; les fractions de seconde sont normalisées à la milliseconde, comme par le parseur Date existant. `range` et bornes explicites sont exclusifs. La période ne peut être inversée ni dépasser 366 jours. Pour compatibilité, une borne isolée est acceptée : `to` absent = instant de calcul ; `from` absent = 30 × 24 heures avant `to`.
- Les comparaisons restent inclusives (`gte`/`lte`), conformément au contrat existant. Pour deux intervalles adjacents sans chevauchement, terminer le premier à la milliseconde précédant le début du second. Une date civile inexistante dans le fuseau est refusée plutôt qu'inventée.

La réponse expose `period: {gte,lte,from,to,timeZone,range,label}` et `generatedAt`. `gte`/`lte` sont conservés pour compatibilité ; `from`/`to` sont les instants UTC normalisés. `label` est calculé en français dans le fuseau métier. `generatedAt` est l'instant de référence du calcul et non une preuve de déploiement ou d'arrivée d'un webhook.

L'Admin affiche le libellé serveur et l'instant de calcul UTC. Il ne recalcule pas les limites avec son horloge locale. Le choix finance et les bornes résolues sont gardés dans la session API en mémoire : pagination, recherche, refresh, retry et retour au module utilisent les mêmes bornes. Choisir à nouveau une période recalcule ses limites au serveur. Les dates restent mémorisées lors d'un changement de cuisine, mais les données sont rechargées dans le périmètre autorisé. La déconnexion efface ces choix.

Le dashboard est un tableau courant : Actualiser, un changement de période ou le retour au dashboard recalcule le preset au serveur. Il passe donc au nouveau jour métier après minuit. Son dernier snapshot vérifié et sa date restent visibles si un refresh échoue, avec un message explicite. Aucun polling ou temps réel supplémentaire n'a été ajouté.

## Définitions du dashboard

| Champ | Libellé | Définition |
|---|---|---|
| `orders` | Commandes créées | Nombre de commandes créées dans la période, tous états inclus, y compris annulées et non payées |
| `paidOrderValue` | Valeur commandes payées | Somme des totaux commandés de cette cohorte de création, actuellement non annulés et avec paiement SUCCEEDED/PARTIALLY_REFUNDED/REFUNDED ; valeur avant remboursements |
| `grossRevenue` | Alias historique | Même valeur que `paidOrderValue`, conservée pour les anciens clients ; ne désigne pas un encaissement ni une marge |
| `paidOrders` | Dénominateur du panier | Nombre de commandes de la même cohorte que `paidOrderValue` |
| `averageBasket` | Panier moyen payé | `paidOrderValue / paidOrders`, arrondi au XOF entier le plus proche, demi supérieur ; zéro si aucune commande éligible |
| `pendingProduction` | Production en cours | Tickets QUEUED/PREPARING actuels, toutes dates de création confondues |
| `lowStock` | Stock faible | Ingrédients dont `quantity - reserved <= threshold` actuellement, toutes dates confondues |

Les commandes annulées ne contribuent pas à la valeur payée, mais une annulation ne supprime pas un encaissement déjà écrit au registre. Un remboursement ne réduit pas cette valeur brute historique d'article : il est compté dans les flux financiers à sa propre date. La cohorte dashboard utilise les états actuels, ce n'est pas un journal comptable historique figé.

Le panier moyen utilise un calcul entier BigInt et le même dénominateur que la somme. Les agrégats sont vérifiés avant conversion JSON ; un montant qui excède la précision entière sûre est refusé, pas arrondi silencieusement. Les montants unitaires restent soumis aux règles XOF entières existantes.

## Définitions financières

| Champ | Libellé | Source et date |
|---|---|---|
| `grossCollected` | Encaissements confirmés | Écritures positives XOF du compte `customer_payments`, références `payment:*:customer`, datées par `LedgerEntry.createdAt` |
| `refunded` | Remboursements confirmés | Valeur absolue des écritures négatives du même compte, références `refund:*:customer`, datées par `LedgerEntry.createdAt` |
| `netCollected` | Net de la période | Encaissements confirmés moins remboursements confirmés ; peut être négatif si la période rembourse des captures antérieures |
| `pendingRefundAmount` | Demandes en attente | Demandes créées dans la période, actuellement PENDING/REQUESTED/PROCESSING, datées par `Refund.createdAt` ; ne prétend pas être le total global de toutes les demandes en attente |
| `ledger` | Agrégats du registre | Somme par compte XOF à la date d'écriture, dans le même périmètre et intervalle |

Les confirmations actuelles du module commerce créent les écritures en transaction avec les changements de statut. La date du registre est celle de l'écriture de confirmation, pas la date de création de tentative, la dernière modification du statut, ni une date de règlement bancaire fournie par le prestataire. Le compte de compensation opposé n'est pas ajouté une seconde fois aux encaissements.

Les listes paiements/réconciliation continuent de filtrer `PaymentIntent.createdAt` ; la liste remboursements filtre `Refund.createdAt`. Leurs titres et une explication dans l'écran les distinguent des flux confirmés. Additionner les listes ne vérifie pas les indicateurs de confirmation lorsqu'une tentative ou demande a été créée sur une autre période.

Exemple : tentative créée le 14, capture écrite le 15 de 10000 XOF, remboursement partiel écrit le 16 de 2500 XOF. Le 15 : encaissé 10000, remboursé 0, net 10000. Le 16 sans autre capture : encaissé 0, remboursé 2500, net -2500. Une modification ultérieure de PaymentIntent.updatedAt ne déplace aucune de ces écritures.

Le mode de paiement mock reste une simulation, même si ses écritures servent aux tests. Les données historiques qui déclareraient un succès sans écritures de registre ne sont pas reconstituées ni présentées comme confirmées ; utiliser la réconciliation et traiter ces incohérences avant un pilote. Aucune marge n'est affichée dans le parcours réel sans coûts vérifiés.

## Compatibilité, recette et retour arrière

Déployer le backend avant l'Admin. Les champs de réponse sont additifs et les anciennes clés conservées, mais la définition de `grossCollected`/`refunded` change : elle corrige la date de référence en utilisant le registre. Un ancien client qui somme ces champs doit suivre cette nouvelle définition. Les timestamps de reporting incomplets sont désormais refusés sur ces deux endpoints. Les autres collections `PeriodDto` gardent leurs règles existantes.

L'Admin finance refuse explicitement un rapport sans métadonnées de période plutôt que d'afficher une période inventée. Les contrôles ADMIN/STAFF, cuisine et pages de L02/L03 sont maintenus. Aucun impact contractuel sur les routes Express/Dely ; les écritures existantes de commerce sont uniquement lues.

Pas de migration ni de reprise automatique de données. Retour arrière : restaurer les fichiers backend/Admin de ce lot et retirer si souhaité la variable d'exemple ; ne pas comparer des exports utilisant deux définitions financières sans préciser leur version. Avant déploiement pilote : configurer le fuseau réel, contrôler les écritures historiques, comparer les indicateurs avec PostgreSQL sur le même intervalle et vérifier les comptes/cuisines en navigateur.

Preuves automatisées : tests backend des limites de minuit, DST 23/25 heures, minuit sauté, validation, cohortes annulées/non payées/remboursées, arrondi entier, flux partiels et remboursements de captures antérieures ; tests Flutter des périodes 7/90 jours après erreur/refresh/retour navigation, réponses tardives, déconnexion, métadonnées manquantes, synchronisation et labels réels. Les accès HTTP/Prisma de ces scénarios sont simulés ; la recette PostgreSQL, charge et terrain ne sont pas déclarées effectuées.
