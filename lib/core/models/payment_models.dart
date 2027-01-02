import 'order_models.dart';

enum PaymentMode { simulation, redirect, unavailable }

class PaymentOptions {
  const PaymentOptions({
    required this.provider,
    required this.mode,
    this.environment = PaymentEnvironment.unknown,
    this.cashOnDelivery = false,
    this.minimumAmount = 0,
    this.channels = const [],
  });
  final String provider;
  final PaymentMode mode;
  final PaymentEnvironment environment;

  /// Cash on delivery allowed by the server configuration (EXPRESS).
  final bool cashOnDelivery;

  /// Smallest total (FCFA) the online provider accepts; cash has no minimum.
  final int minimumAmount;

  /// Online channels really served by the Core API, in display order.
  final List<PaymentChannel> channels;
  bool get online => mode != PaymentMode.unavailable && channels.isNotEmpty;
}

/// How the customer completes a channel: code typed in the app, validation on
/// the phone, or an external page (Wave, SasPay card page).
enum PaymentFlow { otp, push, redirect }

/// A payment channel announced by `GET /checkout/payment-options`.
class PaymentChannel {
  const PaymentChannel({
    required this.id,
    required this.label,
    required this.flow,
    required this.requiresPhone,
    this.ussd,
  });
  final String id;
  final String label;
  final PaymentFlow flow;
  final bool requiresPhone;

  /// USSD code giving the Orange Money payment code (`#144*82#`).
  final String? ussd;

  String? phoneProblem(String input) =>
      requiresPhone && normalizeIvorianPhone(input) == null
      ? 'Numéro ivoirien attendu : 10 chiffres commençant par 01, 05 ou 07.'
      : null;

  String? codeProblem(String input) =>
      flow == PaymentFlow.otp && !RegExp(r'^\d{4,6}$').hasMatch(input.trim())
      ? 'Saisis le code de paiement Orange Money (4 à 6 chiffres).'
      : null;

  static const known = {
    'orange-money-ci',
    'mtn-ci',
    'moov-ci',
    'wave-ci',
    'card',
  };

  /// Parses a server entry; unknown channels or flows are ignored (null).
  static PaymentChannel? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    final label = value['label'];
    final flow = switch (value['flow']) {
      'otp' => PaymentFlow.otp,
      'push' => PaymentFlow.push,
      'redirect' => PaymentFlow.redirect,
      _ => null,
    };
    if (id is! String || !known.contains(id) || label is! String) return null;
    if (flow == null || label.trim().isEmpty) return null;
    final ussd = value['ussd'];
    return PaymentChannel(
      id: id,
      label: label,
      flow: flow,
      requiresPhone: value['requiresPhone'] == true,
      ussd: ussd is String && RegExp(r'^[#*0-9]{3,20}$').hasMatch(ussd)
          ? ussd
          : null,
    );
  }
}

/// Ivorian mobile number: 10 digits starting with 01, 05 or 07. An optional
/// +225 / 00225 prefix and spaces, dots or dashes are tolerated. Returns null
/// when the number is invalid. Mirrors the server rule (server stays authoritative).
String? normalizeIvorianPhone(String input) {
  var digits = input.replaceAll(RegExp(r'[\s.()-]'), '');
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  } else if (digits.startsWith('00')) {
    digits = digits.substring(2);
  }
  if (digits.length == 13 && digits.startsWith('225')) {
    digits = digits.substring(3);
  }
  return RegExp(r'^0[157]\d{8}$').hasMatch(digits) ? digits : null;
}

/// Next customer step returned by the server for a payment attempt.
sealed class PaymentNextAction {
  const PaymentNextAction();
}

/// Open an external page (Wave link, SasPay card page, local Wave simulator).
class OpenPaymentPage extends PaymentNextAction {
  const OpenPaymentPage(this.url);
  final Uri url;
}

/// Wait for the customer to validate on the phone (MTN, Moov, Orange in flight).
class AwaitPhoneConfirmation extends PaymentNextAction {
  const AwaitPhoneConfirmation();
}

/// Local simulator for the card channel (success / failure buttons).
class SimulateCardPayment extends PaymentNextAction {
  const SimulateCardPayment();
}

/// One payment attempt (`POST /payment-intents` with a channel).
class PaymentAttempt {
  const PaymentAttempt({
    required this.id,
    required this.channel,
    required this.status,
    this.amount,
    this.nextAction,
    this.failureMessage,
    this.payerPhoneLast4,
    this.environment = PaymentEnvironment.unknown,
  });
  final String id;
  final String? channel;
  final PaymentStatus status;

  /// Server amount (XOF); absent from status checks.
  final int? amount;
  final PaymentNextAction? nextAction;

  /// Displayable reason when this attempt failed; the order stays payable.
  final String? failureMessage;
  final String? payerPhoneLast4;
  final PaymentEnvironment environment;
  bool get failed => status == PaymentStatus.failed;
  bool get active =>
      status == PaymentStatus.pending || status == PaymentStatus.processing;
}

/// Server-side status check (`POST /orders/:id/payment/refresh`).
class PaymentRefresh {
  const PaymentRefresh({
    required this.paymentStatus,
    this.orderConfirmed = false,
    this.orderCancelled = false,
    this.attempt,
  });

  /// Status of the latest attempt (historical field).
  final PaymentStatus paymentStatus;
  final bool orderConfirmed;
  final bool orderCancelled;
  final PaymentAttempt? attempt;
}

/// Wire value of the cash-on-delivery payment method.
const kCashOnDelivery = 'cash';

/// Label of a cash-on-delivery order, as built from the Core API order.
const kCashOnDeliveryLabel = 'Espèces à la livraison';

/// Wire value of an order whose total is 0: confirmed without any payment.
const kFreeOrder = 'free';

/// Label of a 0 F order, as built from the Core API order.
const kFreeOrderLabel = 'Offert';

/// A session-local financial attempt. Its wire payload is immutable until resolved.
class OrderCreationAttempt {
  OrderCreationAttempt({
    required this.key,
    required Map<String, dynamic> body,
    required List<OrderItem> items,
  }) : body = Map.unmodifiable(body),
       items = List.unmodifiable(items);
  final String key;
  final Map<String, dynamic> body;
  final List<OrderItem> items;
  CustomerOrder? order;
}
