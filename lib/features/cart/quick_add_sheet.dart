import '../../core/state/catalog_controller.dart';
import '../../shared/widgets/data_notices.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/cart_models.dart';
import '../../core/models/catalog_models.dart';
import '../../core/models/modifier_choices.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/group_controller.dart';
import '../../core/state/meal_draft.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';

import 'package:miadounou/shared/widgets/accessible_actions.dart';

import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../theme.dart';
import '../../core/validation/user_error_message.dart';
import '../groups/group_scope.dart';
import '../meals/meal_scope.dart';

/// Quick add bottom sheet (EX-13 variantes) for non-configurable products.
/// Configurable products are routed to the Food Builder instead.
/// A required group shown with the defaults the configurator would apply.
bool _requiredVisibleByDefault(Product product) {
  final choices = ModifierChoices(product.modifierGroups)..applyDefaults();
  return product.modifierGroups.any((g) => g.min > 0 && choices.visible(g));
}

class QuickAddSheet extends StatefulWidget {
  const QuickAddSheet({super.key, required this.product});
  final Product product;

  static Future<void> show(BuildContext context, Product product) async {
    if (!product.available ||
        !(context.read<CatalogController?>()?.canOrder ?? true)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${product.name} est momentanément épuisé.')),
      );
      return;
    }
    // A required choice (even a conditional one) needs the configurator.
    if (product.isCake ||
        product.configurable ||
        _requiredVisibleByDefault(product)) {
      final group = context.read<GroupController?>();
      context.push(
        group != null
            ? AppRoutes.groupDish(group.id, product.id)
            : context.read<MealDraft?>() != null
            ? AppRoutes.mealDish(product.id)
            : AppRoutes.configure(product),
      );
      return;
    }
    await showModalBottomSheet<void>(
      // The sheet draws its own grabber.
      showDragHandle: false,
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickAddSheet(product: product),
    );
  }

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  ProductVariant? _variant;
  int _quantity = 1;
  bool _adding = false;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final available = widget.product.variants
        .where((v) => v.available)
        .toList();
    _variant =
        available.where((v) => v.isDefault).firstOrNull ??
        available.firstOrNull;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _unitPrice => widget.product.basePrice + (_variant?.priceDelta ?? 0);

  Future<void> _add() async {
    if (_adding || !(context.read<CatalogController?>()?.canOrder ?? true)) {
      return;
    }
    setState(() => _adding = true);
    final item = CartItem.fromBuilder(
      id: 'ci_${DateTime.now().microsecondsSinceEpoch}',
      product: widget.product,
      variant: _variant,
      modifiers: const [],
      quantity: _quantity,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    final meal = context.read<MealDraft?>();
    if (meal != null) {
      final added = addToMeal(context, meal, item);
      setState(() => _adding = false);
      if (added) Navigator.of(context).pop();
      return;
    }
    final group = context.read<GroupController?>();
    if (group != null) {
      final added = await addToGroup(context, group, item);
      if (!mounted) return;
      setState(() => _adding = false);
      if (added) Navigator.of(context).pop();
      return;
    }
    try {
      await context.read<CartController>().addItem(item);
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ajout non confirmé : ${userErrorMessage(e)}'),
          ),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _adding = false);
    }
    if (!mounted) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${widget.product.name} ajouté au panier'),
        persist: false,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Voir',
          textColor: Colors.white,
          onPressed: () => router.go(AppRoutes.cart),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      AccessibleActions(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = widget.product;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              Row(
                children: [
                  FoodImage(asset: p.listImage, width: 72, height: 72),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: t.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          p.shortDescription,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (p.variants.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.l),
                Text('Variante', style: t.titleSmall),
                const SizedBox(height: AppSpacing.s),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: p.variants.map((v) {
                    final selected = _variant?.id == v.id;
                    return ChoiceChip(
                      label: Text(
                        v.priceDelta == 0
                            ? v.label
                            : '${v.label} · ${Formatters.priceDelta(v.priceDelta)}',
                      ),
                      selected: selected,
                      onSelected: v.available
                          ? (_) => setState(() => _variant = v)
                          : null,
                      labelStyle: t.labelLarge?.copyWith(
                        color: !v.available
                            ? AppColors.secondaryText
                            : (selected ? Colors.white : AppColors.text),
                      ),
                      disabledColor: AppColors.surfaceSoft,
                    );
                  }).toList(),
                ),
                if (p.variants.any((v) => !v.available))
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s),
                    child: Text(
                      'Certaines variantes sont momentanément indisponibles.',
                      style: t.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.l),
              TextField(
                controller: _note,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Note pour la cuisine (optionnel)',
                  hintText: 'Ex. peu de piment',
                  counterText: '',
                ),
              ),
              if (p.portion?.isNotEmpty == true) Text('Portion : ${p.portion}'),
              if (p.provenance.isTest)
                ProvenanceNotice(provenance: p.provenance),
              if (p.allergens.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.m),
                AppNotice(
                  title: 'Allergènes',
                  message: p.allergensNotice,
                  tone: AppNoticeTone.warning,
                  icon: Icons.warning_amber,
                ),
              ],
              const SizedBox(height: AppSpacing.l),
              Row(
                children: [
                  QuantityStepper(
                    value: _quantity,
                    min: 1,
                    onChanged: (v) =>
                        setState(() => _quantity = v.clamp(1, 20)),
                  ),
                  const Spacer(),
                  Text(
                    Formatters.price(_unitPrice * _quantity),
                    style: t.titleLarge?.copyWith(fontSize: 20),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
              ElevatedButton(
                onPressed:
                    (p.variants.isNotEmpty && _variant == null) ||
                        _adding ||
                        !(context.watch<CatalogController?>()?.canOrder ?? true)
                    ? null
                    : _add,
                child: Text(
                  context.read<MealDraft?>() != null
                      ? 'Ajouter au repas'
                      : context.read<GroupController?>() != null
                      ? 'Ajouter au groupe'
                      : 'Ajouter au panier',
                ),
              ),
              if (p.variants.isNotEmpty && _variant == null)
                const Text('Aucune variante disponible pour le moment.'),
              const SizedBox(height: AppSpacing.s + 4),
            ],
          ),
        ),
      ),
    );
  }
}
