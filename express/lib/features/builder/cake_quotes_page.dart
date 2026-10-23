import 'package:miadounou/features/orders/checkout_recovery_panel.dart';
import 'package:go_router/go_router.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/features/builder/cake_checkout_dialog.dart';
import 'package:miadounou/features/builder/cake_images.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';
import 'package:miadounou/core/state/cake_quotes_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/theme.dart';

class CakeQuotesPage extends StatefulWidget {
  const CakeQuotesPage({super.key});
  @override
  State<CakeQuotesPage> createState() => _CakeQuotesPageState();
}

class _CakeQuotesPageState extends State<CakeQuotesPage> {
  late final CakeQuotesController controller;
  late final SessionController session;
  final description = TextEditingController();
  String? productId;
  DateTime? requestedTime;
  late int epoch;
  String? owner;
  @override
  void initState() {
    super.initState();
    session = context.read<SessionController>();
    epoch = session.accountEpoch;
    owner = session.user?.id;
    controller = CakeQuotesController(context.read<CakeQuotesRepository>());
    session.addListener(_sessionChanged);
    if (session.user != null) controller.load();
  }

  void _sessionChanged() {
    if (epoch == session.accountEpoch && owner == session.user?.id) return;
    epoch = session.accountEpoch;
    owner = session.user?.id;
    controller.reset();
    description.clear();
    productId = null;
    requestedTime = null;
    if (mounted) setState(() {});
    if (session.user != null) controller.load();
  }

  @override
  void dispose() {
    session.removeListener(_sessionChanged);
    controller.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final current = epoch;
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 3)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 180)),
    );
    if (!mounted || epoch != current || day == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 12, minute: 0),
    );
    if (!mounted || epoch != current || time == null) return;
    setState(
      () => requestedTime = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mes devis gâteau')),
    body: session.user == null
        ? const Center(child: Text('Connecte-toi pour demander un devis.'))
        : AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final products = context
                  .watch<CatalogController>()
                  .products
                  .where((p) => p.cakePolicy != null && p.available)
                  .toList();
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.m),
                children: [
                  CheckoutRecoveryPanel(
                    revision: controller.items.hashCode,
                    onResolved: () => controller.load(),
                  ),
                  const Text(
                    'Décris ta création pour recevoir une proposition de la cuisine. Le montant proposé concerne le gâteau, hors livraison.',
                  ),
                  const Text(
                    'Accepte la proposition, puis vérifie la livraison et le total avant de créer la commande. Ajoute tes images avant que la cuisine émette son offre.',
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: products.any((p) => p.id == productId)
                        ? productId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Gâteau de référence',
                    ),
                    items: products
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(p.name),
                          ),
                        )
                        .toList(),
                    onChanged: controller.busy || controller.pending
                        ? null
                        : (value) => setState(() => productId = value),
                  ),
                  TextField(
                    controller: description,
                    maxLength: 2000,
                    maxLines: 4,
                    enabled: !controller.busy && !controller.pending,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Taille, décoration, message et précisions',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: controller.busy || controller.pending
                        ? null
                        : chooseDate,
                    child: Text(
                      requestedTime == null
                          ? 'Choisir la date souhaitée'
                          : requestedTime!.toString().substring(0, 16),
                    ),
                  ),
                  FilledButton(
                    onPressed:
                        controller.busy ||
                            controller.pending ||
                            productId == null ||
                            requestedTime == null ||
                            description.text.trim().isEmpty
                        ? null
                        : () => controller.submit({
                            'productId': productId,
                            'description': description.text.trim(),
                            'requestedTime': requestedTime!
                                .toUtc()
                                .toIso8601String(),
                          }),
                    child: const Text('Demander un devis'),
                  ),
                  if (controller.busy) const LinearProgressIndicator(),
                  if (controller.error != null)
                    Text(
                      controller.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (controller.pending)
                    TextButton(
                      onPressed: controller.busy ? null : controller.retry,
                      child: const Text('Réessayer la même opération'),
                    ),
                  TextButton(
                    onPressed: controller.busy ? null : () => controller.load(),
                    child: const Text('Actualiser mes devis'),
                  ),
                  if (!controller.busy && controller.items.isEmpty)
                    const Text('Aucun devis à afficher.'),
                  for (final quote in controller.items)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.m),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              quote.productName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(quote.description),
                            CakeImages(
                              key: ValueKey(quote.id),
                              quote: quote,
                              reload: () => controller.load(),
                            ),
                            if (quote.orderId != null)
                              TextButton(
                                onPressed: () => context.push(
                                  '${AppRoutes.orderDetail}/${quote.orderId}',
                                ),
                                child: const Text(
                                  'Consulter la commande et payer',
                                ),
                              ),
                            if (quote.status == 'ACCEPTED' &&
                                quote.orderId == null &&
                                !quote.expired &&
                                quote.productionReady)
                              FilledButton(
                                onPressed: controller.busy
                                    ? null
                                    : () async {
                                        final current = epoch;
                                        final router = GoRouter.of(context);
                                        final orderId =
                                            await showDialog<String>(
                                              context: context,
                                              barrierDismissible: false,
                                              builder: (_) =>
                                                  CakeCheckoutDialog(
                                                    quote: quote,
                                                  ),
                                            );
                                        if (!mounted || epoch != current) {
                                          return;
                                        }
                                        await controller.load();
                                        if (!mounted || epoch != current) {
                                          return;
                                        }
                                        if (orderId != null) {
                                          router.push(
                                            '${AppRoutes.orderDetail}/$orderId',
                                          );
                                        }
                                      },
                                child: const Text('Commander ce gâteau'),
                              ),
                            if (quote.status == 'ACCEPTED' &&
                                !quote.productionReady)
                              const Text(
                                'Ce devis ancien ne contient pas de recette validée. Demande une nouvelle proposition.',
                              ),
                            Text(
                              'Date souhaitée : ${quote.requestedTime.toLocal().toString().substring(0, 16)}',
                            ),
                            Text(
                              quote.expired
                                  ? 'Offre expirée'
                                  : {
                                          'REQUESTED': 'Demande envoyée',
                                          'OFFERED': 'Proposition reçue',
                                          'REJECTED': 'Demande refusée',
                                          'ACCEPTED': 'Proposition acceptée',
                                        }[quote.status] ??
                                        quote.status,
                            ),
                            if (quote.amount != null)
                              Text(
                                '${Formatters.price(quote.amount!)} hors livraison',
                              ),
                            if (quote.terms != null) Text(quote.terms!),
                            if (quote.expiresAt != null)
                              Text(
                                'Validité : ${quote.expiresAt!.toLocal().toString().substring(0, 16)}',
                              ),
                            if (quote.status == 'OFFERED' && !quote.expired)
                              TextButton(
                                onPressed: controller.busy || controller.pending
                                    ? null
                                    : () => controller.accept(quote),
                                child: const Text(
                                  'Accepter cette proposition (sans paiement)',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: controller.busy || controller.page == 1
                            ? null
                            : () => controller.load(
                                targetPage: controller.page - 1,
                              ),
                        child: const Text('Précédent'),
                      ),
                      Text('Page ${controller.page}'),
                      TextButton(
                        onPressed: controller.busy || !controller.hasMore
                            ? null
                            : () => controller.load(
                                targetPage: controller.page + 1,
                              ),
                        child: const Text('Suivant'),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
  );
}
