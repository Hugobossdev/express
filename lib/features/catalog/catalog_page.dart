import '../../shared/widgets/data_notices.dart';

import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';

enum CatalogSort { recommended, priceAsc, priceDesc, fastest }

/// EX-10 Catalogue et filtres
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, this.categoryId, this.title});
  final String? categoryId;
  final String? title;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  late String? _categoryId = widget.categoryId;
  CatalogSort _sort = CatalogSort.recommended;
  // Default view: what can be ordered now. The chip reveals the rest.
  bool _onlyAvailable = true;
  bool _onlyConfigurable = false;

  /// Lets the chip of the category the customer arrived with scroll into
  /// view instead of staying hidden at the end of the row.
  final GlobalKey _selectedCategoryKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (_categoryId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealCategory());
    }
  }

  void _revealCategory() {
    final chip = _selectedCategoryKey.currentContext;
    if (chip == null || !mounted) return;
    Scrollable.ensureVisible(chip, alignment: 0.5);
  }

  bool get _filtered =>
      !_onlyAvailable || _onlyConfigurable || _sort != CatalogSort.recommended;

  void _resetFilters({bool category = false}) => setState(() {
    if (category) _categoryId = null;
    _onlyAvailable = true;
    _onlyConfigurable = false;
    _sort = CatalogSort.recommended;
  });

  List<Product> _apply(List<Product> source) {
    var list = source.where((p) {
      if (_categoryId != null && p.categoryId != _categoryId) return false;
      if (_onlyAvailable && !p.available) return false;
      if (_onlyConfigurable && !p.configurable) return false;
      return true;
    }).toList();
    switch (_sort) {
      case CatalogSort.priceAsc:
        list.sort((a, b) => a.basePrice.compareTo(b.basePrice));
        break;
      case CatalogSort.priceDesc:
        list.sort((a, b) => b.basePrice.compareTo(a.basePrice));
        break;
      case CatalogSort.fastest:
        list.sort((a, b) => a.prepMinutes.compareTo(b.prepMinutes));
        break;
      case CatalogSort.recommended:
        break;
    }
    return list;
  }

  static String _sortLabel(CatalogSort sort) => switch (sort) {
    CatalogSort.recommended => 'Ordre de la carte',
    CatalogSort.priceAsc => 'Prix croissant',
    CatalogSort.priceDesc => 'Prix décroissant',
    CatalogSort.fastest => 'Plus rapide',
  };

  @override
  Widget build(BuildContext context) =>
      AccessibleActions(child: _buildContent(context));

  Widget _categoryChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
    String? image,
  }) => FilterChip(
    key: selected ? _selectedCategoryKey : null,
    avatar: image == null
        ? null
        : FoodImage(asset: image, width: 24, height: 24, radius: 24),
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => onSelected(),
    labelStyle: Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: selected ? Colors.white : AppColors.text),
  );

  Widget _toggleChip({
    required IconData icon,
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) => FilterChip(
    avatar: Icon(
      icon,
      size: 18,
      color: selected ? Colors.white : AppColors.secondaryText,
    ),
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: onSelected,
    labelStyle: Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: selected ? Colors.white : AppColors.text),
  );

  Widget _buildContent(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final t = Theme.of(context).textTheme;
    final products = _apply(catalog.products);
    final category = _categoryId == null
        ? null
        : catalog.categoryById(_categoryId!);
    final count = products.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.explore),
        title: Text(category?.name ?? widget.title ?? 'Catalogue'),
        actions: [
          IconButton(
            tooltip: 'Actualiser le catalogue',
            icon: const Icon(Icons.refresh),
            onPressed: catalog.state == LoadState.loading ? null : catalog.load,
          ),
          IconButton(
            tooltip: 'Rechercher',
            icon: const Icon(Icons.search),
            onPressed: () => context.push(AppRoutes.search),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(AppSpacing.m, 4, 8, 4),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _categoryChip(
                      label: 'Tout',
                      selected: _categoryId == null,
                      onSelected: () => setState(() => _categoryId = null),
                    ),
                  ),
                  for (final Category c in catalog.populatedCategories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _categoryChip(
                        label: c.name,
                        image: c.imageAsset,
                        selected: _categoryId == c.id,
                        onSelected: () => setState(() => _categoryId = c.id),
                      ),
                    ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(AppSpacing.m, 0, 8, 4),
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(
                      Icons.swap_vert,
                      size: 18,
                      color: AppColors.ink,
                    ),
                    label: Text(_sortLabel(_sort)),
                    onPressed: _showSortSheet,
                  ),
                  const SizedBox(width: 8),
                  _toggleChip(
                    icon: Icons.check_circle_outline,
                    label: 'Disponible',
                    selected: _onlyAvailable,
                    onSelected: (v) => setState(() => _onlyAvailable = v),
                  ),
                  const SizedBox(width: 8),
                  _toggleChip(
                    icon: Icons.tune,
                    label: 'Composable',
                    selected: _onlyConfigurable,
                    onSelected: (v) => setState(() => _onlyConfigurable = v),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            const CatalogFreshnessNotice(),
            if (count > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.m,
                  4,
                  AppSpacing.s,
                  0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            [
                              '$count plat${count > 1 ? 's' : ''}',
                              if (category != null &&
                                  category.tagline.isNotEmpty)
                                category.tagline,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(
                              color: AppColors.secondaryText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (_filtered)
                        TextButton(
                          onPressed: _resetFilters,
                          child: const Text('Réinitialiser'),
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: switch (catalog.state) {
                LoadState.loading ||
                LoadState.idle when products.isEmpty => const Padding(
                  padding: EdgeInsets.all(AppSpacing.m),
                  child: CatalogSkeleton(),
                ),
                LoadState.error when products.isEmpty => AppStateMessage(
                  icon: Icons.error_outline,
                  tone: AppStateTone.danger,
                  title: 'Chargement impossible',
                  message: catalog.error ?? 'Erreur inconnue.',
                  actionLabel: 'Réessayer',
                  onAction: () => context.read<CatalogController>().load(),
                ),
                LoadState.ready when products.isEmpty => AppStateMessage(
                  icon: Icons.filter_alt_off_outlined,
                  title: 'Aucun résultat',
                  message: 'Aucun plat ne correspond à ces filtres.',
                  actionLabel: 'Réinitialiser les filtres',
                  onAction: () => _resetFilters(category: true),
                ),
                LoadState.ready ||
                LoadState.error ||
                LoadState.loading ||
                LoadState.idle => RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => context.read<CatalogController>().load(),
                  // The list replays its short entrance when a filter or
                  // the sort changes, so the change is visible.
                  child: EntranceGroup(
                    trigger: Object.hash(
                      _categoryId,
                      _onlyAvailable,
                      _onlyConfigurable,
                      _sort,
                    ),
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.m,
                        AppSpacing.s,
                        AppSpacing.m,
                        AppSpacing.xl,
                      ),
                      itemCount: products.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.s + 4),
                      itemBuilder: (context, i) {
                        final p = products[i];
                        return EntranceItem(
                          index: i,
                          child: ProductListCard(
                            product: p,
                            heroTag: 'catalogue-${p.id}',
                            onTap: () => context.push(
                              '${AppRoutes.product}/${p.id}',
                              extra: 'catalogue-${p.id}',
                            ),
                            onAdd: () => QuickAddSheet.show(context, p),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSortSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.l,
                0,
                AppSpacing.l,
                AppSpacing.s,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Trier par',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            RadioGroup<CatalogSort>(
              groupValue: _sort,
              onChanged: (v) {
                setState(() => _sort = v ?? CatalogSort.recommended);
                Navigator.of(sheetContext).pop();
              },
              child: Column(
                children: [
                  for (final s in CatalogSort.values)
                    RadioListTile<CatalogSort>(
                      value: s,
                      activeColor: AppColors.primary,
                      title: Text(switch (s) {
                        CatalogSort.recommended => 'Ordre de la carte',
                        CatalogSort.priceAsc => 'Prix croissant',
                        CatalogSort.priceDesc => 'Prix décroissant',
                        CatalogSort.fastest => 'Temps de préparation',
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
          ],
        ),
      ),
    );
  }
}
