import 'package:flutter/foundation.dart';

import '../models/cart_models.dart';
import '../models/order_models.dart';
import '../repositories/repositories.dart';
import '../validation/auth_error_message.dart';
import '../notifications/notification_permission_service.dart';
import '../notifications/notification_token_service.dart';
import '../session/session_persistence.dart';
import '../validation/user_error_message.dart';

/// Holds onboarding, authenticated session and delivery-zone state.
class SessionController extends ChangeNotifier {
  SessionController({
    required this._auth,
    required this._delivery,
    this._notificationTokens,
    this._notificationPermissions,
    this._persistence,
  });

  final AuthRepository _auth;
  final DeliveryRepository _delivery;
  final NotificationTokenService? _notificationTokens;
  final NotificationPermissionService? _notificationPermissions;
  final SessionPersistence? _persistence;

  /// Completes once the stored onboarding flag and session were read back.
  /// The splash screen waits for it before choosing the first route.
  Future<void> startup = Future.value();

  /// Reads the stored onboarding flag and resumes the stored session, if any.
  Future<void> restore() async {
    final persistence = _persistence;
    if (persistence == null) return;
    if (await persistence.readOnboardingDone() && !onboardingDone) {
      onboardingDone = true;
      notifyListeners();
    }
    if (isAuthenticated || !await persistence.restoreTokens()) return;
    var generation = revision;
    try {
      final loadedUser = await _auth.fetchCurrentUser();
      if (generation != revision || isAuthenticated) return;
      if (loadedUser == null) throw StateError('Profil indisponible.');
      user = loadedUser;
      isAuthenticated = true;
      _boundary(true);
      generation = revision;
      notifyListeners();
    } catch (error) {
      // A rejected session already ended through onSessionExpired; any other
      // failure leaves the customer signed out for this launch only: the
      // tokens leave memory too, or guest screens would act on the account.
      if (generation == revision && !isAuthenticated) {
        persistence.suspendTokens();
      }
      if (kDebugMode) debugPrint('Stored session not resumed: $error');
      return;
    }
    await loadAddresses();
    if (generation != revision) return;
    try {
      notifPush =
          await _notificationTokens?.register(locale: languageCode) ?? false;
      if (generation == revision) notifyListeners();
    } catch (error) {
      if (kDebugMode) debugPrint('FCM registration failed: $error');
    }
  }

  int revision = 0;
  void Function(bool)? onSessionChanged;
  String? returnLocation;

  /// Choices a guest asked to save: signing in rebuilds every other state.
  CartItem? pendingComposition;
  String takeReturnLocation() {
    final value = returnLocation;
    returnLocation = null;
    return value ?? '/accueil';
  }

  void _boundary(bool authenticated) {
    revision++;
    onSessionChanged?.call(authenticated);
  }

  bool onboardingDone = false;
  String languageCode = 'fr';
  bool isAuthenticated = false;
  AppUser? user;

  DeliveryZone _zone = const DeliveryZone(
    id: '',
    name: 'Choisir une zone',
    city: '',
    served: false,
    deliveryFee: 0,
    etaMinutes: 0,
  );
  DeliveryZone get zone => _zone;

  List<DeliveryZone> _zones = [];
  bool zonesLoading = false;
  DateTime? zonesLastSuccessfulRead;
  int _zonesGeneration = 0;
  bool get zonesStale => zonesLastSuccessfulRead != null && zonesError != null;
  List<DeliveryZone> get allZones => List.unmodifiable(_zones);
  String? zonesError;

  List<Address> addresses = [];
  Address? selectedAddress;
  bool addressesLoading = false;
  String? addressesError;

