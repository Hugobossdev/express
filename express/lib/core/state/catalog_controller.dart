import 'account_state.dart';

import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';

enum LoadState { idle, loading, ready, error }

class CatalogController extends AccountState {
  CatalogController(this._repo, {FavoritesRepository? favorites})
    : _favoritesRepo = favorites;
  @override
  void resetAccount() {
    invalidateAccount();
    _favorites.clear();
    error = null;
    notifyListeners();
  }

  final CatalogRepository _repo;
  final FavoritesRepository? _favoritesRepo;

  LoadState state = LoadState.idle;
  String? error;
  List<Category> categories = [];
  List<Product> products = [];

  List<Product> get popular => products
      .where(
        (p) =>
            p.badge == ProductBadge.populaire || p.tags.contains('populaire'),
      )
      .toList();
  List<Product> get novelties =>
      products.where((p) => p.badge == ProductBadge.nouveau).toList();
  List<Product> get bestSellers =>
      products.where((p) => p.badge == ProductBadge.bestSeller).toList();
  List<Product> get configurables =>
      products.where((p) => p.configurable && p.available).toList();
  List<Product> get uncategorized => products
      .where((p) => !categories.any((category) => category.id == p.categoryId))
      .toList();

  /// Deterministic "recommendations": available products sorted by prep time.
  List<Product> get recommended {
    final list = products.where((p) => p.available).toList()
      ..sort((a, b) => a.prepMinutes.compareTo(b.prepMinutes));
    return list.take(6).toList();
  }

  final Set<String> _favorites = <String>{};
  Set<String> get favorites => Set.unmodifiable(_favorites);
  bool isFavorite(String productId) => _favorites.contains(productId);
  List<Product> get favoriteProducts =>
      products.where((p) => _favorites.contains(p.id)).toList();

  Future<void> toggleFavorite(String productId) async {
    final wasFavorite = _favorites.contains(productId);
    if (wasFavorite) {
      _favorites.remove(productId);
    } else {
      _favorites.add(productId);
    }
    notifyListeners();
    try {
      if (wasFavorite) {
        await accountRequest(
          () => (_favoritesRepo?.remove(productId) ?? Future<void>.value()),
        );
      } else {
        await accountRequest(
          () => (_favoritesRepo?.add(productId) ?? Future<void>.value()),
        );
      }
    } catch (e) {
      if (e is AccountChanged) return;
      if (wasFavorite) {
        _favorites.add(productId);
      } else {
        _favorites.remove(productId);
      }
      error = e.toString();
      notifyListeners();
    }
  }

  Future<void> refreshFavorites() async {
    final repo = _favoritesRepo;
    if (repo == null) return;
    try {
      final fetched = await accountRequest(() => repo.fetch());
      _favorites
        ..clear()
        ..addAll(fetched);
      notifyListeners();
    } catch (e) {
      if (e is AccountChanged) return;
      // A signed-out session has no favorite collection yet. Keep catalog
      // usable and let authenticated actions surface the actual error.
      debugPrint('CatalogController.refreshFavorites skipped: $e');
    }
  }

  Product? byId(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Product> byCategory(String categoryId) =>
      products.where((p) => p.categoryId == categoryId).toList();

  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> load() async {
    final epoch = accountEpoch;
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.fetchCategories(),
        _repo.fetchProducts(),
      ]);
      categories = results[0] as List<Category>;
      products = results[1] as List<Product>;
      if (isCurrentAccount(epoch)) await refreshFavorites();
      state = LoadState.ready;
    } catch (e) {
      if (e is AccountChanged) return;
      error = e.toString();
      state = LoadState.error;
      debugPrint('CatalogController.load failed: $e');
    } finally {
      // The public catalog remains usable when authentication changes while
      // it is loading. Favorite publication has its own account guard.
      notifyListeners();
    }
  }

  Future<List<Product>> search(String query) =>
      _repo.fetchProducts(query: query);
}
