import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';

enum LoadState { idle, loading, ready, error }

class CatalogController extends ChangeNotifier {
  CatalogController(this._repo, {FavoritesRepository? favorites})
      : _favoritesRepo = favorites;
  final CatalogRepository _repo;
  final FavoritesRepository? _favoritesRepo;

  LoadState state = LoadState.idle;
  String? error;
  List<Category> categories = [];
  List<Product> products = [];

  List<Product> _withCatalogFallback(Iterable<Product> source) {
    final selected = source.toList();
    return selected.isNotEmpty ? selected : products.take(6).toList();
  }

  List<Product> get popular => _withCatalogFallback(
        products.where((p) =>
            p.badge == ProductBadge.populaire || p.tags.contains('populaire')),
      );
  List<Product> get novelties => _withCatalogFallback(
        products.where((p) => p.badge == ProductBadge.nouveau),
      );
  List<Product> get bestSellers => _withCatalogFallback(
        products.where((p) => p.badge == ProductBadge.bestSeller),
      );
  List<Product> get configurables =>
      products.where((p) => p.configurable).toList();

  static const Set<String> _traditionalCategories = {'cat_bowls', 'cat_grill'};
  static const Set<String> _fastFoodCategories = {
    'cat_burger',
    'cat_pizza',
    'cat_sides'
  };
  static const Set<String> _drinkCategories = {'cat_drinks', 'cat_cakes'};

  List<Product> _productsForCategories(Set<String> slugs) {
    final ids = categories
        .where((category) =>
            slugs.contains(category.slug) || slugs.contains(category.id))
        .map((category) => category.id)
        .toSet();
    return products.where((product) => ids.contains(product.categoryId)).toList();
  }

  List<Product> get traditional => _productsForCategories(_traditionalCategories);
  List<Product> get fastFood => _productsForCategories(_fastFoodCategories);
  List<Product> get drinksAndDesserts => _productsForCategories(_drinkCategories);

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
        await _favoritesRepo?.remove(productId);
      } else {
        await _favoritesRepo?.add(productId);
      }
    } catch (e) {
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
      _favorites
        ..clear()
        ..addAll(await repo.fetch());
      notifyListeners();
    } catch (e) {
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
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      final results =
          await Future.wait([_repo.fetchCategories(), _repo.fetchProducts()]);
      categories = results[0] as List<Category>;
      products = results[1] as List<Product>;
      await refreshFavorites();
      state = LoadState.ready;
    } catch (e) {
      error = e.toString();
      state = LoadState.error;
      debugPrint('CatalogController.load failed: $e');
    } finally {
      notifyListeners();
    }
  }

  Future<List<Product>> search(String query) =>
      _repo.fetchProducts(query: query);
}
