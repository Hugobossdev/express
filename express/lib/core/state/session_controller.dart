import 'package:flutter/foundation.dart';

import '../data/demo_catalog.dart';
import '../models/order_models.dart';
import '../repositories/repositories.dart';
import '../notifications/notification_permission_service.dart';
import '../notifications/notification_token_service.dart';

/// Holds onboarding, authenticated session and delivery-zone state.
class SessionController extends ChangeNotifier {
  SessionController({
    required AuthRepository auth,
    required DeliveryRepository delivery,
    NotificationTokenService? notificationTokens,
    NotificationPermissionService? notificationPermissions,
  }) : _auth = auth,
       _delivery = delivery,
       _notificationTokens = notificationTokens,
       _notificationPermissions = notificationPermissions;

  final AuthRepository _auth;
  final DeliveryRepository _delivery;
  final NotificationTokenService? _notificationTokens;
  final NotificationPermissionService? _notificationPermissions;

  bool onboardingDone = false;
  String languageCode = 'fr';
  bool isAuthenticated = false;
  AppUser? user;

  DeliveryZone _zone = DemoCatalog.zones.first;
  DeliveryZone get zone => _zone;

  List<DeliveryZone> _zones = DemoCatalog.zones;
  List<DeliveryZone> get allZones => List.unmodifiable(_zones);
  String? zonesError;

  List<Address> addresses = [];
  Address? selectedAddress;
  bool addressesLoading = false;
  String? addressesError;

  String referralCode = 'MIA-DEMO-2024';
  final Set<String> dietPreferences = <String>{};

  void toggleDietPreference(String tag) {
    if (!dietPreferences.remove(tag)) dietPreferences.add(tag);
    notifyListeners();
  }

  bool notifPush = true;
  bool notifSms = false;
  bool notifEmail = true;
  bool shareUsageData = false;
  Map<String, bool> notificationPreferences = {};
  bool preferencesLoading = false;
  bool preferencesReady = false;
  String? preferencesError;

