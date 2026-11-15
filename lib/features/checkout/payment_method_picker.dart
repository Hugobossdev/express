import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/payment_models.dart';
import '../../shared/widgets/choice_tile.dart';
import '../../theme.dart';

/// Flat list of payment methods served by the Core API (plus cash on delivery
/// when allowed). The selected method opens the fields it needs in its own row.
class PaymentMethodPicker extends StatelessWidget {
  const PaymentMethodPicker({
    super.key,
    required this.channels,
    required this.cashAllowed,
    required this.selected,
    required this.onSelected,
    required this.phone,
    required this.otp,
    required this.enabled,
    this.phoneError,
    this.onDialUssd,
  });

  final List<PaymentChannel> channels;
  final bool cashAllowed;
  final String? selected;
  final ValueChanged<String> onSelected;
  final TextEditingController phone;
  final TextEditingController otp;
  final bool enabled;
  final String? phoneError;
  final VoidCallback? onDialUssd;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Moyen de paiement', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.s + 2),
      for (final c in channels)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ChoiceTile(
            key: ValueKey('pay-${c.id}'),
            title: c.label,
            subtitle: _hint(c),
            leading: _ChannelBadge(c.id),
            selected: selected == c.id,
            enabled: enabled,
            onTap: () => onSelected(c.id),
            // What this method needs is asked inside its own row.
            child: c.requiresPhone || c.flow == PaymentFlow.otp
                ? _fields(context, c)
                : null,
          ),
        ),
      if (cashAllowed)
        ChoiceTile(
          key: const ValueKey('pay-cash'),
          title: 'Espèces à la livraison',
          subtitle: 'Montant exact remis au livreur. Une seule commande de ce type à la fois.',
          leading: const _ChannelBadge(kCashOnDelivery),
          selected: selected == kCashOnDelivery,
          enabled: enabled,
          onTap: () => onSelected(kCashOnDelivery),
        ),
    ],
  );

  Widget _fields(BuildContext context, PaymentChannel channel) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (channel.requiresPhone)
        TextField(
          key: const ValueKey('pay-phone'),
          controller: phone,
          enabled: enabled,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            LengthLimitingTextInputFormatter(17),
          ],
          decoration: InputDecoration(
            labelText: 'Numéro ${channel.label}',
            hintText: '07 00 00 00 00',
            prefixIcon: const Icon(Icons.phone_iphone),
            errorText: phoneError,
          ),
        ),
      if (channel.flow == PaymentFlow.otp) ...[
        const SizedBox(height: AppSpacing.m),
        Text(
          'Compose ${channel.ussd ?? '#144*82#'} (option 2) sur ton téléphone Orange pour obtenir ton code de paiement, puis saisis-le ici.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.text, height: 1.4),
        ),
        if (onDialUssd != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: enabled ? onDialUssd : null,
              icon: const Icon(Icons.dialpad),
              label: Text('Composer ${channel.ussd ?? '#144*82#'}'),
            ),
          )
        else
          const SizedBox(height: AppSpacing.s + 4),
        TextField(
          key: const ValueKey('pay-otp'),
          controller: otp,
          enabled: enabled,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: const InputDecoration(
            labelText: 'Code de paiement',
            prefixIcon: Icon(Icons.pin_outlined),
          ),
        ),
      ],
    ],
  );

  static String _hint(PaymentChannel channel) => switch (channel.flow) {
    PaymentFlow.otp => 'Code obtenu par ${channel.ussd ?? '#144*82#'}',
    PaymentFlow.push => 'Validation sur ton téléphone',
    PaymentFlow.redirect =>
      channel.id == 'wave-ci'
          ? 'Paiement dans l’application Wave'
          : 'Page sécurisée PayDunya',
  };
}

/// Operator monogram (no third-party logo asset is bundled).
class _ChannelBadge extends StatelessWidget {
  const _ChannelBadge(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    // Operator brand colours (Orange, MTN, Moov, Wave): not app tokens.
    final (Color background, Color foreground, Widget child) = switch (id) {
      'orange-money-ci' => (
        const Color(0xFFFF7900),
        Colors.black,
        const Text('OM'),
      ),
      'mtn-ci' => (const Color(0xFFFFCC00), Colors.black, const Text('MTN')),
      'moov-ci' => (const Color(0xFF0066B3), Colors.white, const Text('Moov')),
      'wave-ci' => (
        const Color(0xFF1DC8F2),
        const Color(0xFF06222B),
        const Text('W'),
      ),
      // Card and cash carry no operator colour: a white, outlined badge
      // stays visible on the soft fill of a selected row.
      'card' => (
        AppColors.white,
        AppColors.text,
        const Icon(Icons.credit_card, size: 20),
      ),
      _ => (
        AppColors.white,
        AppColors.text,
        const Icon(Icons.payments_outlined, size: 20),
      ),
    };
    final neutral = background == AppColors.white;
    return ExcludeSemantics(
      child: Container(
        width: 44,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: neutral ? AppColors.white : background,
          borderRadius: BorderRadius.circular(8),
          border: neutral ? Border.all(color: AppColors.border) : null,
        ),
        child: DefaultTextStyle(
          style: (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
              .copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
          child: IconTheme(
            data: IconThemeData(color: foreground),
            child: child,
          ),
        ),
      ),
    );
  }
}
