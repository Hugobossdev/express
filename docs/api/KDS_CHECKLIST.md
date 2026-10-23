# KDS — articles préparés et contrôle final

Extension du 18 octobre : les nouveaux tickets suivent le [schéma 2 et les étapes par poste](KDS_PRODUCTION_STEPS.md). Le présent document décrit le contrat initial de schéma 1, toujours pris en charge pour l’historique.

Tranche initiale du lot 3 (18 octobre 2026) : un poste `PREPARATION`, un élément requis par ligne commandée (avec sa quantité entière), puis contrôle final physique déclaré par l’opérateur. Aucun routage multi-postes ni progression partielle de quantité n’est implémenté dans cette tranche.

## Contrat et invariants

`GET /api/v1/admin/kds/tickets` expose `checklistVersion` et `checklist`, nullable pour les tickets historiques. La checklist de schéma 1 contient les lignes immuables `index`, `productId`, `name`, `quantity`, `station`, et leurs `completedAt` / `completedBy`. Le ticket porte `checkedAt` / `checkedBy` dans la checklist pour le contrôle final.

Le démarrage normal du ticket génère les lignes à partir de `Order.items`, jamais depuis le catalogue courant. Un snapshot manquant/invalide bloque le démarrage. Le contrôle couvre les articles, quantités, options et consignes affichés à l’opérateur ; il ne certifie pas automatiquement une inspection physique ou l’absence de contamination.

`POST /api/v1/admin/kds/tickets/:id/checklist`, rôle Admin/Staff avec `production.write`, cuisine autorisée, `Idempotency-Key` UUID :

```json
{"action":"complete_line","expectedVersion":1,"lineIndex":0}
```

- `initialize` : uniquement ticket historique PREPARING avec checklist nulle/version 0 ; aucun reset de progression.
- `complete_line` : termine toute la quantité de la ligne indexée ; acteur et date calculés serveur.
- `verify` : enregistre le contrôle final, seulement si toutes les lignes sont terminées ; `lineIndex` absent.

Réponse 201 : ticket actualisé dans l’enveloppe `data`. Une action réussie incrémente la version. Rejeu avec même clé/contenu : résultat initial sans second effet. Version obsolète, article déjà terminé, contrôle prématuré ou ticket terminal : 409 ; corps invalide : 400 ; mauvais rôle/permission/cuisine : 403. Les mutations sont sérialisables, et les réponses perdues peuvent être reprises par l’intention `kds.checklist` existante au même titre que les autres actions Admin.

Les routes historiques `POST /kds/tickets/:id/complete` et `POST /orders/:id/ready` exigent toutes deux la checklist cohérente et le contrôle final enregistré. Aucune voie alternative n’autorise READY sans ces prérequis. Aucun changement des quatre machines à états ou de la consommation des stocks.

Chaque mutation persiste un OrderEvent, l’audit et l’outbox `production.checklist.updated` dans la transaction. Le payload contient orderId, kitchenId, ticketId, action, lineIndex éventuel et checklistVersion. Cet événement indique un avancement de checklist ; il ne déclare pas la commande prête.

## Migration et déploiement

Migration additive `20261017233000_production_checklist` : colonnes JSONB nullable `checklist`, entier `checklistVersion` initialisé à 0 et contrainte de version non négative. Aucun ticket existant n’est réécrit ou auto-certifié. Les tickets QUEUED sont initialisés au démarrage ; les PREPARING historiques doivent l’être explicitement dans Admin ; les READY/terminaux conservent leur état et sont indiqués comme historiques sans contrôle enregistré.

Avant application hors test : sauvegarde PostgreSQL vérifiée et inventaire des tickets ouverts ; déployer migration, backend et Admin ensemble pendant une fenêtre maîtrisée. Un ancien Admin ne peut plus terminer directement une préparation sans checklist. Le rollback applicatif doit conserver ce garde-fou : ne pas réintroduire un backend autorisant READY sans contrôle. En cas de problème, suspendre les nouvelles actions cuisine et corriger en avant ; conserver les colonnes et données de progression. Ne supprimer les colonnes qu’après sauvegarde et procédure de restauration validée, jamais automatiquement. Aucune migration de développement/production n’est implicite dans les tests isolés.

## Limites et suite

Le même opérateur autorisé peut préparer et contrôler : aucune règle à deux personnes n’a été adoptée. Pas de réouverture d’élément, annulation partielle, poste spécialisé, transfert de poste ni étape recette configurable. Ces extensions demandent des transitions et une migration versionnée du schéma de checklist. Les tickets historiques déjà READY ne sont pas rétroactivement contrôlés. Les résultats de tests exécutés figurent dans `docs/PROJECT_STATE.md`.
