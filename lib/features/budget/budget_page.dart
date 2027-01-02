import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/budget_repository.dart';
import 'package:miadounou/core/state/builder_drafts.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// « Mange selon ton budget » : des assiettes calculées et vérifiées par le
/// serveur. La page ne touche ni au panier ni au paiement.
class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});
  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  final _amount = TextEditingController();
  int _plates = 1;
  bool _delivery = true, _loading = false;
  final _avoided = <String>{};

  /// Choices to keep in the next proposals: option id -> name.
  final _locked = <String, String>{};
  BudgetResult? _result;
  String? _error;
  int _reads = 0;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// A changed request makes the proposals on screen, and any answer still on
  /// its way, out of date.
  void _edit(VoidCallback change) => setState(() {
    change();
    _reads++;
    _result = null;
    _error = null;
    _loading = false;
  });

  Future<void> _search() async {
    final budget = int.tryParse(_amount.text) ?? 0;
    final session = context.read<SessionController>();
    final kitchenId = context.read<CatalogController>().kitchenId;
    if (budget <= 0) {
      setState(() => _error = 'Indique le montant que tu veux dépenser.');
      return;
    }
    if (!session.zone.orderable || kitchenId == null) return;
    FocusScope.of(context).unfocus();
    final read = ++_reads;
    setState(() {
      _loading = true;
      _error = null;
    });
    BudgetResult? result;
    String? error;
    try {
      result = await context.read<BudgetRepository>().suggest(
        budget: budget,
        plates: _plates,
        deliveryIncluded: _delivery,
        kitchenId: kitchenId,
        zoneId: session.zone.id,
        locked: _locked.keys.toSet(),
        excludedAllergens: _avoided,
        cart: context.read<CartController>().items,
      );
    } catch (e) {
      error = userErrorMessage(e);
    }
    if (!mounted || read != _reads) return;
    setState(() {
      _loading = false;
      _result = result;
      _error = error;
    });
  }

  void _keep(SelectedModifier m, bool keep) {
    setState(
      () => keep
          ? _locked[m.optionId] = m.optionLabel
          : _locked.remove(m.optionId),
    );
    _search();
  }

  void _open(BudgetSuggestion s) => context.push(
    '${AppRoutes.builder}/${s.item.productId}',
    extra: BuilderDraft(
      item: s.item,
      // The recap: the builder stops at its last step.
      step: 99,
      budget: (cap: int.parse(_amount.text), fee: s.total - s.item.lineTotal),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final catalog = context.watch<CatalogController>();
    final zone = context.watch<SessionController>().zone;
    final allergens = {
      for (final p in catalog.products.where((p) => p.isFormula)) ...[
        ...p.allergens,
        for (final g in p.modifierGroups)
          for (final o in g.options) ...o.allergens,
      ],
    }.toList()..sort();
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.home),
        title: const Text('Mange selon ton budget'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: [
                TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(7),
                  ],
                  onChanged: (_) => _edit(() {}),
                  onSubmitted: (_) => _search(),
                  decoration: const InputDecoration(
                    labelText: 'Ton budget pour tout',
                    suffixText: 'FCFA',
                  ),
                ),
                const SizedBox(height: AppSpacing.m),
                Row(
                  children: [
                    Expanded(
                      child: Text('Nombre d’assiettes', style: t.titleSmall),
                    ),
                    QuantityStepper(
                      value: _plates,
                      onChanged: (n) => _edit(() => _plates = n),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Livraison comprise'),
                  subtitle: zone.orderable ? Text(zone.name) : null,
                  value: _delivery,
                  onChanged: (v) => _edit(() => _delivery = v),
                ),
                if (allergens.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s),
                  Text('Écarter les choix qui déclarent', style: t.titleSmall),
                  const SizedBox(height: AppSpacing.s),
                  Wrap(
                    spacing: AppSpacing.s,
                    children: [
                      for (final a in allergens)
                        FilterChip(
                          label: Text(a),
                          selected: _avoided.contains(a),
                          onSelected: (on) => _edit(
                            () => on ? _avoided.add(a) : _avoided.remove(a),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    'Des traces restent possibles en cuisine.',
                    style: t.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.m),
                if (zone.orderable)
                  FilledButton(
                    onPressed: _loading ? null : _search,
                    child: Text(
                      _loading ? 'Recherche…' : 'Trouver mes assiettes',
                    ),
                  )
                else ...[
                  const AppNotice(
                    message: 'Choisis d’abord ta zone : les plats et la livraison en dépendent.',
                  ),
                  const SizedBox(height: AppSpacing.s),
                  FilledButton(
                    onPressed: () => context.push(AppRoutes.zone),
                    child: const Text('Choisir ma zone'),
                  ),
                ],
                const SizedBox(height: AppSpacing.m),
                if (_error != null)
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      tone: AppNoticeTone.danger,
                      message: _error!,
                    ),
                  ),
                if (_locked.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.s,
                    children: [
                      for (final e in _locked.entries)
                        InputChip(
                          label: Text('${e.value} gardé'),
                          deleteButtonTooltipMessage: 'Ne plus garder',
                          onDeleted: () {
                            setState(() => _locked.remove(e.key));
                            _search();
                          },
                        ),
                    ],
                  ),
                if (result != null) ..._answer(context, result),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _answer(BuildContext context, BudgetResult r) {
    final cheapest = r.cheapest;
    return [
      if (r.suggestions.isEmpty)
        Semantics(
          liveRegion: true,
          child: AppNotice(
            tone: AppNoticeTone.warning,
            message: cheapest == null
                ? 'Aucune assiette disponible ne correspond à ta demande.'
                : 'Rien ne tient dans ce budget. Cette assiette demande '
                      '${Formatters.price(-cheapest.remaining)} de plus.',
          ),
        ),
      if (!r.complete)
        const Padding(
          padding: EdgeInsets.only(top: AppSpacing.s),
          child: AppNotice(
            message: 'On n’a pas pu tout essayer : d’autres assiettes sont peut-être possibles.',
          ),
        ),
      for (final s in [...r.suggestions, ?cheapest])
        _SuggestionCard(
          suggestion: s,
          locked: _locked.keys.toSet(),
          busy: _loading,
          onKeep: _keep,
          onOpen: () => _open(s),
        ),
      const SizedBox(height: AppSpacing.s),
      Text(
        'Prix indicatifs, sans code promo. Rien n’est réservé avant la commande.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.secondaryText),
      ),
    ];
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.locked,
    required this.busy,
    required this.onKeep,
    required this.onOpen,
  });
  final BudgetSuggestion suggestion;
  final Set<String> locked;
  final bool busy;
  final void Function(SelectedModifier, bool) onKeep;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = suggestion, item = s.item;
    final fee = s.total - item.lineTotal;
    Widget amount(String label, int value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: strong ? t.titleSmall : t.bodyMedium),
          ),
          Text(
            Formatters.price(value),
            style: strong ? t.titleSmall : t.bodyMedium,
          ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.m),
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(item.productName, style: t.titleMedium),
          if (s.recommended)
            Text(
              'Association conseillée par la cuisine',
              style: t.labelMedium?.copyWith(color: AppColors.action),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            item.servings.isEmpty
                ? item.summaryLine
                : item.servings.map((s) => s.text).join(' · '),
            style: t.bodyMedium,
          ),
          if (item.allergens.isNotEmpty)
            Text(
              'Allergènes déclarés : ${item.allergens.join(', ')}',
              style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
          const SizedBox(height: AppSpacing.s),
          amount(
            item.quantity > 1
                ? '${item.quantity} assiettes à ${Formatters.price(item.unitPrice)}'
                : 'Assiette',
            item.lineTotal,
          ),
          if (fee > 0) amount('Livraison', fee),
          amount('Total', s.total, strong: true),
          amount(
            s.remaining < 0 ? 'Il manque' : 'Il te reste',
            s.remaining.abs(),
          ),
          if (s.cartTotal case final total?)
            amount('Avec ton panier actuel', total),
          Wrap(
            spacing: AppSpacing.s,
            children: [
              for (final m in item.modifiers.where((m) => m.role == 'protein'))
                FilterChip(
                  label: Text('Garder ${m.optionLabel}'),
                  selected: locked.contains(m.optionId),
                  onSelected: busy ? null : (on) => onKeep(m, on),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          FilledButton(
            onPressed: busy ? null : onOpen,
            child: const Text('Voir et ajuster'),
          ),
        ],
      ),
    );
  }
}
