import '../../shared/widgets/data_notices.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/builder_drafts.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/core/state/meal_draft.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/groups/group_scope.dart';
import 'package:miadounou/features/meals/meal_scope.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/choice_tile.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/features/builder/widgets/builder_final_step.dart';
import 'package:miadounou/features/builder/widgets/builder_group_section.dart';
import 'package:miadounou/features/builder/widgets/builder_header.dart';
import 'package:miadounou/features/builder/widgets/budget_line.dart';
import 'package:miadounou/features/builder/widgets/builder_recap.dart';
import 'package:miadounou/features/builder/widgets/plate_preview.dart';
import 'package:miadounou/features/builder/widgets/save_composition_button.dart';
import 'package:miadounou/theme.dart';

/// EX-14 — Food Builder. Multi-step configurator with live price recomputation.
class FoodBuilderPage extends StatelessWidget {
  const FoodBuilderPage({
    super.key,
    required this.productId,
    this.quantity = 1,
    this.variantId,
    this.cartItemId,
    this.compositionId,
    this.groupLineId,
    this.mealLineId,
    this.resume = false,
    this.duplicate = false,
    this.suggestion,
  });

  factory FoodBuilderPage.fromRoute(GoRouterState state) {
    final query = state.uri.queryParameters;
    return FoodBuilderPage(
      productId: state.pathParameters['id'] ?? '',
      variantId: query['variantId'],
      cartItemId: query['cartItemId'],
      compositionId: query['composition'],
      resume: query['reprise'] == '1',
      duplicate: query['copie'] == '1',
      suggestion: switch (state.extra) {
        final BuilderDraft draft => draft,
        _ => null,
      },
      // A hand-edited link cannot ask for more than the stepper allows.
      quantity: (int.tryParse(query['quantity'] ?? '') ?? 1).clamp(1, 20),
    );
  }

  final int quantity;
  final String productId;
  final String? variantId, cartItemId;

  /// Opens this saved composition; the server says which dish it is here.
  final String? compositionId;

  /// Inside a group: the customer's own line to change.
  final String? groupLineId;

  /// Inside a planned meal: the dish to change.
  final String? mealLineId;

  /// Back from signing in: the choices kept by the session.
  final bool resume;

  /// Starts a new plate from the cart line, which stays as it is.
  final bool duplicate;

  /// Choices proposed for a budget, opened on their recap.
  final BuilderDraft? suggestion;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final pending = resume
        ? context.read<SessionController>().pendingComposition
        : null;
    final source = duplicate
        ? context
              .read<CartController>()
              .items
              .where((item) => item.id == cartItemId)
              .firstOrNull
        : suggestion?.item ?? pending;
    final kept = source?.productId == productId ? source : null;
    final product =
        catalog.byId(productId) ??
        (kept?.offerId == null
            ? null
            : catalog.products
                  .where((p) => p.offerId == kept!.offerId)
                  .firstOrNull);

