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
  bool _onlyAvailable = false;
  bool _onlyConfigurable = false;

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

  @override
  Widget build(BuildContext context) =>
      AccessibleActions(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final t = Theme.of(context).textTheme;
    final products = _apply(catalog.products);
    final categoryName = _categoryId == null
        ? null
        : catalog.categoryById(_categoryId!)?.name;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.explore),
        title: Text(categoryName ?? widget.title ?? 'Catalogue'),
        actions: [
          IconButton(
            tooltip: 'Actualiser le catalogue',
            icon: const Icon(Icons.refresh),
            onPressed: catalog.state == LoadState.loading ? null : catalog.load,
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => context.push(AppRoutes.search),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
                children: [
                  FilterChip(
                    label: const Text('Toutes catégories'),
                    selected: _categoryId == null,
                    onSelected: (_) => setState(() => _categoryId = null),
                    showCheckmark: false,
                    labelStyle: t.labelLarge?.copyWith(
                      color: _categoryId == null
                          ? Colors.white
                          : AppColors.text,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ...catalog.categories.map(
                    (Category c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(c.name),
                        selected: _categoryId == c.id,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _categoryId = c.id),
                        labelStyle: t.labelLarge?.copyWith(
                          color: _categoryId == c.id
                              ? Colors.white
                              : AppColors.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
                children: [
                  FilterChip(
                    avatar: Icon(
                      Icons.check_circle_outline,
                      size: 17,
                      color: _onlyAvailable
                          ? Colors.white
                          : AppColors.secondaryText,
                    ),
                    label: const Text('Disponible'),
                    selected: _onlyAvailable,
                    showCheckmark: false,
                    onSelected: (v) => setState(() => _onlyAvailable = v),
                    labelStyle: t.labelLarge?.copyWith(
                      color: _onlyAvailable ? Colors.white : AppColors.text,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    avatar: Icon(
                      Icons.tune,
                      size: 17,
                      color: _onlyConfigurable
                          ? Colors.white
                          : AppColors.secondaryText,
                    ),
                    label: const Text('Composable'),
                    selected: _onlyConfigurable,
                    showCheckmark: false,
                    onSelected: (v) => setState(() => _onlyConfigurable = v),
                    labelStyle: t.labelLarge?.copyWith(
                      color: _onlyConfigurable ? Colors.white : AppColors.text,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(
                      Icons.swap_vert,
                      size: 17,
                      color: AppColors.primary,
                    ),
                    label: Text(switch (_sort) {
                      CatalogSort.recommended => 'Recommandé',
                      CatalogSort.priceAsc => 'Prix croissant',
                      CatalogSort.priceDesc => 'Prix décroissant',
                      CatalogSort.fastest => 'Plus rapide',
                    }),
                    onPressed: _showSortSheet,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            const CatalogFreshnessNotice(),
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
                  onAction: () => setState(() {
                    _categoryId = null;
                    _onlyAvailable = false;
                    _onlyConfigurable = false;
                    _sort = CatalogSort.recommended;
                  }),
                ),
                LoadState.ready ||
                LoadState.error ||
                LoadState.loading ||
                LoadState.idle => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.m,
                    AppSpacing.s,
                    AppSpacing.m,
                    AppSpacing.xl,
                  ),
                  itemCount: products.length + 1,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.s + 4),
                  itemBuilder: (context, i) {
                    if (i == products.length) {
                      return const Padding(
                        padding: EdgeInsets.only(top: AppSpacing.m),
                        child: Center(child: CatalogDataBadge()),
                      );
                    }
                    final p = products[i];
                    return ProductListCard(
                      product: p,
                      onTap: () => context.push('${AppRoutes.product}/${p.id}'),
                      onAdd: () => QuickAddSheet.show(context, p),
                    );
                  },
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
            const SizedBox(height: AppSpacing.m),
            Text('Trier par', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s),
            ...CatalogSort.values.map(
              (s) => RadioListTile<CatalogSort>(
                value: s,
                // ignore: deprecated_member_use
                groupValue: _sort,
                activeColor: AppColors.primary,
                title: Text(switch (s) {
                  CatalogSort.recommended => 'Recommandé',
                  CatalogSort.priceAsc => 'Prix croissant',
                  CatalogSort.priceDesc => 'Prix décroissant',
                  CatalogSort.fastest => 'Temps de préparation',
                }),
                // ignore: deprecated_member_use
                onChanged: (v) {
                  setState(() => _sort = v ?? CatalogSort.recommended);
                  Navigator.of(sheetContext).pop();
                },
              ),
            ),
            const SizedBox(height: AppSpacing.m),
          ],
        ),
      ),
    );
  }
}
