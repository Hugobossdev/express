import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';
import 'package:miadounou/theme.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/order_models.dart';
import '../../core/repositories/http_api_client.dart';
import '../../core/repositories/reviews_repository.dart';
import '../../core/state/order_controller.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/rating_stars.dart';

class ReviewsPage extends StatefulWidget {
  const ReviewsPage({super.key, this.orderId});
  final String? orderId;
  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<ReviewsPage> {
  final comment = TextEditingController();
  List<CustomerReview> reviews = [];
  String? cursor, error, submissionError, orderId, key;
  bool mine = false, busy = false, sending = false, loaded = false;
  int rating = 0, generation = 0;
  Map<String, dynamic>? pending;
  @override
  void initState() {
    super.initState();
    orderId = widget.orderId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        load();
        if (context.read<SessionController>().isAuthenticated) {
          context.read<OrderController>().load();
        }
      }
    });
  }

  @override
  void dispose() {
    generation++;
    comment.dispose();
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    final g = ++generation;
    setState(() {
      busy = true;
      error = null;
      if (!more) {
        reviews = [];
        cursor = null;
        loaded = false;
      }
    });
    try {
      final page = await context.read<ReviewsRepository>().page(
        mine: mine,
        cursor: more ? cursor : null,
      );
      if (mounted && g == generation) {
        setState(() {
          final ids = reviews.map((r) => r.id).toSet();
          reviews = [...reviews, ...page.items.where((r) => ids.add(r.id))];
          cursor = page.nextCursor;
          loaded = true;
        });
      }
    } catch (e) {
      if (mounted && g == generation) {
        setState(
          () => error = e is ApiException
              ? e.message
              : 'Impossible de charger les avis.',
        );
      }
    } finally {
      if (mounted && g == generation) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (sending || orderId == null) return;
    if (rating == 0) {
      setState(() => submissionError = 'Choisis une note de 1 à 5 étoiles.');
      return;
    }
    if (comment.text.trim().isEmpty || comment.text.trim().length > 240) {
      setState(
        () => submissionError = 'Écris un commentaire de 1 à 240 caractères.',
      );
      return;
    }
    pending ??= {
      'orderId': orderId!,
      'rating': rating,
      'comment': comment.text.trim(),
    };
    key ??= HttpApiClient.newIdempotencyKey();
    setState(() {
      sending = true;
      submissionError = null;
    });
    try {
      await context.read<ReviewsRepository>().submit(
        pending!['orderId'],
        pending!['rating'],
        pending!['comment'],
        key!,
      );
      if (!mounted) return;
      setState(() {
        pending = null;
        key = null;
        comment.clear();
        orderId = null;
        mine = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Avis reçu, en attente de modération.')),
      );
      await load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        submissionError = e is ApiException
            ? e.message
            : 'Envoi non confirmé. Réessaie avec le même avis.';
        if (e is ApiException &&
            e.statusCode != null &&
            e.statusCode! >= 400 &&
            e.statusCode! < 500 &&
            e.statusCode != 408) {
          pending = null;
          key = null;
        }
      });
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authenticated = context.watch<SessionController>().isAuthenticated;
    final orders = context.watch<OrderController>();
    final delivered = orders.orders
        .where((o) => o.deliveryStatus == DeliveryStatus.delivered)
        .toList();
    final ids = delivered.map((o) => o.id).toSet();
    return AccessibleActions(
      child: Scaffold(
        appBar: AppBar(title: const Text('Avis et notes')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!authenticated)
              TextButton(
                onPressed: () {
                  context.read<SessionController>().returnLocation =
                      '${AppRoutes.reviews}${widget.orderId == null ? '' : '?commande=${widget.orderId}'}';
                  context.push(AppRoutes.login);
                },
                child: const Text('Se connecter pour donner un avis'),
              )
            else ...[
              Text(
                'Ton expérience',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Un avis par commande livrée ; chaque plat se note depuis le détail de la commande. Il sera visible publiquement après modération, sous le nom « Client vérifié ». Ne partage pas de coordonnées personnelles.',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey(orderId),
                initialValue: orderId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Commande livrée'),
                items: [
                  if (orderId != null && !ids.contains(orderId))
                    DropdownMenuItem(
                      value: orderId,
                      child: Text(
                        'Commande n° ${Formatters.shortId(orderId!)}',
                      ),
                    ),
                  ...delivered.map(
                    (o) => DropdownMenuItem(
                      value: o.id,
                      child: Text(
                        'Commande n° ${Formatters.shortId(o.id)} · ${o.createdAt.toLocal().toString().split(' ').first}',
                      ),
                    ),
                  ),
                ],
                onChanged: sending || pending != null
                    ? null
                    : (v) => setState(() => orderId = v),
              ),
              if (delivered.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Seules les commandes livrées peuvent recevoir un avis.',
                  ),
                ),
              if (orders.nextCursor != null)
                TextButton(
                  onPressed: orders.loadingMore ? null : orders.loadMore,
                  child: const Text('Charger d’autres commandes'),
                ),
              if (orders.error != null)
                TextButton(
                  onPressed: orders.load,
                  child: const Text('Réessayer le chargement des commandes'),
                ),
              RatingStars(
                rating: rating,
                onRated: sending || pending != null
                    ? null
                    : (value) => setState(() => rating = value),
              ),
              TextField(
                controller: comment,
                enabled: !sending && pending == null,
                maxLength: 240,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Ton commentaire'),
              ),
              FilledButton(
                onPressed: sending || orderId == null ? null : submit,
                child: Text(
                  sending
                      ? 'Envoi…'
                      : pending != null
                      ? 'Vérifier l’envoi'
                      : 'Soumettre mon avis',
                ),
              ),
              if (submissionError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    submissionError!,
                    style: TextStyle(color: AccessibleActions.error),
                  ),
                ),
              if (pending != null)
                const Text(
                  'La réponse n’est pas confirmée. Le même avis sera renvoyé sans créer de doublon.',
                ),
              const SizedBox(height: 24),
            ],
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Avis publiés'),
                  selected: !mine,
                  onSelected: busy
                      ? null
                      : (_) {
                          setState(() => mine = false);
                          load();
                        },
                ),
                if (authenticated)
                  ChoiceChip(
                    label: const Text('Mes avis'),
                    selected: mine,
                    onSelected: busy
                        ? null
                        : (_) {
                            setState(() => mine = true);
                            load();
                          },
                  ),
              ],
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null) ...[
              const SizedBox(height: AppSpacing.s),
              AppNotice(
                tone: AppNoticeTone.danger,
                icon: Icons.error_outline,
                message: error!,
              ),
              TextButton(
                onPressed: busy ? null : () => load(),
                child: const Text('Réessayer'),
              ),
            ],
            if (loaded && reviews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('Aucun avis pour le moment.'),
              ),
            for (final review in reviews)
              ReviewCard(review: review, named: mine),
            if (cursor != null)
              TextButton(
                onPressed: busy ? null : () => load(more: true),
                child: const Text('Charger plus d’avis'),
              ),
          ],
        ),
      ),
    );
  }
}

/// [named] : dit sur quoi porte l'avis, utile dans « Mes avis ».
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, this.named = false});
  final CustomerReview review;
  final bool named;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (named) Text(review.productName ?? 'Commande entière'),
          Text(
            '${review.rating}/5 · ${review.statusLabel}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if (review.comment.isNotEmpty) Text(review.comment),
          const SizedBox(height: 8),
          Text(
            review.createdAt.toLocal().toString().split(' ').first,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