    if (catalog.state == LoadState.loading || catalog.state == LoadState.idle) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Compose ton plat')),
        body: const Padding(
          padding: EdgeInsets.all(AppSpacing.m),
          child: CatalogSkeleton(itemCount: 3),
        ),
      );
    }
    if (catalog.state == LoadState.error) {
      return Scaffold(
        appBar: AppBar(title: const Text('Personnalisation')),
        body: AppStateMessage(
          icon: Icons.wifi_off,
          title: 'Catalogue indisponible',
          message: 'La composition ne peut pas être chargée. Tes articles restent dans le panier.',
          actionLabel: 'Réessayer',
          onAction: catalog.load,
        ),
      );
    }
    if (compositionId case final id?) {
      return _CompositionLoader(
        key: ValueKey('$id:${catalog.kitchenId}'),
        id: id,
        kitchenId: catalog.kitchenId,
      );
    }
    if (product?.isCake == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(AppRoutes.configure(product!, variantId: variantId));
        }
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Inside a group, dishes go to the group and never to the personal cart.
    final group = context.watch<GroupController?>();
    final line = group?.group?.me.lines
        .where((line) => line.id == groupLineId)
        .firstOrNull;
    final meal = context.watch<MealDraft?>();
    final editing =
        (cartItemId != null && !duplicate) ||
        groupLineId != null ||
        mealLineId != null;
    final CartItem? original = groupLineId != null
        ? line?.item
        : mealLineId != null
        ? meal?.dishes.where((dish) => dish.id == mealLineId).firstOrNull
        : cartItemId == null || duplicate
        ? null
        : context
              .read<CartController>()
              .items
              .where(
                (item) => item.id == cartItemId && item.productId == productId,
              )
              .firstOrNull;
    if (product == null && kept != null) {
      return const _NotServedHere(unsaved: true);
    }
    if (product == null ||
        (!editing &&
            kept == null &&
            product.modifierGroups.isEmpty &&
            product.variants.isEmpty &&
            product.removableIngredients.isEmpty) ||
        (editing && original == null)) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Compose ton plat')),
        body: AppStateMessage(
          icon: Icons.tune,
          title: 'Composition indisponible',
          message: editing
              ? 'Cet article a changé. Rouvre-le depuis le ${meal != null
                    ? 'repas'
                    : group == null
                    ? 'panier'
                    : 'groupe'}.'
              : 'Ce plat ne propose pas de personnalisation.',
          actionLabel: meal != null
              ? 'Ma semaine'
              : group == null
              ? 'Voir le catalogue'
              : 'Voir le groupe',
          onAction: () => context.go(
            meal != null
                ? AppRoutes.mealWeek
                : group == null
                ? AppRoutes.explore
                : '${AppRoutes.group}/${group.id}',
          ),
        ),
      );
    }

    return _BuilderHost(
      key: ValueKey(
        '$productId:$variantId:$cartItemId:$groupLineId:$mealLineId',
      ),
      // Only a plate for the customer's own cart is kept between visits.
      drafts: group == null && meal == null
          ? context.read<BuilderDrafts?>()
          : null,
      resumable: kept == null,
      variantId: variantId,
      cartItemId: original == null ? null : cartItemId,
      productId: product.id,
      create: (draft) =>
          FoodBuilderController(
            product,
            variantId: variantId,
            initialItem: original,
            savedItem: draft?.item ?? kept,
            budget: draft?.budget ?? suggestion?.budget,
            step: (draft ?? suggestion)?.step,
            lostRemovals: draft?.lostRemovals ?? const [],
            droppedChoices: draft?.droppedChoices ?? const [],
          )..setQuantity(
            duplicate
                ? 1
                : draft != null && draft.lineQuantity != original?.quantity
                ? original!.quantity
                : (draft?.item ?? kept ?? original)?.quantity ?? quantity,
          ),
      child: _BuilderView(groupLine: line),
    );
  }
}

/// Owns the controller, and keeps the choices under way on the phone.
class _BuilderHost extends StatefulWidget {
  const _BuilderHost({
    super.key,
    required this.create,
    required this.child,
    required this.productId,
    required this.resumable,
    this.drafts,
    this.variantId,
    this.cartItemId,
  });
  final FoodBuilderController Function(BuilderDraft? draft) create;
  final Widget child;
  final String productId;
  final String? variantId, cartItemId;
  final BuilderDrafts? drafts;

  /// False when the page opens on choices of its own (a copy, a suggestion).
  final bool resumable;

  @override
  State<_BuilderHost> createState() => _BuilderHostState();
}

class _BuilderHostState extends State<_BuilderHost> {
  late FoodBuilderController _builder;
  bool _resumed = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.resumable
        ? widget.drafts?.find(widget.productId, cartItemId: widget.cartItemId)
        : null;
    // A link to another variant is a new wish, not the draft.
    final wanted =
        widget.cartItemId != null ||
        widget.variantId == null ||
        widget.variantId == draft?.item.variantId;
    _open(wanted ? draft : null);
  }

  void _open(BuilderDraft? draft) {
    _resumed = draft != null;
    _builder = widget.create(draft)..addListener(_keep);
  }

  void _keep() {
    final b = _builder;
    if (b.submitting) return;
    widget.drafts?.save(
      BuilderDraft(
        item: b.draftItem(),
        step: b.stepIndex,
        cartItemId: widget.cartItemId,
        lineQuantity: b.original?.quantity,
        budget: b.budget,
        lostRemovals: b.needsRemovalConfirmation ? b.lostRemovals : const [],
        droppedChoices: b.droppedChoices,
      ),
    );
  }

  void _restart() {
    final old = _builder;
    setState(() => _open(null));
    widget.drafts?.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _builder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    key: ObjectKey(_builder),
    value: _builder,
    child: _Resumed(
      restart: _resumed ? _restart : null,
      child: AccessibleActions(child: widget.child),
    ),
  );
}

