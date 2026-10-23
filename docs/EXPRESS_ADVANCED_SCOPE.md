# Express — six chantiers demandés le 20 octobre 2026

Ce document suit la demande du propriétaire. Il ne constitue pas une déclaration
de disponibilité. Chaque parcours doit réutiliser Core et être livré avec ses
tests, sans activation fictive.

| Chantier | Avancement vérifié et travail restant |
|---|---|
| Anglais et ewe | Français seul activé. Restent inventaire des textes, ressources de traduction, pluriels/formats, traductions des contenus catalogue et erreurs, tests de navigation et relecture ewe. Variante ewe et relecteur demandés au propriétaire ; réponse non reçue pendant ce lot. |
| Cake Builder | E17 raccorde les gâteaux du catalogue aux options réelles, au message tarifé, au panier, au devis et à la commande existants. E18 ajoute demande manuelle persistée, offre/refus Admin, expiration et acceptation client. E19 ajoute images privées, conversion en commande payable, recette figée, contrôles et réservation stock/capacité. Restent calendrier par créneau, déploiement et validation sur appareils/fournisseur réel. |
| Avis et parrainage | Restent contrats, persistance, droits et parcours Express. Avis à rattacher à une commande livrée du propriétaire, unicité et modération à définir. Parrainage : règles de récompense, éligibilité, anti-auto-parrainage, idempotence et annulations à définir avant toute attribution de crédit. Aucun avis ni crédit fictif activé. |
| Panier collaboratif et paiement partagé | Les sessions de groupe existent ; restent lignes par participant, accès, édition concurrente, clôture, devis commun, contributions et traitement des paiements partiels/expirés/remboursés. Production seulement après couverture confirmée du montant exigible. |
| Commandes automatiques et facturation récurrente | Restent consentement explicite, calendrier/fuseau, revalidation prix/stock/adresse, exécution idempotente, suspension et reprise après échec. Fournisseur et contrat de prélèvement récurrent à vérifier ; ne pas réutiliser une autorisation de paiement ponctuel comme mandat. |
| Voix | Restent capture avec permission, transcription réelle, gestion réseau/erreurs, choix du fournisseur et de la rétention audio. L'interprétation textuelle existante doit recevoir la transcription et demander confirmation avant toute mutation du panier ou paiement. |

Le fournisseur de paiements partagés/récurrents a été demandé au propriétaire.
CinetPay reste l'intégration de paiement ponctuel existante ; aucune capacité
de récurrence ou de paiement partagé n'est présumée.

## E17 — gâteaux du catalogue, portée exacte

- Seuls les produits reçus de Core avec `metadata.cakeBuilder` sont proposés.
- Les groupes et options existants sont utilisés par le configurateur commun ;
  les règles de dépendance, disponibilité et min/max restent appliquées.
- Le message est lié à l'option payante configurée par le catalogue, transmis
  comme `cake.message`, conservé au rechargement et visible dans le résumé et l’historique des commandes.
- Les limites de texte et les compositions nécessitant un devis manuel sont
  contrôlées avant soumission ; Core reste autoritaire.
- La date est choisie au checkout, transmise en UTC, et Core vérifie délai,
  livraison et fenêtre maximale. « Au plus vite » est masqué pour ces articles.
- Aucun identifiant de produit de démonstration ni prix local n'est utilisé
  comme base d'une commande réelle.

Les créations complexes passent désormais par E18/E19 : proposition avec recette vérifiée, puis commande payable et images privées. Aucun catalogue de développement n'est modifié par ce lot.

Validation et limites détaillées : `docs/PROJECT_STATE.md`, lot E17.


## E18 — demandes et propositions manuelles

Express → Mes devis ; Admin → Assistance → Devis gâteau. Demande textuelle,
date souhaitée, proposition tarifée hors livraison ou refus motivé, acceptation
explicite du propriétaire avant expiration. Droits catalog.read/catalog.write et
périmètre cuisine. Reprise avec clé d’idempotence et version, protection contre
les réponses tardives d’un autre compte/contexte.

L’acceptation n’est ni une commande, ni une réservation, ni un paiement.
Contrat, limites et migration : [CAKE_MANUAL_QUOTES.md](api/CAKE_MANUAL_QUOTES.md).
Les cinq autres chantiers restent inchangés.


## E19 — commande payable et images privées

Mes devis permet de choisir l'adresse, vérifier le total serveur et créer une
commande via le flux de paiement/reprise existant. Une seule commande par devis,
recette/allergènes figés, stock produit/ingrédients réservé atomiquement et capacité
courante contrôlée. Images PNG/JPEG privées, trois maximum, liens de lecture 120 s.
Les anciens devis sans recette figée nécessitent une nouvelle proposition.
Le calendrier futur par créneau et les validations mobiles/fournisseur demeurent
ouverts. Contrat et migration : [CAKE_MANUAL_QUOTES.md](api/CAKE_MANUAL_QUOTES.md).
