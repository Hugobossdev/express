import 'package:miadounou/shared/widgets/app_back_button.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/catalog_models.dart';
import '../../core/state/catalog_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../theme.dart';
import '../cart/quick_add_sheet.dart';
import '../../shared/widgets/data_notices.dart';

/// EX-11 Recherche
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _generation = 0;
  bool _loading = false;
  String? _error;
  List<Product>? _results;
  String? _resultsKitchenId;

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _generation++;
    _debounce?.cancel();
    setState(() => _loading = false);
    if (value.trim().isEmpty) {
      setState(() {
        _results = null;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () => _search(value));
  }

  Future<void> _search(String value) async {
    _debounce?.cancel();
    final generation = ++_generation;
    if (value.trim().isEmpty) {
      setState(() {
        _loading = false;
        _results = null;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = context.read<CatalogController>();
      final kitchenId = catalog.kitchenId;
      final res = await catalog.search(value);
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = res;
        _resultsKitchenId = kitchenId;
      });
    } catch (e) {
      debugPrint('search failed: $e');
      if (mounted && generation == _generation) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final catalog = context.watch<CatalogController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.explore),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.m),
          child: TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Rechercher un plat…',
              prefixIcon: const Icon(Icons.search, size: 20),
              contentPadding: const EdgeInsets.symmetric(
                vertical: 4,
                horizontal: 12,
              ),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _controller.clear();
                        _onChanged('');
                      },
                    ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const CatalogFreshnessNotice(),
            Expanded(
              child: Builder(
                builder: (context) {
                  if (_results != null &&
                      _resultsKitchenId != catalog.kitchenId) {
                    return AppStateMessage(
                      icon: Icons.location_on_outlined,
                      title: 'Zone de livraison modifiée',
                      message:
                          'Relance la recherche dans l’offre de cette zone.',
                      actionLabel: 'Rechercher dans cette zone',
                      onAction: () => _search(_controller.text),
                    );
                  }
                  if (_loading) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.m),
                      child: CatalogSkeleton(itemCount: 3),
                    );
                  }
                  if (_error != null) {
                    return AppStateMessage(
                      icon: Icons.wifi_off,
                      tone: AppStateTone.danger,
                      title: 'Recherche indisponible',
                      message: _error!,
                      actionLabel: 'Réessayer',
                      onAction: () => _search(_controller.text),
                    );
                  }
                  if (_results == null) {
                    return ListView(
                      padding: const EdgeInsets.all(AppSpacing.m),
                      children: [
                        Text('Suggestions', style: t.titleMedium),
                        const SizedBox(height: AppSpacing.s + 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: context
                              .watch<CatalogController>()
                              .suggestions
                              .map(
                                (s) => ActionChip(
                                  label: Text(s),
                                  onPressed: () {
                                    _controller.text = s;
                                    _search(s);
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        const Center(child: CatalogDataBadge()),
                      ],
                    );
                  }
                  if (_results!.isEmpty) {
                    return AppStateMessage(
                      icon: Icons.search_off,
                      title: 'Aucun plat trouvé',
                      message:
                          'Essaie un autre mot-clé ou parcours les catégories.',
                      actionLabel: 'Parcourir la carte',
                      onAction: () => context.go(AppRoutes.explore),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.m),
                    itemCount: _results!.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.s + 4),
                    itemBuilder: (context, i) => ProductListCard(
                      product: _results![i],
                      onTap: () => context.push(
                        '${AppRoutes.product}/${_results![i].id}',
                      ),
                      onAdd: () => QuickAddSheet.show(context, _results![i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