  bool notifPush = false;
  bool pushBusy = false;
  String? pushError;
  Map<String, bool> notificationPreferences = {};
  Map<String, bool> notificationChannels = const {};
  bool get emailChannelAvailable => notificationChannels['email'] == true;
  bool get smsChannelAvailable => notificationChannels['sms'] == true;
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
      try {
        notificationChannels = await _auth.fetchNotificationChannels();
      } catch (_) {
        // Unknown channels stay hidden: never show a toggle that controls nothing.
        notificationChannels = const {};
      }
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
      }, confirmMarketingConsent: key == 'promotions');
      if (user?.id == currentUserId && isAuthenticated) {
        notificationPreferences = saved;
      }
    } catch (error) {
      preferencesError = 'La préférence n’a pas été enregistrée. Réessaie.';
    } finally {
      preferencesLoading = false;
      notifyListeners();
    }
  }

  String? pendingPhone;

  /// When the last code stops being accepted, as announced by the server.
  DateTime? otpExpiresAt;

  /// The server accepts 5 tries per code (`attempts < 5`), then refuses even
  /// the right one: mirrored here so the customer is told to resend.
  static const otpMaxAttempts = 5;
  int otpFailures = 0;
  bool get otpLocked => otpFailures >= otpMaxAttempts;
  String pendingChannel = 'sms';
  String? authError;
  bool get needsProfile => user == null || user!.fullName.trim().isEmpty;

  /// First screen after launch. A sign-up left before the name was saved
  /// resumes on the profile step instead of entering the app nameless.
  String get launchLocation => !onboardingDone
      ? '/onboarding'
      : isAuthenticated && needsProfile
      ? '/inscription'
      : '/accueil';

  void setLanguage(String code) {
    languageCode = 'fr';
    notifyListeners();
  }

  /// A saved address of [zone] (default first), or null when none exists.
  Address? _addressIn(DeliveryZone zone) {
    final inZone = addresses.where((a) => a.zoneId == zone.id);
    return inZone.where((a) => a.isDefault).firstOrNull ?? inZone.firstOrNull;
  }

  void completeOnboarding() {
    onboardingDone = true;
    _persistence?.saveOnboardingDone();
    notifyListeners();
  }

  void setZone(DeliveryZone zone) {
    _zone = zone;
    if (selectedAddress?.zoneId != zone.id) selectedAddress = _addressIn(zone);
    notifyListeners();
  }

  Future<void> loadZones() async {
    final generation = ++_zonesGeneration;
    zonesError = null;
    zonesLoading = true;
    notifyListeners();
    try {
      final zones = await _delivery.fetchZones();
      if (generation != _zonesGeneration) return;
      zonesLastSuccessfulRead = DateTime.now();
      _zones = zones;
      if (zones.isEmpty) {
        _zone = const DeliveryZone(
          id: '',
          name: 'Aucune zone desservie',
          city: '',
          served: false,
          deliveryFee: 0,
          etaMinutes: 0,
        );
      } else {
        // Zones the customer can order from come first on every screen.
        _zones = [
          ...zones.where((z) => z.orderable),
          ...zones.where((z) => !z.orderable),
        ];
        DeliveryZone? byId(String? id) =>
            id == null ? null : _zones.where((z) => z.id == id).firstOrNull;
        // Keep the customer's zone; after a failed first load the current
        // zone is a placeholder, so fall back on their addresses before the
        // first zone of the list.
        _zone =
            byId(_zone.id) ??
            byId(selectedAddress?.zoneId) ??
            byId(addresses.where((a) => a.isDefault).firstOrNull?.zoneId) ??
            _zones.where((z) => z.orderable).firstOrNull ??
            _zones.first;
      }
    } catch (e) {
      zonesError = userErrorMessage(e);
      if (kDebugMode) debugPrint('loadZones failed: $e');
    }
    if (generation != _zonesGeneration) return;
    if (selectedAddress?.zoneId != _zone.id) {
      selectedAddress = _addressIn(_zone);
    }
    zonesLoading = false;
    notifyListeners();
  }

  Future<void> requestOtp(String destination, {String channel = 'sms'}) async {
    final validity = await _auth.requestOtp(destination, channel: channel);
    otpExpiresAt = validity == null ? null : DateTime.now().add(validity);
    otpFailures = 0;
    pendingPhone = destination;
    pendingChannel = channel;
    authError = null;
  }

  Future<bool> verifyOtp(String code) async {
    authError = null;
    bool credentialsIssued = false;
    var generation = revision;
    try {
      final ok = await _auth.verifyOtp(pendingPhone ?? '', code);
      if (generation != revision) return false;
      if (ok) {
        credentialsIssued = true;
        final loadedUser = await _auth.fetchCurrentUser();
        if (generation != revision) return false;
        user = loadedUser;
        if (user == null) {
          throw StateError('Impossible de charger le profil. Reconnecte-toi.');
        }
        isAuthenticated = true;
        _boundary(true);
        generation = revision;
        addresses = [];
        selectedAddress = null;
        notifyListeners();
        await loadAddresses();
        if (generation != revision) return false;
        try {
          final registered =
              await _notificationTokens?.register(locale: languageCode) ??
              false;
          if (generation != revision) return false;
          notifPush = registered;
          notifyListeners();
        } catch (error) {
          if (kDebugMode) debugPrint('FCM registration failed: $error');
        }
      }
      if (!ok) {
        otpFailures++;
        final left = otpMaxAttempts - otpFailures;
        authError = left <= 0
            ? 'Trop d’essais pour ce code. Demande un nouveau code.'
            : 'Code incorrect ou expiré. Encore $left essai${left > 1 ? 's' : ''}.';
        notifyListeners();
      }
      return ok;
    } catch (error) {
      if (generation != revision) return false;
      if (credentialsIssued) {
        try {
          await _auth.logout();
        } catch (_) {}
        isAuthenticated = false;
        user = null;
        pendingPhone = null;
      }
      authError = credentialsIssued
          ? 'La connexion n’a pas pu être finalisée. Demande un nouveau code.'
          : authErrorMessage(
              error,
              fallback: 'Le code n’a pas pu être vérifié. Réessaie ou demande un nouveau code.',
            );
      notifyListeners();
      return false;
    }
  }

  /// The API saves only the display name; phone and e-mail are sign-in
  /// identifiers it does not let the customer change.
  Future<void> updateProfile({required String fullName}) =>
      _replaceUser(() => _auth.saveProfile(user!.copyWith(fullName: fullName)));

  /// Sends a code to a new phone or e-mail; returns how long it is valid.
  Future<Duration?> requestContactChange(String destination, String channel) {
    if (!isAuthenticated) {
      throw StateError('Connecte-toi avant de modifier tes coordonnées.');
    }
    return _auth.requestContactChange(destination, channel: channel);
  }

  /// Saves the new contact once its code is confirmed.
  Future<void> confirmContactChange(String code) =>
      _replaceUser(() => _auth.verifyContactChange(code));

  /// Uploads a profile picture, or removes it when [bytes] is null.
  Future<void> setAvatar(List<int>? bytes) =>
      _replaceUser(() => _auth.updateAvatar(bytes));

  Future<void> _replaceUser(Future<AppUser> Function() save) async {
    final current = user;
    if (current == null || !isAuthenticated) {
      throw StateError('Connecte-toi avant de modifier ton profil.');
    }
    final saved = await save();
    if (!isAuthenticated || user?.id != current.id) {
      throw StateError('La session a changé. Reconnecte-toi.');
    }
    user = saved;
    notifyListeners();
  }

  Future<void> signOut() async {
    // Hide data at once; the device deletion needs the access token, so the
    // server session is revoked only after it (bounded: the stored refresh
    // token is forgotten by logout, so it must not wait on a slow network).
    // The token leaves the client first: guest screens must not act with it.
    final revokePush = _notificationTokens?.unregister();
    _auth.detachSession();
    expireSession(message: null);
    try {
      await revokePush?.timeout(const Duration(seconds: 5));
    } catch (e) {
      if (kDebugMode) debugPrint('Push revocation unavailable: $e');
    }
    try {
      await _auth.logout();
    } catch (e) {
      if (kDebugMode) debugPrint('Remote logout unavailable: $e');
    }
  }

  void expireSession({
    String? message = 'Ta session a expiré. Reconnecte-toi.',
  }) {
    isAuthenticated = false;
    user = null;
    notifPush = false;
    pendingPhone = null;
    otpExpiresAt = null;
    otpFailures = 0;
    pendingChannel = 'sms';
    addresses = [];
    selectedAddress = null;
    notificationPreferences = {};
    notificationChannels = const {};
    preferencesReady = false;
    preferencesError = null;
    preferencesLoading = false;
    addressesLoading = false;
    addressesError = null;
    returnLocation = null;
    pendingComposition = null;
    _boundary(false);
    authError = message;
    notifyListeners();
  }

  Future<bool> enablePushNotifications() async {
    if (pushBusy) return false;
    final permissions = _notificationPermissions;
    final tokens = _notificationTokens;
    if (!isAuthenticated || permissions == null || tokens == null) {
      pushError = 'Connecte-toi pour activer les notifications.';
      notifyListeners();
      return false;
    }
    pushBusy = true;
    pushError = null;
    notifyListeners();
    try {
      final userId = user?.id;
      final status = await permissions.requestPermission();
      if (!isAuthenticated || user?.id != userId) return false;
      if (status.name != 'authorized' && status.name != 'provisional') {
        pushError = 'Autorise les notifications dans les réglages de ton appareil ou navigateur.';
        return false;
      }
      final enabled = await tokens.register(
        locale: languageCode,
        explicitlyEnabled: true,
      );
      if (!isAuthenticated || user?.id != userId) return false;
      notifPush = enabled;
      if (!notifPush) {
        pushError = 'Activation impossible. Vérifie ta connexion et réessaie.';
      }
      return notifPush;
    } catch (_) {
      pushError = 'Les notifications sont indisponibles sur cet appareil ou ne sont pas configurées.';
      return false;
    } finally {
      pushBusy = false;
      notifyListeners();
    }
  }

  Future<void> disablePushNotifications() async {
    if (pushBusy) return;
    pushBusy = true;
    pushError = null;
    notifyListeners();
    try {
      await _notificationTokens?.unregister(disable: true);
      notifPush = false;
    } catch (_) {
      notifPush = false;
      pushError = 'Désactivation locale enregistrée. Reconnecte-toi pour confirmer la synchronisation.';
    } finally {
      pushBusy = false;
      notifyListeners();
    }
  }

  Future<void> loadAddresses() async {
    final generation = revision;
    addressesLoading = true;
    addressesError = null;
    notifyListeners();
    try {
      final loaded = await _delivery.fetchAddresses();
      if (generation != revision) return;
      addresses = loaded;
      selectedAddress ??=
          addresses.where((a) => a.isDefault).firstOrNull ??
          addresses.firstOrNull;
      final zoneMatch = _zones
          .where((z) => z.id == selectedAddress?.zoneId)
          .firstOrNull;
      if (zoneMatch != null) _zone = zoneMatch;
    } catch (e) {
      if (generation != revision) return;
      addressesError = userErrorMessage(e);
      if (kDebugMode) debugPrint('loadAddresses failed: $e');
    } finally {
      if (generation == revision) {
        addressesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveAddress(Address address) async {
    final generation = revision;
    final saved = await _delivery.upsertAddress(address);
    if (generation != revision) return;
    await loadAddresses();
    if (generation != revision) return;
    selectAddress(
      addresses.where((item) => item.id == saved.id).firstOrNull ?? saved,
    );
  }

  Future<void> deleteAddress(String id) async {
    final generation = revision;
    await _delivery.deleteAddress(id);
    if (generation != revision) return;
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