/// Tells the view its choices come from an earlier visit.
class _Resumed extends InheritedWidget {
  const _Resumed({required this.restart, required super.child});
  final VoidCallback? restart;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Resumed>()?.restart;

  @override
  bool updateShouldNotify(_Resumed old) => restart != old.restart;
}

/// Reads a saved composition in the dishes of the current kitchen, then opens
/// it on its recap.
class _CompositionLoader extends StatefulWidget {
  const _CompositionLoader({
    super.key,
    required this.id,
    required this.kitchenId,
  });
  final String id;
  final String? kitchenId;
  @override
  State<_CompositionLoader> createState() => _CompositionLoaderState();
}

class _CompositionLoaderState extends State<_CompositionLoader> {
  late Future<SavedComposition> _composition = _read();

  Future<SavedComposition> _read() => context
      .read<CompositionsRepository>()
      .open(widget.id, kitchenId: widget.kitchenId);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _composition,
    builder: (context, snapshot) {
      final saved = snapshot.data;
      if (snapshot.connectionState != ConnectionState.done || saved == null) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Ta composition')),
          body:
              snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasError
              ? AppStateMessage(
                  icon: Icons.wifi_off,
                  title: 'Composition indisponible',
                  message: userErrorMessage(snapshot.error!),
                  actionLabel: 'Réessayer',
                  onAction: () => setState(() {
                    _composition = _read();
                  }),
                )
              : const Padding(
                  padding: EdgeInsets.all(AppSpacing.m),
                  child: CatalogSkeleton(itemCount: 3),
                ),
        );
      }
      final product = context.read<CatalogController>().byId(
        saved.item.productId,
      );
      if (!saved.served || product == null) return const _NotServedHere();
      return ChangeNotifierProvider(
        create: (_) => FoodBuilderController(product, savedItem: saved.item),
        child: AccessibleActions(child: _BuilderView(composition: saved)),
      );
    },
  );
}

class _NotServedHere extends StatelessWidget {
  const _NotServedHere({this.unsaved = false});

  /// Choices a guest had not saved yet.
  final bool unsaved;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Ta composition')),
    body: AppStateMessage(
      icon: Icons.location_off_outlined,
      title: 'Plat indisponible ici',
      message: unsaved
          ? 'Ce plat n’est pas proposé pour ton adresse. Ta composition n’a pas été enregistrée : choisis une autre adresse pour la retrouver.'
          : 'Ce plat n’est pas proposé pour ton adresse. Tes compositions enregistrées sont conservées.',
      actionLabel: unsaved ? 'Changer d’adresse' : 'Voir le catalogue',
      onAction: () => unsaved
          ? context.push('${AppRoutes.addresses}?choix=1')
          : context.go(AppRoutes.explore),
    ),
  );
}

class _BuilderView extends StatefulWidget {
  const _BuilderView({this.composition, this.groupLine});
  final SavedComposition? composition;
  final GroupLine? groupLine;

  @override
  State<_BuilderView> createState() => _BuilderViewState();
}

class _BuilderViewState extends State<_BuilderView> {
  /// What the next save updates; follows each accepted version.
  late SavedComposition? _composition = widget.composition;

  /// The line as it was opened: a change made meanwhile on another device must
  /// be refused, not silently replaced.
  late final GroupLine? _groupLine;

  @override
  void initState() {
    super.initState();
    _groupLine = widget.groupLine;
  }

  Future<void> _sendToGroup(
    GroupController group,
    FoodBuilderController b,
  ) async {
    if (b.submitting || !b.isComplete) return;
    b.setSubmitting(true);
    final item = b.buildCartItem();
    final line = _groupLine;
    final Object? refusal;
    if (line == null) {
      final added = await addToGroup(context, group, item);
      refusal = added ? null : false;
    } else {
      refusal = await sendToGroup(
        context,
        () => group.update(line, item),
        done: 'Plat modifié',
      );
    }
    if (!mounted) return;
    b.setSubmitting(false);
    // A line changed elsewhere is read again in the group; any other refusal
    // leaves the choices on screen.
    final changed =
        refusal is ApiException &&
        const {'GROUP_LINE_CHANGED', 'GROUP_LINE_GONE'}.contains(refusal.code);
    if (refusal != null && !changed) return;
    context.canPop()
        ? context.pop()
        : context.go('${AppRoutes.group}/${group.id}');
  }

