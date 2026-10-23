# KDS 3B — étapes ordonnées et postes de recette

18 octobre 2026. Extension de [la checklist et du contrôle final](KDS_CHECKLIST.md), dans le backend central et Admin Flutter Web.

## Configuration et source de vérité

Les routes existantes de création/édition des recettes acceptent `productionSteps`, une liste ordonnée de zéro à douze objets. Chaque objet contient uniquement `station` (code de 1 à 32 caractères, majuscules, chiffres et underscore, première lettre alphabétique) et `label` (action de 1 à 120 caractères). Une liste vide signifie l’étape par défaut `PREPARATION / Préparer`. Un champ omis lors d’une édition conserve le plan existant. Une édition qui fournit ce champ exige `expectedVersion` ; une version dépassée est refusée. Les permissions de recettes et le périmètre cuisine existants restent applicables.

```json
{
  "productionSteps": [
    {"station":"CUISSON","label":"Cuire"},
    {"station":"DRESSAGE","label":"Assembler"},
    {"station":"EMBALLAGE","label":"Emballer"}
  ],
  "expectedVersion": 1
}
```

L’éditeur Admin permet d’ajouter, déplacer, corriger et retirer des étapes avant sauvegarde de la recette. Les codes désignent des postes opérationnels ; aucun référentiel distinct de postes ni droit par poste n’est ajouté.

Le backend calcule le plan depuis les recettes lors du devis, sans accepter le plan transmis par un client. `snapshot.items[].productionSteps` est copié dans `Order.items`. Avant création de commande, un changement de liste/poste/libellé impose un nouveau devis. Une ancienne proposition sans plan reste compatible avec la préparation par défaut ; un nouveau plan personnalisé exige un devis renouvelé. Après création, le travail KDS vient exclusivement du snapshot de commande ; les modifications de recette ultérieures ne changent pas ses tâches.

Le contrôle des ingrédients compare désormais les empreintes canoniques des données, pour tolérer le réordonnancement des clés d’objets JSONB sans accepter une modification réelle de quantité ou d’ingrédient. L’ordre des listes et les valeurs restent significatifs.

## Checklist de schéma 2

Les nouveaux tickets démarrés ou initialisés portent `schemaVersion: 2`. Chaque ligne garde son identité, sa quantité entière et ses marqueurs de complétion, et ajoute `steps[]` : index, station, label, completedAt, completedBy. Le champ station de ligne désigne le premier poste ; les postes de travail de chaque étape figurent dans steps. Une ligne n’est terminée que lorsque sa dernière étape est terminée. Chaque étape exige toutes les précédentes de la même ligne ; des articles distincts peuvent avancer indépendamment. Le contrôle final et les deux routes READY restent bloqués tant qu’une ligne requise n’est pas terminée et contrôlée.

La route `/api/v1/admin/kds/tickets/:id/checklist` et l’intention `kds.checklist` ajoutent :

```json
{"action":"complete_step","lineIndex":0,"stepIndex":1,"expectedVersion":2}
```

`stepIndex` est obligatoire uniquement pour `complete_step` (0 à 11). Les autres actions le refusent. `complete_line` reste compatible avec les tickets de schéma 1 et les lignes à une seule étape ; il ne permet pas de contourner un plan multi-étapes. Date/acteur sont calculés serveur, dans la transaction sérialisable avec version attendue, reçu d’idempotence, audit, OrderEvent et outbox. Le payload `production.checklist.updated` ajoute stepIndex si applicable. Les droits restent `production.write` dans la cuisine autorisée.

## Historique, migration et retour arrière

La migration additive `20261018010000_recipe_production_steps` ajoute Recipe.productionSteps (JSONB non nul, défaut []). Elle ne réécrit ni commande ni ticket existant. Les schémas 1 et 2 sont lus et validés. Les tickets de schéma 1 peuvent finir selon leur contrat initial ; `action: upgrade` les convertit explicitement au schéma 2, avec expectedVersion et clé d’idempotence, en préservant les dates/acteurs, lignes terminées et éventuel contrôle final. Aucun reset ni auto-certification. Une nouvelle tentative de conversion avec une autre clé est refusée ; un rejeu avec la même clé retourne le même reçu.

Avant déploiement hors test : sauvegarde PostgreSQL vérifiée, inventaire des tickets actifs et interruption maîtrisée des mutations cuisine ; déployer migration/backend/Admin de manière coordonnée. Éviter plusieurs versions actives du backend pendant l’activation des plans personnalisés. Le rollback ne doit pas réintroduire un lecteur/écrivain limité au schéma 1 ; conserver les colonnes, snapshots et checklists, suspendre les mutations concernées et corriger en avant. Ne pas supprimer les données d’étapes pour rendre un ancien binaire compatible. Les migrations de test n’appliquent rien aux bases de développement/production.

## Limites

Séquence linéaire par ligne et quantité entière ; aucun DAG, branche conditionnelle par option, préparation partielle, annulation partielle, réouverture, transfert, affectation de personne ou permission par poste. Le KDS affiche les étapes et leurs postes dans chaque ticket ; il ne constitue pas encore une file globale filtrée par poste. Les longues instructions de recette ne deviennent pas implicitement des étapes structurées. Contrôle physique déclaré par un opérateur autorisé, sans règle obligatoire à deux personnes. La recette visuelle réelle et les appareils restent distincts des tests Flutter avec doubles et de l’intégration HTTP/DB. Voir PROJECT_STATE.md pour les résultats exécutés.
