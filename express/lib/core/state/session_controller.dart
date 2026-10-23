import '../repositories/session_storage.dart';
import 'account_state.dart';

import 'package:flutter/foundation.dart';

import '../data/demo_catalog.dart';
import '../config/app_environment.dart';
import '../config/app_locale.dart';
import '../models/order_models.dart';
import '../repositories/repositories.dart';
import '../notifications/notification_permission_service.dart';
import '../notifications/notification_token_service.dart';

/// Holds onboarding, authenticated session and delivery-zone state.
class SessionController extends AccountState {
  SessionController({
    required AuthRepository auth,
    required DeliveryRepository delivery,
    NotificationTokenService? notificationTokens,
    NotificationPermissionService? notificationPermissions,
    this.onAccountChanged,
    this.onAccountReady,
    this.onSignedOut,
    this.localPreferences,
  }) : _auth = auth,
       _delivery = delivery,
       _notificationTokens = notificationTokens,
       _notificationPermissions = notificationPermissions;

  final VoidCallback? onAccountChanged;
  final VoidCallback? onSignedOut;
  final Future<void> Function()? onAccountReady;
  bool signingOut = false;
  final SessionPreferencesStore? localPreferences;
  bool initialized = false;
  bool restoring = false;
  String? restorationError;
  String? localPreferencesError;
  String? signOutError;

