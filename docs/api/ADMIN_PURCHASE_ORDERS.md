# Admin A3 — Création et réception des bons d’achat

18 octobre 2026. Admin Flutter Web dans `admin/`, Core API central inchangé pour la création/réception directe.

## Parcours

Dans Cuisines/Fournisseurs/Achats, choisir Achats et une cuisine puis Nouveau bon d’achat. Choisir un fournisseur actif et une ou plusieurs lignes distinctes : ingrédient de cette cuisine, quantité dans son unité de stock et coût unitaire XOF entier. Limites du contrat conservées : 1 à 100 lignes, quantité 1 à 100000000, coût 0 à 100000000. Le serveur valide les références, les doublons et les montants, puis fige les libellés/unités/coûts et calcule le total.

La création n’ajoute aucun stock. Les lignes et le total serveur sont consultables dans la liste des bons. L’action existante Réceptionner la totalité demande un motif et ajoute les mouvements audités, avec coût moyen pondéré. Aucune réception partielle, paiement fournisseur, annulation d’achat ou modification du bon n’est ajoutée par ce lot.

## Reprise persistante

`purchase.create` complète les opérations autorisées de POST `/api/v1/admin/mutation-intents`. Pour cette seule opération, `resourceId` est l’identifiant de la cuisine, puisqu’aucun bon n’existe encore. `kitchenId`, `resourceId` et `payload.kitchenId` doivent désigner la même cuisine active autorisée. Payload : `{ kitchenId, supplierId, items: [{ ingredientId, quantity, unitCostMinor }] }`, validé par le DTO existant PurchaseOrderDto.

L’exécution délègue au service de création existant en conservant la clé de l’intention ; aucun second service de stock ni nouvelle route concurrente. Le reçu contient le bon créé, dont l’identifiant est distinct de celui de la cuisine. Une seule intention active par acteur et cuisine est admise pour cette création. Tant qu’elle est incertaine, reprendre/vérifier cette intention dans le registre ; ne pas changer son contenu ni créer un nouveau bon supposé remplacer la première tentative. Les achats terminés peuvent être suivis de nouveaux bons avec une nouvelle intention explicite.

Permission serveur `purchases.write`, rôle ADMIN ou STAFF selon les contrôles existants et périmètre cuisine. Le formulaire Flutter est réservé au rôle ADMIN avec `purchases.write` et `inventory.read`, car la lecture des fournisseurs reste réservée à ADMIN par le contrat existant. Le profil métier achats sur compte ADMIN peut utiliser le formulaire ; aucun élargissement des droits STAFF n’a été fait. Réception et consultation existantes conservent leurs droits.

## Vérifications

- Tests backend de reprise : création, refus cuisine tierce/profil lecture seule, validation quantités/coûts, cuisine inactive, contenu immuable et reprise après perte de reçu sans second effet.
- Tests Flutter : soumission par le registre, contenu entier/cuisine, fournisseurs inactifs exclus, erreur incertaine avec saisie figée. Doubles HTTP explicites.
- Intégration PostgreSQL/Redis/HTTP : création et rejeu identiques, stock inchangé avant réception, modification du payload refusée, STAFF autre cuisine refusé, réception rejouable mais seconde réception distincte refusée, mouvement unique et audit de création unique. Nettoyage limité aux UUID du run, aucune réinitialisation.
- OpenAPI/types régénérés. Aucune migration ni nouvelle dépendance. Backend à déployer avant l’Admin qui envoie `purchase.create`. Un ancien backend refuse cette opération au lieu de créer hors reprise. Ne pas retirer sa prise en charge tant que des intentions actives existent.

Résultats datés dans PROJECT_STATE.md. Recette réelle du formulaire dans le navigateur et avec profils reste ouverte ; aucun règlement fournisseur réel effectué.

Complément du 18 octobre : références supprimées/inactives effacées au rechargement ; enregistrement bloqué tant que le chargement des choix n’a pas réussi. Le vrai client Flutter vérifie maintenant création puis réception dans une base temporaire. Preuves, résultats et limites : [vérification A3](../testing/ADMIN_A3_PURCHASE_VALIDATION.md).

Recette navigateur nominale réalisée ensuite sur deux profils synthétiques : création → réception totale, quantité 0 puis 3 et un seul mouvement ; consultation auditeur sans création. Les lignes ont désormais des libellés français. La recherche achats non appliquée par le serveur est retirée de cette interface ; aucun contrat de recherche effectif supprimé. Voir [preuves et limites de recette](../testing/ADMIN_A3_BROWSER_2026-10-18.md).
