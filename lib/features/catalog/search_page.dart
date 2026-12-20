import 'package:miadounou/shared/widgets/app_back_button.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/catalog_models.dart';
import '../../core/repositories/http_api_client.dart';
import '../../core/repositories/http_repositories.dart';
import '../../core/state/catalog_controller.dart';
import '../../core/state/recent_searches.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/motion.dart';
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
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    RecentSearches.load().then((terms) {
      if (mounted) setState(() => _recent = terms);
    });
  }

  Future<void> _remember(String term) async {
    final terms = await RecentSearches.add(term);
    if (mounted) setState(() => _recent = terms);
  }

  void _runTerm(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    _search(term);
  }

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
      // History is a convenience: it never delays or fails a search.
      if (res.isNotEmpty) unawaited(_remember(value));
    } catch (e) {
      debugPrint('search failed: $e');
      if (mounted && generation == _generation) {
        setState(
          () => _error = switch (e) {
            ApiException(:final message) => message,
            CatalogApiException(:final message) => message,
            _ => 'La recherche n’a pas abouti. Vérifie ta connexion.',
          },
        );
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
              hintText: 'Rechercher un plat',
              prefixIcon: const Icon(
                Icons.search,
                size: 20,
                color: AppColors.primaryDeep,
              ),
              // Same pill as the search entry that opened this page.
              border: _pill(AppColors.border),
              enabledBorder: _pill(AppColors.border),
              focusedBorder: _pill(AppColors.primaryDeep, 1.6),
              contentPadding: const EdgeInsets.symmetric(
                vertical: 4,
                horizontal: 12,
              ),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer la recherche',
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
                    final suggestions = catalog.suggestions;
                    final categories = catalog.populatedCategories;
                    return ListView(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.m,
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.m,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_recent.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Recherches récentes',
                                        style: t.titleMedium,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        await RecentSearches.clear();
                                        if (!mounted) return;
                                        setState(() => _recent = const []);
                                      },
                                      child: const Text('Effacer'),
                                    ),
                                  ],
                                ),
                                for (final term in _recent)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.history,
                                      color: AppColors.secondaryText,
                                    ),
                                    title: Text(term, style: t.bodyLarge),
                                    onTap: () => _runTerm(term),
                                    trailing: IconButton(
                                      tooltip:
                                          'Retirer « $term » de l’historique',
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () async {
                                        final terms =
                                            await RecentSearches.remove(term);
                                        if (mounted) {
                                          setState(() => _recent = terms);
                                        }
                                      },
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.m),
                              ],
                              Text('Suggestions', style: t.titleMedium),
                              const SizedBox(height: AppSpacing.s + 4),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final s in suggestions)
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.search,
                                        size: 16,
                                        color: AppColors.action,
                                      ),
                                      label: Text(s),
                                      onPressed: () => _runTerm(s),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // No idea what to type: the categories are one tap
                        // away.
                        if (categories.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.l),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.m,
                            ),
                            child: Text(
                              'Parcourir par catégorie',
                              style: t.titleMedium,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s + 4),
                          SizedBox(
                            height: CategoryBubble.heightFor(context),
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.m,
                              ),
                              itemCount: categories.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: AppSpacing.s),
                              itemBuilder: (context, i) => CategoryBubble(
                                category: categories[i],
                                onTap: () => context.push(
                                  '${AppRoutes.catalog}?categorie=${categories[i].id}&titre=${Uri.encodeComponent(categories[i].name)}',
                                ),
                              ),
                            ),
                          ),
                        ],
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
                  final results = _results!;
                  // Each new result list enters once.
                  return EntranceGroup(
                    trigger: results,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.m),
                      itemCount: results.length + 1,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.s + 4),
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Semantics(
                            liveRegion: true,
                            child: Text(
                              results.length > 1
                                  ? '${results.length} plats trouvés'
                                  : '1 plat trouvé',
                              style: t.bodySmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          );
                        }
                        final product = results[i - 1];
                        return EntranceItem(
                          index: i - 1,
                          child: ProductListCard(
                            product: product,
                            heroTag: 'recherche-${product.id}',
                            onTap: () => context.push(
                              '${AppRoutes.product}/${product.id}',
                              extra: 'recherche-${product.id}',
                            ),
                            onAdd: () => QuickAddSheet.show(context, product),
                          ),
                        );
                      },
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

OutlineInputBorder _pill(Color color, [double width = 1]) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(AppRadius.pill),
  borderSide: BorderSide(color: color, width: width),
);
