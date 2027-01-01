import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/order_models.dart';
import '../../core/repositories/http_api_client.dart';
import '../../core/repositories/repositories.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/order_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/accessible_actions.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../core/validation/user_error_message.dart';
import '../../theme.dart';
import 'payment_method_picker.dart';
import 'payment_preferences.dart';

/// One server-backed payment surface for checkout, history and accepted Cake quotes.
///
/// The customer picks a method in a flat list (Orange Money, MTN MoMo, Moov
/// Money, Wave, card, and cash when allowed). Each tap on « Payer » is a new
/// server attempt; a failed attempt keeps the order payable until it expires.
class ServerPaymentPage extends StatefulWidget {
  const ServerPaymentPage({super.key, this.orderId, this.groupId});
  final String? orderId;

  /// Group paid here: the cart above this page then holds everyone's dishes.
  final String? groupId;

  /// Interval of automatic checks while the customer validates on the phone.
  static Duration pollInterval = const Duration(seconds: 4);

  /// After this delay, automatic checks stop and the customer checks manually.
  static Duration pollTimeout = const Duration(minutes: 3);

  @override
  State<ServerPaymentPage> createState() => _ServerPaymentPageState();
}

class _ServerPaymentPageState extends State<ServerPaymentPage>
    with WidgetsBindingObserver {
  late OrderRepository _repository;
  PaymentOptions? _options;
  CustomerOrder? _order;
  bool _busy = false, _loading = true;
  String? _error, _cartError, _outcome;

  // Method selection (channel id or [kCashOnDelivery]) and payer fields.
  String? _selected;
  String? _phoneError;
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _scroll = ScrollController();
  bool _preferencesApplied = false;

  // Latest attempt and its follow-up (phone validation, external page).
  PaymentAttempt? _attempt;
  bool _externalOpened = false;
  Timer? _poll;
  // A slow check outlives the 4 s tick: never run two at once.
  bool _polling = false;
  DateTime? _pollUntil;
  bool _pollExpired = false;
  // L'opérateur n'a jamais répondu à la dernière tentative : le serveur refuse toute nouvelle tentative.
  bool _paymentUncertain = false;

  bool get _uncertain =>
      _repository.creationAttempt != null &&
      _repository.creationAttempt!.order == null;
  bool get _simulation => _order != null
      ? _order!.simulatedPayment
      : _options?.mode == PaymentMode.simulation;
  bool get _sandbox =>
      (_order?.paymentEnvironment ?? _options?.environment) ==
      PaymentEnvironment.test;
  bool get _onlineOrder =>
      _order != null &&
      _order!.paymentMethodLabel != kCashOnDeliveryLabel &&
      !_order!.isFree;
  bool get _terminal =>
      _order != null &&
      (![
            PaymentStatus.pending,
            PaymentStatus.processing,
          ].contains(_order!.paymentStatus) ||
          _order!.isTerminated);
  bool get _waitingPhone =>
      _attempt != null &&
      _attempt!.active &&
      _attempt!.nextAction is AwaitPhoneConfirmation;
  bool get _cardSimulation =>
      _attempt != null &&
      _attempt!.active &&
      _attempt!.nextAction is SimulateCardPayment;
  bool get _waitingExternal =>
      _attempt != null &&
      _attempt!.active &&
      _attempt!.nextAction is OpenPaymentPage &&
      _externalOpened;

  List<PaymentChannel> get _channels => _options?.channels ?? const [];
  bool get _cashAllowed =>
      _order == null && !_uncertain && _options?.cashOnDelivery == true;
  PaymentChannel? get _channel =>
      _channels.where((c) => c.id == _selected).firstOrNull;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository = context.read<OrderRepository>();
    _otp.addListener(_fieldsChanged);
    _phone.addListener(_fieldsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _fieldsChanged() {
    if (mounted) setState(() => _phoneError = null);
  }

  @override
  void didUpdateWidget(covariant ServerPaymentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId && _order?.id != widget.orderId) {
      _stopPolling();
      _order = null;
      _outcome = null;
      _attempt = null;
      _paymentUncertain = false;
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    _phone.dispose();
    _otp.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        !_loading &&
        _order != null &&
        _onlineOrder &&
        !_terminal) {
      _load(verify: true);
    }
  }

  Future<void> _load({bool verify = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (_order == null) _options = null;
    });
    try {
      final id = widget.orderId ?? _repository.creationAttempt?.order?.id;
      if (id != null) {
        var order = await _repository.fetchOrder(id);
        if (order == null) throw const ApiException('Commande introuvable.');
        final payable =
            [
              PaymentStatus.pending,
              PaymentStatus.processing,
            ].contains(order.paymentStatus) &&
            !order.isTerminated &&
            order.paymentMethodLabel != kCashOnDeliveryLabel;
        if (verify && payable) {
          final refresh = await _repository.refreshPayment(id);
          _applyRefresh(refresh);
          order = await _repository.fetchOrder(id);
          if (order == null) throw const ApiException('Commande introuvable.');
        }
        if (!mounted) return;
        _order = order;
        await _consumeCart(order);
        if (payable && _options == null) {
          _options = await _repository.fetchPaymentOptions();
        }
        _restoreAttempt(order, payable);
        if (mounted && widget.orderId == null) {
          context.go(
            '${AppRoutes.payment}?commande=${Uri.encodeQueryComponent(order.id)}',
          );
        }
      } else if (!_uncertain) {
        final options = await _repository.fetchPaymentOptions();
        if (!mounted) return;
        _options = options;
      }
      // Convenience only: never delays or blocks the payment page.
      unawaited(_applyPreferences());
      if (mounted && _terminal) _stopPolling();
    } catch (e) {
      if (mounted && !_explainUncertain(e)) {
        _error = e is ApiException
            ? apiErrorMessage(e)
            : 'Chargement impossible. Réessaie.';
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// PAY-07 : l'opérateur n'a pas répondu à cette tentative. Le serveur refuse
  /// un second push (double débit) : on l'explique au lieu d'attendre.
  bool _explainUncertain(Object e) {
    if (e is! ApiException || e.code != 'PAYMENT_UNCERTAIN') return false;
    _stopPolling();
    _attempt = null;
    _paymentUncertain = true;
    _error = apiErrorMessage(e);
    return true;
  }

  /// A rebuilt page resumes the session's latest attempt (waiting state).
  void _restoreAttempt(CustomerOrder order, bool payable) {
    if (!payable) return;
    final saved = _repository.latestAttempt(order.id);
    if (saved == null || _attempt?.id == saved.id) return;
    _attempt = saved;
    if (!saved.active) return;
    if (saved.nextAction is OpenPaymentPage) _externalOpened = true;
    if (saved.nextAction is AwaitPhoneConfirmation && _poll == null) {
      _startPolling(order.id);
    }
  }

  /// Remembered method and number on this device; account number otherwise.
  Future<void> _applyPreferences() async {
    if (_preferencesApplied || _options == null) return;
    _preferencesApplied = true;
    String? accountPhone;
    try {
      accountPhone = context.read<SessionController>().user?.phone;
    } on ProviderNotFoundException {
      accountPhone = null;
    }
    final account = normalizeIvorianPhone(accountPhone ?? '');
    if (_phone.text.isEmpty && account != null) _phone.text = account;
    final saved = await PaymentPreferences.load();
    if (!mounted) return;
    final available = {
      ..._channels.map((c) => c.id),
      if (_cashAllowed) kCashOnDelivery,
    };
    setState(() {
      if (_selected == null && available.contains(saved.channel)) {
        _selected = saved.channel;
      }
      // The number used last time wins over the account number, unless typed.
      if (saved.phone != null &&
          (_phone.text.isEmpty || _phone.text == account)) {
        _phone.text = saved.phone!;
      }
    });
  }

  void _applyRefresh(PaymentRefresh refresh) {
    final attempt = refresh.attempt;
    if (attempt == null) return;
    final previous = _attempt;
    if (previous != null && previous.id == attempt.id) {
      _attempt = PaymentAttempt(
        id: attempt.id,
        channel: attempt.channel,
        status: attempt.status,
        amount: previous.amount,
        nextAction: previous.nextAction,
        failureMessage: attempt.failureMessage,
        payerPhoneLast4: previous.payerPhoneLast4,
        environment: previous.environment,
      );
    } else if (attempt.failed) {
      _attempt = attempt;
    }
    if (_attempt != null && !_attempt!.active) _stopPolling();
  }

  Future<void> _consumeCart(CustomerOrder order) async {
    final attempt = _repository.creationAttempt;
    if (attempt?.order?.id != order.id) return;
    final cart = context.read<CartController>();
    try {
      await cart.consumeCreatedOrder(order.id, attempt!.items);
      _repository.acknowledgeCartConsumption(order.id);
      if (mounted) _cartError = null;
    } catch (_) {
      if (mounted) {
        _cartError =
            'La commande existe. La mise à jour du panier reste à vérifier.';
      }
    }
  }

  /// Creates the order (checkout) or replays an uncertain creation.
  /// [method] defaults to the online provider. Returns null when nothing is
  /// left to pay online (cash, 0 F): the tracking page is then open.
  Future<CustomerOrder?> _createOrder({String? method}) async {
    CustomerOrder order;
    if (_repository.creationAttempt != null) {
      order = await _repository.retryOrderCreation();
    } else {
      final cart = context.read<CartController>();
      final session = context.read<SessionController>();
      final address =
          session.addresses
              .where((a) => widget.groupId != null && a.id == cart.addressId)
              .firstOrNull ??
          session.selectedAddress;
      if (_options == null || address == null || !cart.readyToPay) {
        throw const ApiException(
          'Recalcule le devis dans le panier avant de créer la commande.',
        );
      }
      order = await context.read<OrderController>().create(
        // Kept with the attempt to empty the personal cart: nothing to take
        // from it for a group, even when checked later from another screen.
        items: widget.groupId == null
            ? cart.items.map(OrderItem.fromCartItem).toList()
            : const [],
        address: address,
        subtotal: cart.quote.subtotal,
        deliveryFee: cart.quote.deliveryFee,
        serviceFee: cart.quote.serviceFee,
        discount: cart.quote.discount,
        paymentMethodLabel: method ?? _options!.provider,
        quoteId: cart.quote.quoteId,
        instructions: cart.orderInstructions,
        slot: cart.deliverySlot,
      );
    }
    if (!mounted) return null;
    _order = order;
    await _consumeCart(order);
    // Cash on delivery or 0 F: no online payment step, the order is already confirmed.
    if (mounted &&
        (order.isFree || order.paymentMethodLabel == kCashOnDeliveryLabel)) {
      context.go('${AppRoutes.tracking}/${Uri.encodeComponent(order.id)}');
      return null;
    }
    return order;
  }

  /// Canonical location, including after an imperative push from checkout.
  /// The page may be rebuilt: the attempt is kept by the repository.
  void _goCanonical() {
    final order = _order;
    if (!mounted || order == null || widget.orderId != null) return;
    context.go(
      '${AppRoutes.payment}?commande=${Uri.encodeQueryComponent(order.id)}',
    );
  }

  /// Uncertain creation: replay exactly the same request, nothing else.
  Future<void> _verifyCreation() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (await _createOrder() != null) _goCanonical();
    } catch (e) {
      if (mounted) _error = _creationError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _creationError(Object e) => _uncertain
      ? 'La réponse de création n’a pas été reçue. Vérifie cette tentative avant de commander à nouveau, même si le devis a expiré.'
      : e is ApiException
      ? apiErrorMessage(e)
      : 'Création non confirmée. Réessaie.';

  /// A 409 on creation (stock, capacity, coupon, expiry) or a window now too
  /// close means the quote no longer matches the server. Account limits carry their own code and are
  /// not solved by a new quote.
  static bool _quoteRejected(Object error) =>
      error is ApiException &&
      (error.code == 'SLOT_TOO_SOON' ||
          error.statusCode == 409 &&
              (error.code == null ||
                  error.code == 'CONFLICT' ||
                  error.code == 'QUOTE_EXPIRED' ||
                  error.code == 'GROUP_QUOTE_STALE' ||
                  error.code == 'SLOT_FULL' ||
                  error.code == 'ORDER_TOO_LARGE_FOR_SLOT'));

  /// A confirmed quote of 0 F: there is no payment method to choose.
  bool _free(CartController cart) =>
      _order == null &&
      !_uncertain &&
      _options != null &&
      cart.readyToPay &&
      cart.quote.total == 0;

  String? _validate() {
    final channel = _channel;
    if (_selected == null) return 'Choisis un moyen de paiement.';
    if (channel == null) return null;
    if (channel.requiresPhone && normalizeIvorianPhone(_phone.text) == null) {
      _phoneError =
          'Numéro ivoirien attendu : 10 chiffres commençant par 01, 05 ou 07.';
      return _phoneError;
    }
    if (channel.flow == PaymentFlow.otp &&
        !RegExp(r'^\d{4,6}$').hasMatch(_otp.text.trim())) {
      return 'Saisis le code de paiement Orange Money (4 à 6 chiffres).';
    }
    return null;
  }

  /// The provider refuses a smaller amount: said before the attempt, not after.
  bool _belowMinimum(int total) =>
      _channel != null && total < (_options?.minimumAmount ?? 0);

  bool get _formReady {
    final channel = _channel;
    if (_selected == null) return false;
    if (_selected == kCashOnDelivery) return _cashAllowed;
    if (channel == null) return false;
    if (channel.requiresPhone && _phone.text.trim().isEmpty) return false;
    if (channel.flow == PaymentFlow.otp && _otp.text.trim().length < 4) {
      return false;
    }
    return true;
  }

  Future<void> _payNow() async {
    if (_busy) return;
    final free = _free(context.read<CartController>());
    final invalid = free ? null : _validate();
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var order = _order;
      if (order == null) {
        order = await _createOrder(
          method: free
              ? kFreeOrder
              : _selected == kCashOnDelivery
              ? kCashOnDelivery
              : null,
        );
        if (order == null || !mounted) return;
      }
      final channel = _channel!;
      final phone = channel.requiresPhone
          ? normalizeIvorianPhone(_phone.text)
          : null;
      final attempt = await _repository.startChannelPayment(
        order.id,
        channel: channel.id,
        phone: phone,
        otp: channel.flow == PaymentFlow.otp ? _otp.text.trim() : null,
      );
      unawaited(PaymentPreferences.save(channel: channel.id, phone: phone));
      if (!mounted) return;
      _otp.clear();
      _externalOpened = false;
      _pollExpired = false;
      setState(() => _attempt = attempt);
      _revealResult();
      switch (attempt.nextAction) {
        case OpenPaymentPage(:final url) when attempt.active:
          await _openExternal(url);
        case AwaitPhoneConfirmation() when attempt.active:
          _startPolling(order.id);
        default:
          break;
      }
      await _syncOrder(order.id);
      if (mounted && !_terminal) _goCanonical();
    } catch (e) {
      if (!mounted) return;
      if (_order == null && !_uncertain && _quoteRejected(e)) {
        // The server refused this quote: price again (the new quote carries
        // the real stock and capacity), then let the customer check the new
        // total and confirm a second time.
        final cart = context.read<CartController>();
        final reason = apiErrorMessage(e as ApiException);
        await cart.refreshQuote();
        _error = cart.readyToPay
            ? '$reason Les montants ont été recalculés : vérifie le total puis confirme à nouveau.'
            : (cart.quoteError ?? reason);
      } else if (_order == null) {
        _error = _creationError(e);
      } else if (!_explainUncertain(e)) {
        _error = e is ApiException
            ? apiErrorMessage(e)
            : 'Résultat non confirmé. Vérifie la commande avant de réessayer.';
        // PAY-06 : la demande précédente attend encore sur le téléphone : on la suit de nouveau.
        if (e is ApiException && e.code == 'PAYMENT_ATTEMPT_IN_PROGRESS') {
          _restoreAttempt(_order!, true);
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The outcome (failure, waiting card) sits above the form: bring it into view.
  void _revealResult() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients && _scroll.offset > 0) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openExternal(Uri url) async {
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw const ApiException(
        'Impossible d’ouvrir la page de paiement. Réessaie.',
      );
    }
    if (mounted) setState(() => _externalOpened = true);
  }

  /// Card simulator (PAYMENT_PROVIDER=mock only): explicit success or failure.
  Future<void> _simulate(String outcome) async {
    final order = _order;
    final attempt = _attempt;
    if (_busy || order == null || attempt == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (attempt.amount != null && attempt.amount != order.total) {
        throw const ApiException(
          'Le montant du paiement a changé. Actualise la commande.',
        );
      }
      // Keep the selected outcome after an uncertain response, including navigation.
      _outcome = outcome;
      await _repository.simulatePayment(attempt.id, outcome);
      await _syncOrder(order.id);
    } catch (e) {
      if (mounted) {
        _error = e is ApiException
            ? e.message
            : 'Résultat non confirmé. Vérifie la commande avant de réessayer.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncOrder(String id) async {
    final refreshed = await _repository.fetchOrder(id);
    if (!mounted) return;
    if (refreshed == null) throw const ApiException('Commande introuvable.');
    setState(() => _order = refreshed);
    // The payment result is already known from [refreshed]; syncing the
    // orders list is best effort and must not hide a successful payment.
    try {
      await context.read<OrderController>().refreshOrder(id);
    } catch (_) {}
    if (mounted && _terminal) {
      _stopPolling();
      if (refreshed.paymentStatus == PaymentStatus.paid) {
        HapticFeedback.mediumImpact();
        context.go('${AppRoutes.orderConfirmed}/$id');
      }
    }
  }

  void _startPolling(String orderId) {
    _stopPolling();
    _pollUntil = DateTime.now().add(ServerPaymentPage.pollTimeout);
    _poll = Timer.periodic(ServerPaymentPage.pollInterval, (_) async {
      if (!mounted || _busy || _polling) return;
      if (DateTime.now().isAfter(_pollUntil!)) {
        _stopPolling();
        setState(() => _pollExpired = true);
        return;
      }
      _polling = true;
      try {
        final refresh = await _repository.refreshPayment(orderId);
        if (!mounted) return;
        setState(() => _applyRefresh(refresh));
        if (refresh.orderConfirmed || refresh.orderCancelled) {
          await _syncOrder(orderId);
        }
      } catch (e) {
        // Weak network: the next tick or the manual check retries.
        if (mounted) setState(() => _explainUncertain(e));
      } finally {
        _polling = false;
      }
    });
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> _dialUssd(String code) async {
    final uri = Uri(scheme: 'tel', path: code);
    if (!await launchUrl(uri)) {
      if (mounted) {
        setState(
          () => _error =
              'Compose $code depuis ton téléphone pour obtenir le code.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final total = _order?.total ?? cart.quote.total;
    final disabled = _busy || _loading;
    final free = _free(cart);
    final choosing =
        !free &&
        !_uncertain &&
        !_paymentUncertain &&
        !_terminal &&
        !_waitingPhone &&
        !_cardSimulation &&
        !_waitingExternal &&
        (_order != null || _options != null) &&
        (_channels.isNotEmpty || _cashAllowed);
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Paiement')),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                AppSpacing.s,
                AppSpacing.m,
                AppSpacing.l,
              ),
              children: [
                // Reserved height: the page does not jump when work starts
                // or ends.
                SizedBox(
                  height: 4,
                  child: _loading || _busy
                      ? LinearProgressIndicator(
                          minHeight: 4,
                          backgroundColor: AppColors.border,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        )
                      : null,
                ),
                const SizedBox(height: AppSpacing.s + 4),
                // What is being paid comes first, then how it is secured.
                if (!_uncertain && (!_loading || _order != null)) ...[
                  _amountCard(total),
                  const SizedBox(height: AppSpacing.s + 4),
                ],
                if (_terminal) ...[
                  _resultCard(),
                  const SizedBox(height: AppSpacing.s + 4),
                ],
                if (free || _order?.isFree == true)
                  const AppNotice(
                    icon: Icons.local_offer_outlined,
                    title: 'Rien à payer',
                    message: 'Ta remise couvre toute la commande.',
                  )
                else if (!_loading)
                  _environmentNotice(),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.s + 4),
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      tone: AppNoticeTone.danger,
                      icon: Icons.error_outline,
                      message: _error!,
                    ),
                  ),
                  if (!_uncertain)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: disabled ? null : () => _load(verify: true),
                        child: const Text('Actualiser'),
                      ),
                    ),
                ],
                if (_cartError != null) ...[
                  const SizedBox(height: AppSpacing.s + 4),
                  AppNotice(tone: AppNoticeTone.warning, message: _cartError!),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: disabled ? null : _load,
                      child: const Text('Vérifier le panier'),
                    ),
                  ),
                ],
                if (_attempt?.failed == true && !_terminal) ...[
                  const SizedBox(height: AppSpacing.s + 4),
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      key: const ValueKey('payment-attempt-failed'),
                      tone: AppNoticeTone.danger,
                      icon: Icons.error_outline,
                      title: 'Paiement non abouti',
                      message:
                          '${_attempt!.failureMessage ?? 'Le paiement n’a pas abouti.'} Ta commande reste réservée : choisis un moyen et réessaie.',
                    ),
                  ),
                ],
                if (_waitingPhone) ...[
                  const SizedBox(height: AppSpacing.m),
                  _phoneWaitingCard(disabled),
                ],
                if (_waitingExternal) ...[
                  const SizedBox(height: AppSpacing.m),
                  _externalWaitingCard(disabled),
                ],
                if (choosing) ...[
                  const SizedBox(height: AppSpacing.l),
                  PaymentMethodPicker(
                    channels: _channels,
                    cashAllowed: _cashAllowed,
                    selected: _selected,
                    enabled: !disabled,
                    phone: _phone,
                    otp: _otp,
                    phoneError: _phoneError,
                    onSelected: (value) => setState(() {
                      _selected = value;
                      _error = null;
                    }),
                    onDialUssd: _channel?.ussd == null
                        ? null
                        : () => _dialUssd(_channel!.ussd!),
                  ),
                ],
                if (choosing && _belowMinimum(total)) ...[
                  const SizedBox(height: AppSpacing.m),
                  AppNotice(
                    tone: AppNoticeTone.warning,
                    message:
                        'Le paiement en ligne commence à ${Formatters.price(_options!.minimumAmount)}. ${_cashAllowed ? 'Ajoute un article ou choisis le paiement à la livraison.' : 'Ajoute un article à ton panier.'}',
                  ),
                ],
                if (choosing &&
                    _order == null &&
                    _error == null &&
                    !cart.quoteLoading &&
                    !cart.readyToPay) ...[
                  const SizedBox(height: AppSpacing.m),
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      tone: AppNoticeTone.warning,
                      message:
                          cart.quoteError ??
                          cart.syncError ??
                          'Le devis reste à confirmer avant de payer.',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: disabled ? null : cart.refreshQuote,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Recalculer le devis'),
                    ),
                  ),
                ],
                if (_order == null &&
                    !free &&
                    !_uncertain &&
                    _options != null &&
                    _channels.isEmpty &&
                    !_cashAllowed) ...[
                  const SizedBox(height: AppSpacing.m),
                  const AppNotice(
                    tone: AppNoticeTone.warning,
                    message: 'Aucun moyen de paiement n’est disponible pour le moment. Réessaie plus tard.',
                  ),
                ],
                if (_order != null) ...[
                  if (_onlineOrder && !_terminal) ...[
                    const SizedBox(height: AppSpacing.m),
                    OutlinedButton.icon(
                      onPressed: disabled ? null : () => _load(verify: true),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Vérifier le paiement'),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s),
                  TextButton(
                    onPressed: disabled
                        ? null
                        : () => context.go(
                            '${AppRoutes.orderDetail}/${_order!.id}',
                          ),
                    child: const Text('Voir la commande'),
                  ),
                ],
                if (_order == null) ...[
                  const SizedBox(height: AppSpacing.s),
                  TextButton(
                    onPressed: disabled
                        ? null
                        : widget.groupId == null
                        ? () => context.go(AppRoutes.cart)
                        : () => Navigator.of(context).pop(),
                    child: Text(
                      widget.groupId == null
                          ? 'Retour au panier'
                          : 'Revoir la commande du groupe',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: StickyActionBar(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _actions(cart, total, disabled, choosing),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The amount, as large as the action that pays it.
  Widget _amountCard(int total) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: AppColors.surfaceSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 22,
              color: AppColors.action,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _order == null ? 'Total du devis' : 'Montant de la commande',
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Formatters.price(total),
                    maxLines: 1,
                    style: t.titleLarge?.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Final state of the payment, as confirmed by the server.
  Widget _resultCard() {
    final t = Theme.of(context).textTheme;
    final status = _order!.paymentStatus;
    final (icon, color) = switch (status) {
      PaymentStatus.paid => (Icons.check_circle, AppColors.success),
      PaymentStatus.failed ||
      PaymentStatus.cancelled => (Icons.cancel, AppColors.danger),
      _ => (Icons.info, AppColors.ink),
    };
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(switch (status) {
                    _ when _order!.isFree => '${_order!.paymentStatusLabel}.',
                    PaymentStatus.paid =>
                      _sandbox
                          ? 'Paiement de test confirmé, aucun débit réel.'
                          : 'Paiement confirmé.',
                    PaymentStatus.failed => 'Le paiement a échoué.',
                    PaymentStatus.cancelled => 'Le paiement est annulé.',
                    PaymentStatus.refunded => 'Le paiement a été remboursé.',
                    PaymentStatus.partiallyRefunded =>
                      'Le paiement a été partiellement remboursé.',
                    _ => 'Consulte le statut de la commande.',
                  }, style: t.titleSmall?.copyWith(fontSize: 15)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ce paiement ne peut plus être modifié. Consulte le statut de la commande.',
                  style: t.bodySmall?.copyWith(
                    color: AppColors.secondaryText,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(
    CartController cart,
    int total,
    bool disabled,
    bool choosing,
  ) {
    if (_uncertain) {
      return [
        ElevatedButton(
          onPressed: disabled ? null : _verifyCreation,
          child: const Text('Vérifier la création'),
        ),
      ];
    }
    if (_terminal) {
      return [
        ElevatedButton(
          onPressed: disabled
              ? null
              : () => context.go('${AppRoutes.orderDetail}/${_order!.id}'),
          child: const Text('Voir le résultat'),
        ),
      ];
    }
    if (_cardSimulation) {
      return [
        ElevatedButton(
          onPressed: disabled || _outcome == 'FAILED'
              ? null
              : () => _simulate('SUCCEEDED'),
          child: const Text('Simuler un succès'),
        ),
        const SizedBox(height: AppSpacing.s),
        OutlinedButton(
          onPressed: disabled || _outcome == 'SUCCEEDED'
              ? null
              : () => _simulate('FAILED'),
          child: const Text('Simuler un échec'),
        ),
      ];
    }
    if (_waitingPhone || _waitingExternal) {
      return [
        OutlinedButton(
          onPressed: disabled
              ? null
              : () => setState(() {
                  _stopPolling();
                  _externalOpened = false;
                  _attempt = null;
                }),
          child: const Text('Changer de moyen de paiement'),
        ),
      ];
    }
    if (_free(cart)) {
      return [
        ElevatedButton(
          onPressed: disabled ? null : _payNow,
          child: const Text('Confirmer ma commande'),
        ),
      ];
    }
    final cash = _selected == kCashOnDelivery;
    final ready =
        choosing &&
        _formReady &&
        !_belowMinimum(total) &&
        (_order != null || (_options != null && cart.readyToPay));
    return [
      ElevatedButton(
        key: const ValueKey('pay-submit'),
        onPressed: disabled || !ready ? null : _payNow,
        child: Text(
          cash
              ? 'Commander · paiement à la livraison'
              : 'Payer · ${Formatters.price(total)}',
        ),
      ),
    ];
  }

  Widget _environmentNotice() {
    final warning = _simulation || _sandbox;
    return AppNotice(
      foregroundColor: warning ? AppColors.warning : AccessibleActions.action,
      tone: warning ? AppNoticeTone.warning : AppNoticeTone.info,
      icon: warning ? Icons.science_outlined : Icons.shield_outlined,
      title: _simulation
          ? 'Paiement simulé, aucun débit'
          : _sandbox
          ? 'SasPay (mode test)'
          : _uncertain
          ? 'Création à vérifier'
          : 'Paiement sécurisé avec SasPay',
      message: _simulation
          ? 'Aucun compte n’est débité. Orange : code 1234 ; MTN/Moov : validé après quelques secondes (numéro finissant par 99 = délai dépassé, 98 = refus) ; Wave : page de simulation.'
          : _sandbox
          ? (_terminal
                ? 'Paiement de test SasPay : aucun débit réel.'
                : 'Aucun débit réel. Paie sur la page de test, puis reviens ici pour vérifier le résultat.')
          : _uncertain
          ? 'Ta tentative de paiement est gardée : la vérification reprend la même demande, sans la refaire.'
          : _options == null && _order == null
          ? 'Attends le chargement des moyens de paiement pour commander.'
          : 'La commande est validée une fois le paiement confirmé.',
    );
  }

  Widget _phoneWaitingCard(bool disabled) {
    final label =
        _channels.where((c) => c.id == _attempt?.channel).firstOrNull?.label ??
        'Mobile Money';
    final last4 = _attempt?.payerPhoneLast4;
    return AppCard(
      key: const ValueKey('payment-waiting-phone'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!_pollExpired)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              if (!_pollExpired) const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    'Valide le paiement sur ton téléphone',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            _pollExpired
                ? 'Toujours en attente. Si tu as validé, vérifie le paiement ; sinon change de moyen.'
                : '$label${last4 == null ? '' : ' · numéro se terminant par $last4'} : confirme avec ton code secret. Cette page se met à jour toute seule.',
          ),
        ],
      ),
    );
  }

  Widget _externalWaitingCard(bool disabled) {
    final action = _attempt?.nextAction;
    final wave = _attempt?.channel == 'wave-ci';
    return AppCard(
      key: const ValueKey('payment-waiting-external'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            wave ? 'Termine le paiement dans Wave' : 'Termine le paiement',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          const Text(
            'Reviens ensuite ici : le résultat est vérifié automatiquement au retour.',
          ),
          if (action is OpenPaymentPage)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: disabled
                    ? null
                    : () => _openExternal(action.url).catchError((Object e) {
                        if (mounted) {
                          setState(
                            () => _error = e is ApiException
                                ? e.message
                                : 'Impossible d’ouvrir la page de paiement.',
                          );
                        }
                      }),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Rouvrir la page de paiement'),
              ),
            ),
        ],
      ),
    );
  }
}
