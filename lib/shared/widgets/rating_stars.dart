import 'package:flutter/material.dart';

/// Cinq étoiles à toucher ; [onRated] nul pendant un envoi.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, required this.onRated});
  final int rating;
  final ValueChanged<int>? onRated;

  @override
  Widget build(BuildContext context) => Wrap(
    children: [
      for (var i = 1; i <= 5; i++)
        IconButton(
          tooltip: '$i étoile${i == 1 ? '' : 's'}',
          isSelected: i <= rating,
          onPressed: onRated == null ? null : () => onRated!(i),
          icon: Icon(i <= rating ? Icons.star : Icons.star_border),
        ),
    ],
  );
}