  /// One key per group, so a missing choice can be scrolled into view.
  final _groupKeys = <String, GlobalKey>{};
  GlobalKey _keyOf(String groupId) =>
      _groupKeys.putIfAbsent(groupId, GlobalKey.new);

  Future<void> _addToCart(BuildContext context, FoodBuilderController b) async {
    final group = context.read<GroupController?>();
    if (group != null) return _sendToGroup(group, b);
    final meal = context.read<MealDraft?>();
    if (meal != null) {
      if (!b.isComplete) return;
      final item = b.buildCartItem();
      if (b.original case final before?) {
        meal.replace(before.id, item);
      } else if (!addToMeal(context, meal, item)) {
        return;
      }
      return context.pop();
    }
    if (b.submitting ||
        !b.isComplete ||
        !context.read<CatalogController>().canOrder) {
      return;
    }
    b.setSubmitting(true);
    final item = b.buildCartItem();
    final drafts = context.read<BuilderDrafts?>();
    final cart = context.read<CartController>();
    final router = GoRouter.of(context);
    var added = false;
    try {
      if (context.read<SessionController>().isAuthenticated) {
        await context.read<PricingRepository>().validateCustomization(item);
      }
      if (b.original != null) {
        await cart.replaceItem(b.original!, item);
      } else {
        await cart.addItem(item);
      }
      HapticFeedback.lightImpact();
      added = true;
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            userErrorMessage(
              error,
              fallback: 'Impossible de valider la composition. Réessaie dans un instant.',
            ),
          ),
        ),
      );
      return;
    } finally {
      // Once added, the page closes: unlocking it would let a second tap add
      // the plate again and would keep its choices as a draft.
      if (context.mounted && !added) b.setSubmitting(false);
      // The single draft may belong to another plate.
      if (added &&
          drafts?.find(b.product.id, cartItemId: b.original?.id) != null) {
        drafts!.clear();
      }
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.read<SessionController>().isAuthenticated
              ? (b.original == null
                    ? '${b.product.name} personnalisé ajouté au panier'
                    : 'Composition mise à jour')
              : 'Composition ajoutée. Le prix et la disponibilité seront validés après connexion.',
        ),
        persist: false,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Panier',
          textColor: Colors.white,
          onPressed: () => router.go(AppRoutes.cart),
        ),
      ),
    );
    context.go(AppRoutes.cart);
  }

  static const _changes = '#changes';

  /// The plate leaves room to the choices once they are scrolled.
  final _scrolled = ValueNotifier(false);
  int? _shownStep;

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    // Two thresholds: shrinking the plate must not bring it back.
    if (n.metrics.pixels > 24) _scrolled.value = true;
    if (n.metrics.pixels <= 0) _scrolled.value = false;
    return false;
  }

  void _editGroup(FoodBuilderController b, String groupId) {
    final step = stepOfGroup(b, groupId);
    if (step == null) return;
    b.goTo(step);
    _scrollTo(groupId);
  }

  void _scrollTo(String id) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keyOf(id).currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.05,
        duration: reduce ? Duration.zero : AppMotion.base,
        curve: AppMotion.enter,
      );
    });
    // Nothing else may be redrawing: ask for the frame that scrolls.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Leads to the first choice that still blocks: its step, then the group
  /// itself scrolled into view. Only moves; the engine decides validity.
  void _guide(FoodBuilderController b) {
    HapticFeedback.lightImpact();
    if (!b.variantSatisfied) {
      b.goTo(0);
      return;
    }
    for (final s in b.steps) {
      final g = s.groups.where((g) => !b.groupSatisfied(g)).firstOrNull;
      if (g == null) continue;
      if (s.index != b.stepIndex) b.goTo(s.index);
      _scrollTo(g.id);
      return;
    }
    if (b.needsRemovalConfirmation) _scrollTo(_changes);
  }

  Widget _withPlate(Widget? plate, Widget choices) => plate == null
      ? choices
      : Column(
          children: [
            plate,
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: choices,
              ),
            ),
          ],
        );

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final group = context.watch<GroupController?>();
    final meal = context.watch<MealDraft?>();
    final personal = group == null && meal == null;
    final steps = b.steps;
    final step = steps[b.stepIndex];
    final first = b.stepIndex == 0;
    final formula = b.product.isFormula;
    final media = MediaQuery.of(context);
    final cramped =
        media.size.height < 560 ||
        media.viewInsets.bottom > 0 ||
        media.textScaler.scale(1) > 1.4;
    if (_shownStep != b.stepIndex) {
      _shownStep = b.stepIndex;
      _scrolled.value = false;
    }
    final restart = _Resumed.of(context);
    final provenance = ProvenanceNotice(provenance: b.product.provenance);
    // Read first on the opening and closing steps; in between, the choices
    // come first and the same notice follows them.
    final noticeFirst = first || step.groups.isEmpty;
    // What this step still needs, said next to the action.
    final missing = b.isLastStep || b.canContinue
        ? null
        : !b.variantSatisfied
        ? 'Choisis une variante disponible.'
        : step.groups
              .where((g) => !b.groupSatisfied(g))
              .map(b.requirementOf)
              .firstOrNull;
    final canOrder =
        context.watch<CatalogController>().canOrder &&
        !context.watch<CartController>().busy;

    final VoidCallback? onPrimary;
    if (b.submitting) {
      onPrimary = null;
    } else if (!b.isLastStep) {
      onPrimary = b.canContinue
          ? () {
              HapticFeedback.selectionClick();
              b.next();
            }
          : () => _guide(b);
    } else if (b.isComplete) {
      onPrimary = canOrder ? () => _addToCart(context, b) : null;
    } else {
      onPrimary = b.product.available ? () => _guide(b) : null;
    }
    final primaryLabel = !b.isLastStep
        ? (b.canContinue ? 'Continuer' : 'Complète cette étape')
        : b.submitting
        ? 'Enregistrement…'
        : b.isComplete
        ? (b.original == null
              ? (meal != null
                    ? 'Ajouter au repas'
                    : group == null
                    ? 'Ajouter au panier'
                    : 'Ajouter au groupe')
              : 'Enregistrer la composition')
        : b.product.available
        ? 'Compléter mes choix'
        : 'Produit indisponible';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          b.original == null ? 'Compose ton plat' : 'Modifier ton plat',
        ),
        leading: IconButton(
          tooltip: 'Fermer',
          icon: const Icon(Icons.close),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        actions: [
          if (personal &&
              b.original == null &&
              widget.composition == null &&
              context.watch<SessionController>().isAuthenticated)
            IconButton(
              tooltip: 'Mes compositions',
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: () => context.push(AppRoutes.compositions),
            ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(50),
          child: Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.m, 0, AppSpacing.m, 6),
            child: BuilderProgress(),
          ),
        ),
      ),
      body: AbsorbPointer(
        absorbing: b.submitting,
        // Each step enters once; coming back to a step restores its scroll.
        child: _withPlate(
          formula
              ? ValueListenableBuilder(
                  valueListenable: _scrolled,
                  builder: (_, scrolled, _) => PlatePreview(
                    compact: cramped || scrolled,
                    onTapGroup: (id) => _editGroup(b, id),
                  ),
                )
              : null,
          EntranceGroup(
            trigger: b.stepIndex,
            child: ListView(
              key: PageStorageKey<String>('builder-step-${b.stepIndex}'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                AppSpacing.m,
                AppSpacing.m,
                AppSpacing.xl,
              ),
              children: [
                if (group?.group case final shared?) ...[
                  AppNotice(
                    icon: Icons.groups_outlined,
                    message: 'Pour le groupe « ${shared.name} »',
                  ),
                  const SizedBox(height: AppSpacing.m),
                ],
                if (restart != null) ...[
                  const AppNotice(
                    icon: Icons.history,
                    message: 'On a retrouvé ta composition en cours.',
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: restart,
                      child: const Text('Recommencer'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s),
                ],
                if (first) ...[
                  EntranceItem(index: 0, child: ProductHero(photo: !formula)),
                  const SizedBox(height: AppSpacing.l),
                ] else if (!b.isLastStep && !formula) ...[
                  const EntranceItem(index: 0, child: CompositionStrip()),
                  const SizedBox(height: AppSpacing.l),
                ],
                if (first && b.product.variants.isNotEmpty) ...[
                  Semantics(
                    header: true,
                    child: Text('Variante', style: t.titleLarge),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  for (final variant in b.product.variants)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s),
                      child: ChoiceTile(
                        title: variant.label,
                        selected: b.variant?.id == variant.id,
                        enabled: variant.available && !b.submitting,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          b.setVariant(variant);
                        },
                        trailing: Text(
                          variant.available
                              ? Formatters.price(
                                  b.product.basePrice + variant.priceDelta,
                                )
                              : 'Épuisé',
                          style: t.labelLarge?.copyWith(
                            color:
                                b.variant?.id == variant.id && variant.available
                                ? AppColors.action
                                : AppColors.secondaryText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  if (!b.variantSatisfied)
                    const AppNotice(
                      tone: AppNoticeTone.warning,
                      message: 'Choisis une variante disponible. Si elles sont toutes épuisées, réessaie plus tard.',
                    ),
                  const SizedBox(height: AppSpacing.l),
                ],
                EntranceItem(
                  index: 1,
                  child: Semantics(
                    header: true,
                    child: Text(
                      step.title,
                      style: t.titleLarge?.copyWith(fontSize: 22, height: 1.2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.m),
                if (first && b.droppedChoices.isNotEmpty) ...[
                  AppNotice(
                    title: 'Composition mise à jour',
                    tone: AppNoticeTone.warning,
                    icon: Icons.info_outline,
                    message:
                        'Ces choix ne sont plus proposés et ont été retirés : '
                        '${b.droppedChoices.join(', ')}. Vérifie ta composition.',
                  ),
                  const SizedBox(height: AppSpacing.m),
                ],
                if (b.clearedNotice != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      tone: AppNoticeTone.warning,
                      message: b.clearedNotice!,
                    ),
                  ),
                  if (b.canUndoClear)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: b.undoClear,
                        icon: const Icon(Icons.undo, size: 18),
                        label: const Text('Annuler ce changement'),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.m),
                ],
                if (noticeFirst) provenance,
                if (step.groups.isEmpty)
                  EntranceItem(
                    index: 2,
                    child: Column(
                      children: [
                        BuilderFinalStep(changesKey: _keyOf(_changes)),
                        // A cart line has its own « Enregistrer » below.
                        if (personal && b.original == null)
                          SaveCompositionButton(
                            saved: _composition,
                            onSaved: (saved) =>
                                setState(() => _composition = saved),
                          ),
                      ],
                    ),
                  )
                else
                  // A choice can reveal a group on this same step: it slides
                  // the content open instead of jumping.
                  SmoothSize(
                    alignment: Alignment.topCenter,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, g) in step.groups.indexed)
                          Padding(
                            key: _keyOf(g.id),
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.l,
                            ),
                            child: EntranceItem(
                              index: index + 2,
                              child: GroupSection(
                                group: g,
                                // A step made of one group already carries its
                                // title as the heading.
                                showTitle: step.groups.length > 1,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (!noticeFirst) provenance,
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (b.budget != null) const BudgetLine(),
            SmoothSize(
              child: missing == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s),
                      child: Semantics(
                        liveRegion: true,
                        button: true,
                        hint: 'Aller au choix manquant',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          onTap: () => _guide(b),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: AppSpacing.s),
                                Expanded(
                                  child: Text(
                                    missing,
                                    style: t.bodySmall?.copyWith(
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total indicatif',
                        style: t.labelSmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      RollingAmount(
                        value: b.totalPrice,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            Formatters.price(b.totalPrice),
                            maxLines: 1,
                            style: t.titleLarge?.copyWith(
                              fontSize: 21,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (b.quantity > 1)
                        Text(
                          '${b.quantity} × ${Formatters.price(b.unitPrice)}',
                          style: t.labelSmall?.copyWith(
                            color: AppColors.secondaryText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                QuantityStepper(value: b.quantity, onChanged: b.setQuantity),
              ],
            ),
            const SizedBox(height: AppSpacing.s + 4),
            Row(
              children: [
                if (b.stepIndex > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: b.back,
                      // One line on a 320 px phone.
                      child: const FittedBox(child: Text('Retour')),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s + 4),
                ],
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: onPrimary,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    // A long label shrinks a little instead of wrapping.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(primaryLabel, maxLines: 1),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
