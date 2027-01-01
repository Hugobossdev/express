import '../models/availability.dart';
import '../models/cart_models.dart';
import '../repositories/repositories.dart';
import 'cart_controller.dart';

/// Un panier en mémoire seulement : celui de la personne n'est ni lu ni modifié.
class HeldCart implements CartRepository {
  HeldCart(this.items);
  List<CartItem> items;
  @override
  bool get hasPendingMutation => false;
  @override
  Future<CartSnapshot> loadSnapshot() async => CartSnapshot(items);
  @override
  Future<CartSnapshot> retryPending() => loadSnapshot();
  @override
  Future<List<CartItem>> load() async => items;
  @override
  Future<List<CartItem>> takeGuestItems() async => const [];
  @override
  Future<void> clearGuestStore() async {}
  @override
  void resetLocal() {}
  @override
  Future<void> save(List<CartItem> items) => throw UnsupportedError('groupe');
  @override
  Future<CartSnapshot> saveSnapshot(List<CartItem> items) =>
      throw UnsupportedError('groupe');
  @override
  Future<CartSnapshot> reorder(String orderId) =>
      throw UnsupportedError('groupe');
}

/// Les plages possibles pour ces plats, dans la cuisine de l'adresse. Aucun devis :
/// une heure de groupe est une proposition.
class GroupSlots extends CartController {
  GroupSlots({
    required List<CartItem> items,
    required super.pricing,
    DeliverySlot? initial,
  }) : super(cart: HeldCart(items)) {
    slot = initial;
    init();
  }

  /// Tout le monde choisit dans le menu d'une cuisine : pas d'autre à proposer.
  @override
  KitchenAlternative? get alternative => null;

  @override
  Future<void> refreshQuote() async => notifyListeners();
}
