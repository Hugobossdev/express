import 'package:flutter/material.dart';

import 'package:miadounou/core/models/availability.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/choice_tile.dart';
import 'package:miadounou/theme.dart';

/// As soon as possible, or one of the windows the kitchen can still take.
/// Every hour and day shown here is the kitchen's, as written by the server.
class SlotPicker extends StatelessWidget {
  const SlotPicker({
    super.key,
    required this.cart,
    required this.choosing,
    required this.onChoosing,
  });

  final CartController cart;

  /// The customer opened the windows without having picked one yet.
  final bool choosing;
  final ValueChanged<bool> onChoosing;

  /// Ordering now is impossible: only a window can be chosen.
  static bool asapRefused(CartController cart) =>
      cart.accepted == null &&
      cart.availability != null &&
      !cart.availability!.asapAvailable &&
      cart.availability!.blockedMessage == null;

  /// Paying now would order "as soon as possible", not what is on screen.
  static bool missing(CartController cart, bool choosing) =>
      cart.accepted == null &&
      cart.slot == null &&
      (choosing || asapRefused(cart));

  static String _asapReason(String? reason) => switch (reason) {
    'KITCHEN_CLOSED' => 'Cuisine fermée pour le moment',
    'SCHEDULE_REQUIRED' => 'Un plat de ton panier se commande à l’avance',
    _ => 'Cuisine complète pour le moment',
  };

