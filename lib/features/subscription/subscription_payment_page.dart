import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/subscription.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/checkout/payment_method_picker.dart';
import 'package:miadounou/features/checkout/payment_preferences.dart';
import 'package:miadounou/features/checkout/payment_waiting_cards.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Payer une période, en ligne seulement. Aucun repas avant la confirmation du serveur.
class SubscriptionPaymentPage extends StatefulWidget {
  const SubscriptionPaymentPage({super.key});
  @override
  State<SubscriptionPaymentPage> createState() =>
      _SubscriptionPaymentPageState();
}

class _SubscriptionPaymentPageState extends State<SubscriptionPaymentPage>
    with WidgetsBindingObserver {
  late final SubscriptionController _controller;

  /// La demande payée ici : elle reste affichée une fois confirmée ou expirée.
  SubscriptionPeriod? _period;
  PaymentOptions? _options;
  PaymentAttempt? _attempt;

  /// La tentative que le client a quittée pour un autre moyen.
  String? _dismissed;
  String? _error, _selected, _phoneError;
  bool _loading = true, _busy = false, _polling = false;
  bool _pollExpired = false, _uncertain = false, _closed = false;
  Timer? _poll;
  final _phone = TextEditingController(), _otp = TextEditingController();

  PaymentChannel? get _channel =>
      _options?.channels.where((c) => c.id == _selected).firstOrNull;
  bool get _paid =>
      _period != null && _controller.subscription?.paid(_period!.id) == true;
  PaymentNextAction? get _next =>
      _attempt?.active == true ? _attempt!.nextAction : null;

  @override
  void initState() {
    super.initState();
    _controller = context.read<SubscriptionController>();
    WidgetsBinding.instance.addObserver(this);
    _phone.addListener(_typed);
    _otp.addListener(_typed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_loading && !_busy) _load();
  }

  void _typed() {
    if (mounted) setState(() => _phoneError = null);
  }

  /// Relit la demande, les moyens de paiement et la dernière tentative.
  Future<void> _load() async {
    if (!mounted || _paid || _closed) return;
    final orders = context.read<OrderRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_controller.ready) await _controller.refresh();
      _period ??= _controller.subscription?.request;
      if (!_controller.ready) {
        _error = _controller.error;
      } else if (_period != null) {
        _options ??= await orders.fetchPaymentOptions();
        await _prefill();
        await _check();
      }
    } catch (error) {
      _explain(error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _prefill() async {
    final saved = await PaymentPreferences.load();
    if (!mounted) return;
    if (_phone.text.isEmpty) {
      _phone.text =
          saved.phone ??
          normalizeIvorianPhone(
            context.read<SessionController>().user?.phone ?? '',
          ) ??
          '';
    }
    if (_options!.channels.any((c) => c.id == saved.channel)) {
      _selected ??= saved.channel;
    }
  }

  Future<void> _check() async {
    final result = await _controller.checkPayment(_controller.subscription!.id);
    if (!mounted) return;
    setState(() {
      _closed = !_paid && _controller.subscription?.request?.id != _period!.id;
      if (result.attempt case final attempt? when attempt.id != _dismissed) {
        _attempt = attempt;
      }
    });
    _follow();
  }

  /// Une validation attendue sur le téléphone se vérifie seule, un temps limité.
  void _follow() {
    if (_paid || _closed || _next is! AwaitPhoneConfirmation) {
      if (_paid && _poll != null) HapticFeedback.mediumImpact();
      _stopPolling();
      return;
    }
    if (_poll != null || _pollExpired) return;
    final until = DateTime.now().add(ServerPaymentPage.pollTimeout);
    _poll = Timer.periodic(ServerPaymentPage.pollInterval, (_) async {
      if (!mounted || _busy || _polling) return;
      if (DateTime.now().isAfter(until)) {
        _stopPolling();
        setState(() => _pollExpired = true);
        return;
      }
      _polling = true;
      try {
        await _check();
      } catch (error) {
        // Réseau faible : le prochain passage réessaie. Un opérateur muet se dit.
        if (error is ApiException && error.code == 'PAYMENT_UNCERTAIN') {
          _explain(error);
        }
      } finally {
        _polling = false;
      }
    });
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  void _explain(Object error) {
    if (!mounted) return;
    setState(() {
      switch (error is ApiException ? error.code : null) {
        case 'PAYMENT_UNCERTAIN':
          _stopPolling();
          _attempt = null;
          _uncertain = true;
          _error = 'L’opérateur n’a pas répondu. Pour éviter un double débit, cette demande ne peut plus être payée : elle expirera seule. Si ton compte a été débité, notre équipe vérifie ton paiement.';
        case 'PAYMENT_ATTEMPT_IN_PROGRESS':
          _dismissed = null;
          _error = 'Un paiement est déjà en cours pour cette formule. Valide-le sur ton téléphone ou patiente environ deux minutes.';
        default:
          _error = unconfirmed(error)
              ? 'La réponse n’est pas arrivée. Vérifie le paiement avant de réessayer.'
              : userErrorMessage(error);
      }
    });
  }

  Future<void> _pay() async {
    final channel = _channel;
    if (_busy || channel == null) return;
    _phoneError = channel.phoneProblem(_phone.text);
    final problem = _phoneError ?? channel.codeProblem(_otp.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final phone = channel.requiresPhone
        ? normalizeIvorianPhone(_phone.text)
        : null;
    final otp = channel.flow == PaymentFlow.otp ? _otp.text.trim() : null;
    setState(() {
      _busy = true;
      _error = null;
    });
    // Le code ne sert qu'une fois : il ne reste pas à l'écran, même sans réponse.
    _otp.clear();
    try {
      final attempt = await _controller.pay(
        _period!,
        channel: channel.id,
        phone: phone,
        otp: otp,
      );
      unawaited(PaymentPreferences.save(channel: channel.id, phone: phone));
      if (!mounted) return;
      setState(() {
        _attempt = attempt;
        _dismissed = null;
        _pollExpired = false;
      });
      if (_next case OpenPaymentPage(:final url)) await _open(url);
      if (!attempt.failed) await _check();
    } catch (error) {
      _explain(error);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(Uri url) async {
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw const ApiException(
        'Impossible d’ouvrir la page de paiement. Réessaie.',
      );
    }
  }

  Future<void> _dial(String code) async {
    if (await launchUrl(Uri(scheme: 'tel', path: code)) || !mounted) return;
    setState(
      () => _error = 'Compose $code depuis ton téléphone pour obtenir le code.',
    );
  }

  /// Simulateur de carte, hors production seulement.
  Future<void> _simulate(String outcome) async {
    final orders = context.read<OrderRepository>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await orders.simulatePayment(_attempt!.id, outcome);
      await _check();
    } catch (error) {
      _explain(error);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _leave() => context.go(AppRoutes.subscription);

  @override
  Widget build(BuildContext context) {
    context.watch<SubscriptionController>();
    final period = _period;
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.subscription),
          title: const Text('Paiement'),
        ),
        body: period == null
            ? _loading
                  ? const Padding(
                      padding: EdgeInsets.all(AppSpacing.m),
                      child: CatalogSkeleton(itemCount: 2),
                    )
                  : _error != null
                  ? AppStateMessage(
                      icon: Icons.wifi_off,
                      title: 'Paiement indisponible',
                      message: _error!,
                      actionLabel: 'Réessayer',
                      onAction: _load,
                    )
                  : AppStateMessage(
                      icon: Icons.receipt_long_outlined,
                      title: 'Rien à payer',
                      message: 'Aucune demande de paiement n’est ouverte.',
                      actionLabel: 'Voir mon abonnement',
                      onAction: _leave,
                    )
            : _paid
            ? AppStateMessage(
                icon: Icons.check_circle_outline,
                title: 'Abonnement actif',
                message:
                    'Paiement confirmé : ${period.terms.meals} repas avec « ${period.terms.name} ».',
                actionLabel: 'Voir mon abonnement',
                onAction: _leave,
              )
            : _closed
            ? AppStateMessage(
                icon: Icons.hourglass_disabled,
                title: 'Demande expirée',
                message:
                    'Aucun repas n’est crédité. Si tu as validé le paiement à temps, il peut encore être confirmé pendant ${_controller.rules!.latePaymentHours} heures : ton abonnement s’activera alors tout seul. Sinon, choisis de nouveau une formule.',
                actionLabel: 'Voir mon abonnement',
                onAction: _leave,
              )
            : _form(context, period),
        bottomNavigationBar: period == null || _paid || _closed
            ? null
            : _actions(period),
      ),
    );
  }

  bool get _choosing =>
      !_uncertain && _next == null && (_options?.channels.isNotEmpty ?? false);

  Widget _form(BuildContext context, SubscriptionPeriod period) {
    const gap = SizedBox(height: AppSpacing.m);
    final disabled = _loading || _busy;
    final options = _options;
    final trial =
        options?.mode == PaymentMode.simulation ||
        options?.environment == PaymentEnvironment.test;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        SizedBox(
          height: 4,
          child: disabled ? const LinearProgressIndicator() : null,
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SummaryRow(
                label: period.terms.name,
                value: Formatters.price(period.price),
                emphasize: true,
              ),
              Text(
                '${period.terms.meals} repas en ${period.terms.days} jours. À payer avant ${Formatters.time(period.paymentExpiresAt!)}.',
              ),
            ],
          ),
        ),
        gap,
        AppNotice(
          tone: trial ? AppNoticeTone.warning : AppNoticeTone.info,
          icon: trial ? Icons.science_outlined : Icons.shield_outlined,
          title: trial
              ? 'Paiement de test, aucun débit'
              : 'Paiement sécurisé avec SasPay',
          message: 'Tes repas sont crédités une fois le paiement confirmé.',
        ),
        if (_error != null) ...[
          gap,
          Semantics(
            liveRegion: true,
            child: AppNotice(
              tone: AppNoticeTone.danger,
              icon: Icons.error_outline,
              message: _error!,
            ),
          ),
        ],
        if (_attempt?.failed == true) ...[
          gap,
          Semantics(
            liveRegion: true,
            child: AppNotice(
              tone: AppNoticeTone.danger,
              icon: Icons.error_outline,
              title: 'Paiement non abouti',
              message:
                  '${_attempt!.failureMessage ?? 'Le paiement n’a pas abouti.'} Choisis un moyen et réessaie.',
            ),
          ),
        ],
        if (_next is AwaitPhoneConfirmation) ...[
          gap,
          PhoneWaitingCard(
            channels: options?.channels ?? const [],
            attempt: _attempt!,
            expired: _pollExpired,
          ),
        ],
        if (_next is OpenPaymentPage) ...[
          gap,
          ExternalWaitingCard(
            attempt: _attempt!,
            onOpen: disabled ? null : (url) => _open(url).catchError(_explain),
          ),
        ],
        if (_choosing) ...[
          gap,
          PaymentMethodPicker(
            channels: options!.channels,
            cashAllowed: false,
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
                : () => _dial(_channel!.ussd!),
          ),
        ] else if (options != null && options.channels.isEmpty) ...[
          gap,
          const AppNotice(
            tone: AppNoticeTone.warning,
            message: 'Aucun moyen de paiement en ligne n’est disponible pour le moment. Réessaie plus tard.',
          ),
        ],
        gap,
        OutlinedButton.icon(
          onPressed: disabled ? null : _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Vérifier le paiement'),
        ),
      ],
    );
  }

  Widget? _actions(SubscriptionPeriod period) {
    final disabled = _loading || _busy;
    final channel = _channel;
    return switch (_next) {
      SimulateCardPayment() => StickyActionBar(
        child: Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            ElevatedButton(
              onPressed: disabled ? null : () => _simulate('SUCCEEDED'),
              child: const Text('Simuler un succès'),
            ),
            OutlinedButton(
              onPressed: disabled ? null : () => _simulate('FAILED'),
              child: const Text('Simuler un échec'),
            ),
          ],
        ),
      ),
      AwaitPhoneConfirmation() || OpenPaymentPage() => StickyActionBar(
        child: OutlinedButton(
          onPressed: disabled
              ? null
              : () => setState(() {
                  _stopPolling();
                  _dismissed = _attempt!.id;
                  _attempt = null;
                }),
          child: const Text('Changer de moyen de paiement'),
        ),
      ),
      null when _choosing => StickyActionBar(
        child: ElevatedButton(
          key: const ValueKey('pay-submit'),
          onPressed:
              disabled ||
                  channel == null ||
                  (channel.requiresPhone && _phone.text.trim().isEmpty) ||
                  (channel.flow == PaymentFlow.otp &&
                      _otp.text.trim().length < 4)
              ? null
              : _pay,
          child: Text('Payer · ${Formatters.price(period.price)}'),
        ),
      ),
      null => null,
    };
  }
}
