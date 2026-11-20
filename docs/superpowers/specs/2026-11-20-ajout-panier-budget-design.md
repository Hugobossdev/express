# Ajout au panier depuis « Idées selon mon budget » — design court

Date : 2026-11-20 · Périmètre : Express CLIENT · Taille : petit changement.

## Intention
Le bouton « Ajouter » de « Idées selon mon budget » (`_addProduct`, `lib/features/upcoming/feature_pages.dart`) ajoute un produit sans taille, sans vérifier la disponibilité, sans ouvrir le Cake Builder pour un gâteau ni le configurateur pour un choix obligatoire. Il doit se comporter comme l'ajout rapide du reste de l'app.

## Objectifs / non-objectifs
- Objectif : même comportement que l'accueil et le catalogue (`QuickAddSheet.show`).
- Non-objectifs : les autres constats de l'audit (préférences alimentaires, code mort, push iOS).
- Anti-objectif : dupliquer les règles d'ajout dans un second endroit.

## Approches
1. **Retenue — déléguer à `QuickAddSheet.show(context, product)`** : un seul chemin d'ajout, déjà testé.
2. Écartée — recopier les contrôles dans `_addProduct` : duplication qui finirait par diverger.

## Décisions
- `_addProduct` délègue à `QuickAddSheet.show`. Validé par le propriétaire le 2026-11-20.
- La commande vocale (désactivée, redirigée vers le compte) perd sa quantité pré-remplie : sans effet client. Choix de l'agent.
- Test : depuis la page, « Ajouter » sur un plat à tailles ouvre la fenêtre de choix sans rien ajouter. Les cas épuisé et gâteau restent couverts par `QuickAddSheet.show` (absents des recommandations du faux dépôt).

## Laissé à l'implémenteur
Forme exacte du test, en réutilisant les fixtures existantes (`test/fixtures`).
