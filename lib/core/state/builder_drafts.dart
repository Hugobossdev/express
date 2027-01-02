import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_models.dart';

/// Choices not yet added to the cart, so a closed page, a lost connection or
/// a stopped app never makes the customer start again.
class BuilderDraft {
  const BuilderDraft({
    required this.item,
    required this.step,
    this.cartItemId,
    this.lineQuantity,
    this.budget,
    this.lostRemovals = const [],
    this.droppedChoices = const [],
  });
  final CartItem item;
  final int step;

  /// The cart line being changed; null for a new plate.
  final String? cartItemId;

  /// Its quantity in the cart at that time: changed there since, the cart wins.
  final int? lineQuantity;
  final BudgetCap? budget;

  /// What the kitchen stopped offering and the customer has not agreed to yet.
  final List<String> lostRemovals, droppedChoices;

  Map<String, dynamic> toJson() => {
    'item': item.toJson(),
    'step': step,
    'cartItemId': cartItemId,
    'lineQuantity': lineQuantity,
    'lostRemovals': lostRemovals,
    'droppedChoices': droppedChoices,
    if (budget != null) 'budget': {'cap': budget!.cap, 'fee': budget!.fee},
  };

  factory BuilderDraft.fromJson(Map<String, dynamic> j) => BuilderDraft(
    item: CartItem.fromJson(Map<String, dynamic>.from(j['item'] as Map)),
    step: j['step'] as int,
    cartItemId: j['cartItemId'] as String?,
    lineQuantity: j['lineQuantity'] as int?,
    lostRemovals: List<String>.from(j['lostRemovals'] as List? ?? const []),
    droppedChoices: List<String>.from(j['droppedChoices'] as List? ?? const []),
    budget: switch (j['budget']) {
      {'cap': final int cap, 'fee': final int fee} => (cap: cap, fee: fee),
      _ => null,
    },
  );
}

/// What the customer wants to spend on the plate being composed, and the part
/// of it already taken by the delivery.
typedef BudgetCap = ({int cap, int fee});

/// The last plate being composed, kept on this phone only and forgotten on
/// sign-out. Read once at startup: a page opens on it without waiting.
/// Storage failures are ignored, as for `RecentSearches`.
class BuilderDrafts {
  static const _key = 'builder.draft';
  BuilderDraft? _current;
  BuilderDraft? get current => _current;

  BuilderDraft? find(String productId, {String? cartItemId}) =>
      _current?.item.productId == productId &&
          _current?.cartItemId == cartItemId
      ? _current
      : null;

  Future<void> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw != null) {
        _current = BuilderDraft.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      }
    } catch (_) {
      _current = null;
    }
  }

  Future<void> save(BuilderDraft draft) => _store(draft);
  Future<void> clear() => _store(null);

  Future<void> _store(BuilderDraft? draft) async {
    _current = draft;
    try {
      final prefs = await SharedPreferences.getInstance();
      // Written after an await: only the latest state may land.
      final latest = _current;
      latest == null
          ? await prefs.remove(_key)
          : await prefs.setString(_key, jsonEncode(latest.toJson()));
    } catch (_) {}
  }
}