  @override
  Widget build(BuildContext context) {
    if (cart.accepted != null) return _Accepted(cart: cart);
    final availability = cart.availability;
    if (availability == null &&
        !cart.availabilityLoading &&
        cart.availabilityError == null &&
        cart.addressId != null &&
        !cart.busy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Several frames may ask before the first request starts.
        if (context.mounted &&
            cart.availability == null &&
            !cart.availabilityLoading &&
            cart.availabilityError == null) {
          cart.loadAvailability();
        }
      });
    }
    final blocked = availability?.blockedMessage;
    if (blocked != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The quote is refused for the same reason and already says so.
          if (cart.quoteError == null)
            AppNotice(
              message: blocked,
              tone: AppNoticeTone.warning,
              icon: Icons.info_outline,
            ),
          if (cart.alternative != null) _Alternative(cart: cart),
        ],
      );
    }
    final refused = asapRefused(cart);
    final scheduled = cart.slot != null || choosing || refused;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceTile(
          title: 'Dès que possible',
          subtitle: refused
              ? _asapReason(availability!.asapReason)
              : availability == null
              ? 'Selon la disponibilité de la cuisine'
              : 'Arrivée vers ${availability.asapTime}',
          selected: !scheduled,
          enabled: !cart.busy && !refused,
          onTap: () {
            onChoosing(false);
            if (cart.slot != null) cart.setSlot(null);
          },
        ),
        const SizedBox(height: 8),
        ChoiceTile(
          title: 'Choisir un créneau',
          subtitle: cart.slot == null
              ? 'Une plage de 30 minutes'
              : cart.deliverySlot,
          selected: scheduled,
          enabled: !cart.busy,
          onTap: () => onChoosing(true),
          child: availability == null
              ? null
              : _Windows(cart: cart, availability: availability),
        ),
        if (cart.alternative != null)
          _Alternative(cart: cart)
        else if (cart.wanted != null &&
            !cart.availabilityLoading &&
            cart.availabilityError == null) ...[
          const SizedBox(height: AppSpacing.s),
          Semantics(
            liveRegion: true,
            child: Text(
              '${cart.wanted!.label} est complet. Choisis un autre horaire.',
              style: t.bodyMedium,
            ),
          ),
        ],
        if (cart.availabilityLoading) ...[
          const SizedBox(height: AppSpacing.s),
          LinearProgressIndicator(
            minHeight: 4,
            backgroundColor: AppColors.border,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            semanticsLabel: 'Chargement des créneaux',
          ),
        ],
        if (cart.availabilityError != null) ...[
          const SizedBox(height: AppSpacing.s),
          AppNotice(
            message: cart.availabilityError!,
            tone: AppNoticeTone.danger,
            icon: Icons.error_outline,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: cart.loadAvailability,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s),
        Text(
          'Heures de la cuisine, trajet estimé. Ta place est prise quand la commande est créée.',
          style: t.bodySmall?.copyWith(
            color: AppColors.secondaryText,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

/// Another kitchen able to serve the same basket, with what it changes.
class _Alternative extends StatelessWidget {
  const _Alternative({required this.cart});
  final CartController cart;

  static String _price(int amount, int? before) =>
      before == null || before == amount
      ? Formatters.price(amount)
      : '${Formatters.price(amount)} (${Formatters.priceDelta(amount - before)})';

  @override
  Widget build(BuildContext context) {
    final offer = cart.alternative!;
    final slot = offer.slot;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.m),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                '${offer.kitchenName} peut te livrer',
                style: t.titleSmall,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              slot == null
                  ? 'Arrivée vers ${offer.estimatedTime}'
                  : '${cart.availability!.dayLabel(slot.date)}, ${slot.label}',
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            for (final item in offer.items)
              SummaryRow(
                label: '${item.quantity}× ${item.name}',
                value: Formatters.price(item.lineTotal),
              ),
            _Allergens(offer),
            const Divider(height: 18),
            SummaryRow(
              label: 'Sous-total',
              value: _price(offer.subtotal, offer.currentSubtotal),
            ),
            SummaryRow(
              label: 'Livraison',
              value: _price(offer.deliveryFee, offer.currentDeliveryFee),
            ),
            if (offer.discount > 0)
              SummaryRow(
                label: 'Remise',
                value: '- ${Formatters.price(offer.discount)}',
                valueColor: AppColors.success,
              ),
            SummaryRow(
              label: 'Nouveau total',
              value: Formatters.price(offer.total),
              emphasize: true,
            ),
            const SizedBox(height: AppSpacing.s),
            ElevatedButton(
              onPressed: cart.busy ? null : cart.acceptAlternative,
              child: const Text(
                'Accepter ce nouveau total',
                textAlign: TextAlign.center,
              ),
            ),
            TextButton(
              onPressed: cart.busy ? null : cart.keepKitchen,
              child: const Text('Garder ma cuisine'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The kitchen the customer agreed to, and the way back.
class _Accepted extends StatelessWidget {
  const _Accepted({required this.cart});
  final CartController cart;

  @override
  Widget build(BuildContext context) {
    final offer = cart.accepted!;
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Préparé par ${offer.kitchenName}', style: t.titleSmall),
          const SizedBox(height: 2),
          Text(
            offer.slot == null
                ? 'Dès que possible, arrivée vers ${offer.estimatedTime}'
                : cart.deliverySlot,
            style: t.bodyMedium,
          ),
          _Allergens(offer),
          TextButton(
            onPressed: cart.busy ? null : cart.keepKitchen,
            child: const Text('Garder ma cuisine'),
          ),
        ],
      ),
    );
  }
}

/// The other kitchen follows its own recipe: its allergens may differ.
class _Allergens extends StatelessWidget {
  const _Allergens(this.offer);
  final KitchenAlternative offer;

  @override
  Widget build(BuildContext context) => offer.allergens.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s),
          child: Text(
            'Allergènes chez ${offer.kitchenName} : ${offer.allergens.join(', ')}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        );
}

/// One day of windows, with the arrows and the calendar to change it.
class _Windows extends StatelessWidget {
  const _Windows({required this.cart, required this.availability});
  final CartController cart;
  final DeliveryAvailability availability;

  static String _iso(DateTime day) => day.toIso8601String().substring(0, 10);

  void _shift(int days) => cart.loadAvailability(
    date: _iso(
      DateTime.parse('${availability.date}T00:00:00Z')
          .add(Duration(days: days)),
    ),
  );

  Future<void> _pickDay(BuildContext context) async {
    final first = DateTime.parse(availability.minDate);
    final last = DateTime.parse(availability.maxDate);
    final shown = DateTime.parse(availability.date);
    final day = await showDatePicker(
      context: context,
      currentDate: DateTime.parse(availability.today),
      initialDate: shown.isBefore(first)
          ? first
          : shown.isAfter(last)
          ? last
          : shown,
      firstDate: first,
      lastDate: last,
      builder: (_, child) => AccessibleActions(child: child!),
    );
    if (day != null && context.mounted) {
      await cart.loadAvailability(date: _iso(day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = availability;
    final t = Theme.of(context).textTheme;
    final ready = !cart.busy && !cart.availabilityLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Jour précédent',
              onPressed: ready && a.date.compareTo(a.minDate) > 0
                  ? () => _shift(-1)
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: ready ? () => _pickDay(context) : null,
                child: Text(a.dayLabel(a.date), textAlign: TextAlign.center),
              ),
            ),
            IconButton(
              tooltip: 'Jour suivant',
              onPressed: ready && a.date.compareTo(a.maxDate) < 0
                  ? () => _shift(1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (!a.hasRoom)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Semantics(
              liveRegion: true,
              child: Text(
                a.slots.isEmpty
                    ? 'Pas de livraison ce jour-là.'
                    : 'Tout est complet ce jour-là.',
                textAlign: TextAlign.center,
                style: t.bodyMedium,
              ),
            ),
          ),
        if (!a.hasRoom && a.nextDate != null)
          TextButton(
            onPressed: ready
                ? () => cart.loadAvailability(date: a.nextDate)
                : null,
            child: Text(
              'Voir : ${a.dayLabel(a.nextDate!)}',
              textAlign: TextAlign.center,
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.s,
          children: [
            for (final slot in a.slots)
              ChoiceChip(
                showCheckmark: false,
                selected: cart.slot?.startsAt == slot.startsAt,
                onSelected: !ready
                    ? null
                    : slot.full
                    // Another kitchen may still have room at that time.
                    ? (_) => cart.loadAvailability(date: a.date, wanted: slot)
                    : (_) => cart.setSlot(slot),
                label: slot.full
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [Text(slot.label), const Text('Complet')],
                      )
                    : Text(slot.label),
              ),
          ],
        ),
      ],
    );
  }
}