  Future<void> loadNotificationPreferences() async {
    if (!isAuthenticated || preferencesLoading) return;
    preferencesLoading = true;
    preferencesError = null;
    notifyListeners();
    final currentUserId = user?.id;
    try {
      final preferences = await _auth.fetchNotificationPreferences();
      if (user?.id != currentUserId || !isAuthenticated) return;
      notificationPreferences = preferences;
      preferencesReady = true;
    } catch (error) {
      preferencesError = 'Impossible de charger tes préférences. Réessaie.';
    } finally {
      preferencesLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveNotificationPreference(String key, bool enabled) async {
    if (!isAuthenticated || preferencesLoading || !preferencesReady) return;
    preferencesLoading = true;
    preferencesError = null;
    notifyListeners();
    final currentUserId = user?.id;
    try {
      final saved = await _auth.saveNotificationPreferences({
        ...notificationPreferences,
        key: enabled,
      });
      if (user?.id == currentUserId && isAuthenticated)
        notificationPreferences = saved;
    } catch (error) {
      preferencesError = 'La préférence n’a pas été enregistrée. Réessaie.';
    } finally {
      preferencesLoading = false;
      notifyListeners();
    }
  }

  String? pendingPhone;
  String pendingChannel = 'sms';
  String? authError;
  bool get needsProfile => user == null || user!.fullName.trim().isEmpty;

  void setLanguage(String code) {
    languageCode = code;
    notifyListeners();
  }

  void completeOnboarding() {
    onboardingDone = true;
    notifyListeners();
  }

  void setZone(DeliveryZone zone) {
    _zone = zone;
    notifyListeners();
  }

  Future<void> loadZones() async {
    zonesError = null;
    try {
      final zones = await _delivery.fetchZones();
      if (zones.isNotEmpty) {
        _zones = zones;
        final selected = _zones
            .where((item) => item.id == _zone.id)
            .firstOrNull;
        _zone = selected ?? _zones.first;
      }
    } catch (e) {
      zonesError = e.toString();
      debugPrint('loadZones failed: $e');
    }
    notifyListeners();
  }

  Future<void> requestOtp(String destination, {String channel = 'sms'}) async {
    await _auth.requestOtp(destination, channel: channel);
    pendingPhone = destination;
    pendingChannel = channel;
    authError = null;
  }

  Future<bool> verifyOtp(String code) async {
    authError = null;
    try {
      final ok = await _auth.verifyOtp(pendingPhone ?? '', code);
      if (ok) {
        user = await _auth.fetchCurrentUser();
        if (user == null) {
          throw StateError('Impossible de charger le profil. Reconnecte-toi.');
        }
        isAuthenticated = true;
        addresses = [];
        selectedAddress = null;
        notifyListeners();
        await loadAddresses();
        try {
          await _notificationTokens?.register(locale: languageCode);
        } catch (error) {
          debugPrint('FCM registration failed: $error');
        }
      }
      if (!ok) authError = 'Code incorrect ou expiré. Demande un nouveau code.';
      return ok;
    } catch (error) {
      authError = error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? email,
  }) async {
    final current = user;
    if (current == null) return;
    final updated = current.copyWith(
      fullName: fullName,
      phone: phone,
      email: email,
    );
    user = await _auth.saveProfile(updated);
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await _notificationTokens?.unregister();
    } catch (error) {
      debugPrint('FCM unregister failed: $error');
    }
    try {
      await _auth.logout();
    } catch (error) {
      debugPrint('Remote logout unavailable: $error');
    } finally {
      isAuthenticated = false;
      user = null;
      pendingPhone = null;
      pendingChannel = 'sms';
      addresses = [];
      selectedAddress = null;
      notificationPreferences = {};
      preferencesReady = false;
      preferencesError = null;
      notifyListeners();
    }
  }

  Future<bool> enablePushNotifications() async {
    final permissions = _notificationPermissions;
    final tokens = _notificationTokens;
    if (permissions == null || tokens == null) return false;
    final status = await permissions.requestPermission();
    final enabled = status.name == 'authorized' || status.name == 'provisional';
    if (enabled) {
      await tokens.register(locale: languageCode);
      setNotificationPrefs(push: true);
    }
    return enabled;
  }

  Future<void> disablePushNotifications() async {
    await _notificationTokens?.unregister();
    setNotificationPrefs(push: false);
  }

  void setNotificationPrefs({bool? push, bool? sms, bool? email}) {
    notifPush = push ?? notifPush;
    notifSms = sms ?? notifSms;
    notifEmail = email ?? notifEmail;
    notifyListeners();
  }

  void setShareUsageData(bool value) {
    shareUsageData = value;
    notifyListeners();
  }

  Future<void> loadAddresses() async {
    addressesLoading = true;
    addressesError = null;
    notifyListeners();
    try {
      addresses = await _delivery.fetchAddresses();
      selectedAddress ??=
          addresses.where((a) => a.isDefault).firstOrNull ??
          addresses.firstOrNull;
      final zoneMatch = _zones
          .where((z) => z.id == selectedAddress?.zoneId)
          .firstOrNull;
      if (zoneMatch != null) _zone = zoneMatch;
    } catch (e) {
      addressesError = e.toString();
      debugPrint('loadAddresses failed: $e');
    } finally {
      addressesLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveAddress(Address address) async {
    final saved = await _delivery.upsertAddress(address);
    await loadAddresses();
    selectAddress(
      addresses.where((item) => item.id == saved.id).firstOrNull ?? saved,
    );
  }

  Future<void> deleteAddress(String id) async {
    await _delivery.deleteAddress(id);
    if (selectedAddress?.id == id) selectedAddress = null;
    await loadAddresses();
  }

  void selectAddress(Address address) {
    selectedAddress = address;
    final zoneMatch = _zones.where((z) => z.id == address.zoneId).firstOrNull;
    if (zoneMatch != null) _zone = zoneMatch;
    notifyListeners();
  }
}

extension FirstOrNullExt<E> on Iterable<E> {
  E? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