  Future<void> initialize() async {
    if (restoring || initialized) return;
    restoring = true;
    restorationError = null;
    resetAccount();
    final epoch = accountEpoch;
    notifyListeners();
    try {
      final device = await localPreferences?.read('device') ?? {};
      checkAccount(epoch);
      onboardingDone = device['onboardingDone'] == true;
      languageCode = AppLocale.normalize(device['languageCode']);
      if (device['languageCode'] != null &&
          device['languageCode'] != languageCode) {
        await _savePreferences('device', {
          ...device,
          'languageCode': languageCode,
        });
        checkAccount(epoch);
      }
      if (_auth is RestorableAuthRepository &&
          await accountRequest(
            () => (_auth as RestorableAuthRepository).restoreSession(),
          )) {
        final profile = await accountRequest(() => _auth.fetchCurrentUser());
        if (profile == null) throw StateError('Profil indisponible.');
        await _acceptProfile(profile);
      }
      initialized = true;
    } on AccountChanged {
      return;
    } catch (_) {
      resetAccount();
      restorationError = 'Impossible de restaurer la session. Vérifie la connexion puis réessaie, ou reconnecte-toi.';
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  Future<void> discardRestoredSession() async {
    await signOut();
    if (signOutError == null) {
      restorationError = null;
      initialized = true;
      notifyListeners();
    }
  }

  Future<void> _acceptProfile(AppUser profile) async {
    resetAccount();
    user = profile;
    isAuthenticated = true;
    final epoch = accountEpoch;
    if (localPreferences != null) {
      final values = await accountRequest(
        () =>
            localPreferences!.read(localPreferences!.accountScope(profile.id)),
      );
      if (values['diet'] is List) {
        dietPreferences.addAll((values['diet'] as List).whereType<String>());
      }
    }
    notifyListeners();
    await loadAddresses();
    checkAccount(epoch);
    await onAccountReady?.call();
    checkAccount(epoch);
    await _notificationTokens?.register(locale: languageCode);
    checkAccount(epoch);
  }

  Future<void> _savePreferences(
    String scope,
    Map<String, dynamic> value,
  ) async {
    final epoch = accountEpoch;
    try {
      await localPreferences?.write(scope, value);
      if (isCurrentAccount(epoch)) localPreferencesError = null;
    } catch (_) {
      if (isCurrentAccount(epoch)) {
        localPreferencesError =
            'Les préférences n’ont pas été enregistrées sur cet appareil.';
      }
    }
    if (isCurrentAccount(epoch)) notifyListeners();
  }

  void _saveDevicePreferences() => _savePreferences('device', {
    'onboardingDone': onboardingDone,
    'languageCode': languageCode,
  });

  @override
  void resetAccount() {
    invalidateAccount();
    isAuthenticated = false;
    user = null;
    pendingPhone = null;
    pendingChannel = 'sms';
    authError = null;
    addresses = [];
    selectedAddress = null;
    _zone = _zones.firstOrNull ?? unavailableZone;
    addressesLoading = false;
    addressesError = null;
    notificationPreferences = {};
    preferencesLoading = false;
    preferencesReady = false;
    preferencesError = null;
    dietPreferences.clear();
    localPreferencesError = null;
    referralCode = '';
    notifPush = false;
    notifSms = false;
    notifEmail = false;
    shareUsageData = false;
    onAccountChanged?.call();
    notifyListeners();
  }

  final AuthRepository _auth;
  final DeliveryRepository _delivery;
  final NotificationTokenService? _notificationTokens;
  final NotificationPermissionService? _notificationPermissions;

  bool onboardingDone = false;
  String languageCode = AppLocale.code;
  bool isAuthenticated = false;
  AppUser? user;

  static const unavailableZone = DeliveryZone(
    id: '',
    name: 'Zone à sélectionner',
    city: '',
    served: false,
    deliveryFee: 0,
    etaMinutes: 0,
  );
  DeliveryZone _zone = AppEnvironment.useDemoData
      ? DemoCatalog.zones.first
      : unavailableZone;
  DeliveryZone get zone => _zone;

  List<DeliveryZone> _zones = AppEnvironment.useDemoData
      ? DemoCatalog.zones
      : [];
  bool zonesLoading = false;
  int _zonesRevision = 0;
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
    final owner = user?.id;
    if (owner != null && localPreferences != null) {
      _savePreferences(localPreferences!.accountScope(owner), {
        'diet': dietPreferences.toList(),
      });
    }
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
    final epoch = accountEpoch;
    if (!isAuthenticated || preferencesLoading) return;
    preferencesLoading = true;
    preferencesError = null;
    notifyListeners();
    final currentUserId = user?.id;
    try {
      final preferences = await accountRequest(
        () => _auth.fetchNotificationPreferences(),
      );
      if (user?.id != currentUserId || !isAuthenticated) return;
      notificationPreferences = preferences;
      preferencesReady = true;
    } catch (error) {
      if (error is AccountChanged) return;
      preferencesError = 'Impossible de charger tes préférences. Réessaie.';
    } finally {
      if (isCurrentAccount(epoch)) {
        preferencesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveNotificationPreference(String key, bool enabled) async {
    final epoch = accountEpoch;
    if (!isAuthenticated || preferencesLoading || !preferencesReady) return;
    preferencesLoading = true;
    preferencesError = null;
    notifyListeners();
    final currentUserId = user?.id;
    try {
      final saved = await accountRequest(
        () => _auth.saveNotificationPreferences({
          ...notificationPreferences,
          key: enabled,
        }),
      );
      if (user?.id == currentUserId && isAuthenticated)
        notificationPreferences = saved;
    } catch (error) {
      if (error is AccountChanged) return;
      preferencesError = 'La préférence n’a pas été enregistrée. Réessaie.';
    } finally {
      if (isCurrentAccount(epoch)) {
        preferencesLoading = false;
        notifyListeners();
      }
    }
  }

  String? pendingPhone;
  String pendingChannel = 'sms';
  String? authError;
  bool get needsProfile => user == null || user!.fullName.trim().isEmpty;

  void setLanguage(String code) {
    if (!AppLocale.supports(code)) return;
    languageCode = code;
    _saveDevicePreferences();
    notifyListeners();
  }

  void completeOnboarding() {
    onboardingDone = true;
    _saveDevicePreferences();
    notifyListeners();
  }

  void setZone(DeliveryZone zone) {
    _zone =
        _zones.where((item) => item.id == zone.id).firstOrNull ??
        unavailableZone;
    notifyListeners();
  }

  Future<void> loadZones() async {
    final revision = ++_zonesRevision;
    final selectedId = _zone.id;
    zonesLoading = true;
    zonesError = null;
    _zones = [];
    _zone = unavailableZone;
    notifyListeners();
    try {
      // Zones are public, independent of account transitions.
      final zones = await _delivery.fetchZones();
      if (revision != _zonesRevision) return;
      _zones = zones;
      final preferredId = selectedAddress?.zoneId ?? selectedId;
      _zone =
          _zones.where((item) => item.id == preferredId).firstOrNull ??
          (selectedAddress == null ? _zones.firstOrNull : null) ??
          unavailableZone;
    } catch (e) {
      if (revision != _zonesRevision) return;
      zonesError = 'Impossible de charger les zones de livraison. Réessaie.';
    } finally {
      if (revision == _zonesRevision) {
        zonesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> requestOtp(String destination, {String channel = 'sms'}) async {
    if (signingOut) throw const AccountChanged();
    await accountRequest(() => _auth.requestOtp(destination, channel: channel));
    pendingPhone = destination;
    pendingChannel = channel;
    authError = null;
  }

  Future<bool> verifyOtp(String code) async {
    if (signingOut) return false;
    final epoch = accountEpoch;
    authError = null;
    try {
      final ok = await accountRequest(
        () => _auth.verifyOtp(pendingPhone ?? '', code),
      );
      if (!ok) {
        authError = 'Code incorrect ou expiré. Demande un nouveau code.';
        notifyListeners();
        return false;
      }
      final profile = await accountRequest(() => _auth.fetchCurrentUser());
      if (profile == null) {
        throw StateError('Impossible de charger le profil. Reconnecte-toi.');
      }
      await _acceptProfile(profile);
      return true;
    } on AccountChanged {
      return false;
    } catch (error) {
      if (!isCurrentAccount(epoch) && !isAuthenticated) return false;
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
    user = await accountRequest(() => _auth.saveProfile(updated));
    notifyListeners();
  }

  Future<void> signOut() async {
    if (signingOut) return;
    signingOut = true;
    signOutError = null;
    resetAccount();
    onSignedOut?.call();
    if (_auth is AccountScopedAuthRepository) {
      (_auth as AccountScopedAuthRepository).invalidatePendingAuthentication();
    }
    final unregister =
        (_notificationTokens?.unregister() ?? Future<void>.value()).catchError((
          Object error,
        ) {
          debugPrint('FCM unregister failed: $error');
        });
    final logout = _auth is AccountScopedAuthRepository
        ? (_auth as AccountScopedAuthRepository).logoutAfterDeviceCleanup(
            unregister,
          )
        : _auth.logout();
    try {
      await Future.wait([
        unregister,
        logout.catchError((Object error) {
          if (error is SessionPersistenceException) {
            signOutError = 'Effacement local non confirmé. Réessaie la déconnexion avant de fermer l’application.';
          }
          debugPrint('Logout unavailable: ${error.runtimeType}');
        }),
      ]);
    } finally {
      signingOut = false;
      notifyListeners();
    }
  }

  Future<bool> enablePushNotifications() async {
    final epoch = accountEpoch;
    final permissions = _notificationPermissions;
    final tokens = _notificationTokens;
    if (permissions == null || tokens == null) return false;
    final status = await permissions.requestPermission();
    checkAccount(epoch);
    final enabled = status.name == 'authorized' || status.name == 'provisional';
    if (enabled) {
      await tokens.register(locale: languageCode);
      checkAccount(epoch);
      setNotificationPrefs(push: true);
    }
    return enabled;
  }

  Future<void> disablePushNotifications() async {
    final epoch = accountEpoch;
    await _notificationTokens?.unregister();
    checkAccount(epoch);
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
    final epoch = accountEpoch;
    addressesLoading = true;
    addressesError = null;
    notifyListeners();
    try {
      addresses = await accountRequest(() => _delivery.fetchAddresses());
      selectedAddress ??=
          addresses.where((a) => a.isDefault).firstOrNull ??
          addresses.firstOrNull;
      final zoneMatch = _zones
          .where((z) => z.id == selectedAddress?.zoneId)
          .firstOrNull;
      _zone = zoneMatch ?? unavailableZone;
    } catch (e) {
      if (e is AccountChanged) return;
      addressesError = e.toString();
      debugPrint('loadAddresses failed: $e');
    } finally {
      if (isCurrentAccount(epoch)) {
        addressesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveAddress(Address address) async {
    final epoch = accountEpoch;
    final saved = await accountRequest(() => _delivery.upsertAddress(address));
    await loadAddresses();
    checkAccount(epoch);
    selectAddress(
      addresses.where((item) => item.id == saved.id).firstOrNull ?? saved,
    );
  }

  Future<void> deleteAddress(String id) async {
    await accountRequest(() => _delivery.deleteAddress(id));
    if (selectedAddress?.id == id) selectedAddress = null;
    await loadAddresses();
  }

  void selectAddress(Address address) {
    selectedAddress = address;
    final zoneMatch = _zones.where((z) => z.id == address.zoneId).firstOrNull;
    _zone = zoneMatch ?? unavailableZone;
    notifyListeners();
  }
}

extension FirstOrNullExt<E> on Iterable<E> {
  E? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
