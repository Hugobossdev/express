# Ajout au panier « Idées selon mon budget » — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** le bouton « Ajouter » de « Idées selon mon budget » suit le même chemin d'ajout que le reste de l'app.

**Architecture :** `_addProduct` (feature_pages.dart) délègue à `QuickAddSheet.show`, qui gère déjà épuisé, gâteau, configurateur, choix obligatoire et tailles.

**Tech Stack :** Flutter, provider, go_router, flutter_test.

**Spec :** `docs/superpowers/specs/2026-11-20-ajout-panier-budget-design.md`

## Global Constraints
- Ne pas dupliquer les règles d'ajout ; un seul chemin : `QuickAddSheet.show(BuildContext, Product)`.
- Textes en français ; aucun changement de contrat API.

## Review Focus
- Produit à tailles sans personnalisation → fenêtre de choix, rien d'ajouté avant validation (test de la tâche 1).
- Produit épuisé ou gâteau → couverts par `QuickAddSheet.show` lui-même ; les 4 recommandations du faux dépôt (budget 5000) ne contiennent ni l'un ni l'autre, pas de test dédié ici.

---

### Task 1 : `_addProduct` délègue à `QuickAddSheet.show`

**Files :**
- Modify : `lib/features/upcoming/feature_pages.dart:1008-1040` (`_addProduct`) et son appel ligne ~718 (commande vocale, argument `quantity` retiré)
- Test : `test/navigation_test.dart` (réutilise `mountApp`)

**Interfaces :**
- Consomme : `QuickAddSheet.show(BuildContext context, Product product) → Future<void>` (`lib/features/cart/quick_add_sheet.dart`).
- Produit : `Future<void> _addProduct(BuildContext context, Product product)`.

- [ ] **Step 1 : tests en échec** dans `test/navigation_test.dart`
  - `budget ideas open the size picker instead of adding directly` : `mountApp(tester, AppRoutes.aiAssistant)`, défiler jusqu'à la tuile « Brochettes » (`p_brochettes`, 2 tailles), taper son « Ajouter » → `find.byType(QuickAddSheet)` trouve un widget ; `CartController.count == 0`.
- [ ] **Step 2 :** `flutter test test/navigation_test.dart` → le nouveau test échoue (ajout direct au panier, pas de fenêtre).
- [ ] **Step 3 :** corps de `_addProduct` remplacé par `QuickAddSheet.show(context, product)` ; import de `quick_add_sheet.dart` ; retirer l'argument `quantity` de l'appel de la commande vocale.
- [ ] **Step 4 :** `flutter test test/navigation_test.dart` → PASS ; puis `flutter analyze` (0 erreur/warning) et `flutter test` (0 échec).
- [ ] **Step 5 :** mettre à jour `docs/PROJECT_STATE.md`, puis commit
  ```bash
  git add lib/features/upcoming/feature_pages.dart test/navigation_test.dart docs/
  git commit -m "fix(express): ajout au panier des idées budget via l'ajout rapide"
  ```
