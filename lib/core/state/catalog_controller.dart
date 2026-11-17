import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';

import '../validation/user_error_message.dart';

enum LoadState { idle, loading, ready, error }

class CatalogController extends ChangeNotifier {
  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  CatalogController(this._repo, {FavoritesRepository? favorites})
    : _favoritesRepo = favorites;
  final CatalogRepository _repo;
  final FavoritesRepository? _favoritesRepo;

  LoadState state = LoadState.idle;
  String? error;
  String? kitchenId;
  DateTime? lastSuccessfulRead;
  int _generation = 0;
  bool scopeAvailable = true;
  bool contextVerified = true;
  void setContextVerified(bool value) {
    if (contextVerified == value) return;
    contextVerified = value;
    notifyListeners();
  }

  bool get stale => lastSuccessfulRead != null && state == LoadState.error;
  bool get refreshing =>
      lastSuccessfulRead != null && state == LoadState.loading;
  bool get canOrder =>
      scopeAvailable &&
      contextVerified &&
      state == LoadState.ready &&
      error == null;
  bool get needsRefresh =>
      lastSuccessfulRead == null ||
      DateTime.now().difference(lastSuccessfulRead!) >
          const Duration(minutes: 1);

  void setKitchen(String? value, {bool available = true}) {
    if (kitchenId == value &&
        scopeAvailable == available &&
        state != LoadState.idle) {
      return;
    }
    _generation++;
    kitchenId = value;
    scopeAvailable = available;
    products = [];
    categories = [];
    lastSuccessfulRead = null;
    if (available) {
      load();
    } else {
      state = LoadState.ready;
      error = null;
      notifyListeners();
    }
  }

  List<String> get suggestions => products
      .where((p) => p.available)
      .map((p) => p.name)
      .toSet()
      .take(8)
      .toList();
  List<Category> categories = [];
  List<Product> products = [];

  List<Product> get discover =>
      products.where((p) => p.available).take(6).toList();
  List<Product> get popular => products
      .where(
        (p) =>
            p.available &&
            (p.badge == ProductBadge.populaire || p.tags.contains('populaire')),
      )
      .toList();
  List<Product> get novelties => products
      .where((p) => p.available && p.badge == ProductBadge.nouveau)
      .toList();
  List<Product> get bestSellers => products
      .where((p) => p.available && p.badge == ProductBadge.bestSeller)
      .toList();
  List<Product> get configurables => products
      .where((p) => p.configurable && !p.isCake && p.available)
      .toList();

  /// Categories the customer can actually order from: one with only
  /// unavailable dishes would open on a greyed-out list.
  List<Category> get populatedCategories => categories
      .where(
        (category) =>
            products.any((p) => p.categoryId == category.id && p.available),
      )
      .toList();

  static const Set<String> _traditionalCategories = {'cat_bowls', 'cat_grill'};
  static const Set<String> _fastFoodCategories = {
    'cat_burger',
    'cat_pizza',
    'cat_sides',
  };
  static const Set<String> _drinkCategories = {'cat_drinks', 'cat_cakes'};

  List<Product> _productsForCategories(Set<String> slugs) {
    final ids = categories
        .where(
          (category) =>
              slugs.contains(category.slug) || slugs.contains(category.id),
        )
        .map((category) => category.id)
        .toSet();
    return products
        .where((product) => ids.contains(product.categoryId))
        .toList();
  }

  List<Product> get traditional =>
      _productsForCategories(_traditionalCategories);
  List<Product> get fastFood => _productsForCategories(_fastFoodCategories);
  List<Product> get drinksAndDesserts =>
      _productsForCategories(_drinkCategories);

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

  /// Favorites that are not on the menu loaded for the current zone (another
  /// kitchen's dish, or one withdrawn). They stay saved but cannot be shown.
  int get unavailableFavoritesCount =>
      _favorites.length - favoriteProducts.length;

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
      error = userErrorMessage(e);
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

  /// Orderable dishes first, so a row never opens on sold-out cards; the
  /// sort is stable and keeps the server order within each group.
  List<Product> byCategory(String categoryId) => [
    for (final available in [true, false])
      ...products.where(
        (p) => p.categoryId == categoryId && p.available == available,
      ),
  ];

  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> load() async {
    final generation = ++_generation;
    if (!scopeAvailable) {
      state = LoadState.ready;
      notifyListeners();
      return;
    }
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.fetchCategories(),
        _repo.fetchProducts(kitchenId: kitchenId),
      ]);
      if (_disposed || generation != _generation) return;
      products = results[1] as List<Product>;
      categories = (results[0] as List<Category>)
          .where((c) => products.any((p) => p.categoryId == c.id))
          .toList();
      lastSuccessfulRead = DateTime.now();
      state = LoadState.ready;
      await refreshFavorites();
    } catch (e) {
      if (_disposed || generation != _generation) return;
      error = userErrorMessage(e);
      state = LoadState.error;
    } finally {
      if (!_disposed && generation == _generation) notifyListeners();
    }
  }

  Future<List<Product>> search(String query) async {
    final generation = _generation;
    if (!scopeAvailable) return [];
    final result = await _repo.fetchProducts(
      query: query,
      kitchenId: kitchenId,
    );
    if (_disposed || generation != _generation) {
      throw StateError('La zone a changé. Relance la recherche.');
    }
    return result;
  }
}
