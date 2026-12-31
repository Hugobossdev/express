import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/catalog_models.dart';
import '../../core/repositories/reviews_repository.dart';
import '../../core/validation/user_error_message.dart';
import '../../theme.dart';
import '../support/reviews_page.dart';

Future<void> showDishReviews(BuildContext context, Product product) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        maxWidth: 640,
      ),
      builder: (_) => _DishReviews(product: product),
    );

class _DishReviews extends StatefulWidget {
  const _DishReviews({required this.product});
  final Product product;
  @override
  State<_DishReviews> createState() => _DishReviewsState();
}

class _DishReviewsState extends State<_DishReviews> {
  List<CustomerReview> reviews = [];
  String? cursor, error;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final page = await context.read<ReviewsRepository>().page(
        productId: widget.product.id,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        reviews = [...reviews, ...page.items];
        cursor = page.nextCursor;
        busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = userErrorMessage(e);
        busy = false;
      });
    }
  }

  void more() {
    setState(() {
      busy = true;
      error = null;
    });
    load();
  }

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.m,
      0,
      AppSpacing.m,
      AppSpacing.l,
    ),
    children: [
      Text(
        'Avis sur ${widget.product.name}',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: AppSpacing.s),
      for (final review in reviews) ReviewCard(review: review),
      if (busy) const LinearProgressIndicator(),
      if (error != null) Text(error!),
      if (!busy && (error != null || cursor != null))
        TextButton(
          onPressed: more,
          child: Text(error != null ? 'Réessayer' : 'Charger plus d’avis'),
        ),
    ],
  );
}
