import 'package:provider/provider.dart';

import '../../core/state/catalog_controller.dart';
import 'app_state_views.dart';
import 'data_notices.dart';
import 'motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_environment.dart';
import '../../core/models/catalog_models.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';

import 'package:go_router/go_router.dart';

import '../../theme.dart';

/// Rounded image with graceful fallback when the asset is missing.
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.asset,
    this.width,
    this.height,
    this.radius = AppRadius.md,
    this.fit = BoxFit.cover,
    this.fallback,
  });

  final String asset;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  /// Shown until the photo is there, or when it never comes.
  final Widget? fallback;

  Widget _placeholder() =>
      fallback ??
      Container(
        width: width,
        height: height,
        color: AppColors.surfaceSoft,
        child: const Icon(
          Icons.restaurant_menu,
          color: AppColors.secondaryText,
        ),
      );

  /// Decodes at the displayed size (not the full upload) to save memory and
  /// mobile data; null lets Flutter use the intrinsic size.
  int? _decodeWidth(BuildContext context) {
    final w = width;
    if (w == null || !w.isFinite || w <= 0) return null;
    return (w * MediaQuery.devicePixelRatioOf(context)).round();
  }

  /// Dev seeds store photos on the backend's loopback origin, which on a
  /// phone or emulator is the device itself: serve them from the API host.
  @visibleForTesting
  static String resolveUrl(String url, String apiBaseUrl) {
    final uri = Uri.tryParse(url);
    final api = Uri.tryParse(apiBaseUrl);
    const loopback = ['localhost', '127.0.0.1', '::1'];
    if (uri == null || api == null || api.host.isEmpty) return url;
    if (!loopback.contains(uri.host) || loopback.contains(api.host)) return url;
    return uri
        .replace(scheme: api.scheme, host: api.host, port: api.port)
        .toString();
  }

  @override
  Widget build(BuildContext context) {
    final asset = resolveUrl(this.asset, AppEnvironment.apiBaseUrl);
    final uri = Uri.tryParse(asset);
    final remote =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    final cacheWidth = _decodeWidth(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: asset.isEmpty
          ? _placeholder()
          : remote
          ? Image.network(
              asset,
              width: width,
              height: height,
              fit: fit,
              cacheWidth: cacheWidth,
              // Product names are always shown beside the photo.
              excludeFromSemantics: true,
              // Space is reserved while loading: no layout jump.
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : fallback ??
                        SkeletonBox(
                          width: width,
                          height: height ?? 84,
                          radius: 0,
                        ),
              // The web reports no download progress, so loadingBuilder never
              // shows its skeleton there: keep a tinted backdrop until the
              // first frame instead of a blank card.
              frameBuilder: (context, child, frame, sync) => sync
                  ? child
                  : Stack(
                      fit: StackFit.passthrough,
                      children: [
                        if (fallback == null)
                          const Positioned.fill(
                            child: ColoredBox(color: AppColors.surfaceSoft),
                          )
                        // Gone with the first frame: a cut-out photo is
                        // transparent around the food.
                        else if (frame == null)
                          Positioned.fill(child: fallback!),
                        reduceMotion
                            ? Opacity(
                                opacity: frame == null ? 0 : 1,
                                child: child,
                              )
                            : AnimatedOpacity(
                                opacity: frame == null ? 0 : 1,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                                child: child,
                              ),
                      ],
                    ),
              errorBuilder: (_, _, _) => _placeholder(),
            )
          : Image.asset(
              asset,
              width: width,
              height: height,
              fit: fit,
              cacheWidth: cacheWidth,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => _placeholder(),
            ),
    );
  }
}

class ProductBadgeChip extends StatelessWidget {
  const ProductBadgeChip({super.key, required this.badge});
  final ProductBadge badge;

  @override
  Widget build(BuildContext context) {
    if (badge == ProductBadge.none) return const SizedBox.shrink();
    final (label, color) = switch (badge) {
      // One quiet style: the photo carries the colour, not the badge.
      ProductBadge.populaire => ('Populaire', AppColors.ink),
      ProductBadge.nouveau => ('Nouveau', AppColors.ink),
      ProductBadge.bestSeller => ('Best-seller', AppColors.ink),
      ProductBadge.promo => ('Offre', AppColors.ink),
      ProductBadge.none => ('', AppColors.ink),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// The dish photo flies from a card to its page. [tag] is unique per list
/// (a dish can sit in two rows of one screen); null: no flight.
class ProductPhotoHero extends StatelessWidget {
  const ProductPhotoHero({super.key, required this.tag, required this.child});
  final Object? tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => tag == null
      ? child
      : HeroMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: Hero(tag: tag!, child: child),
        );
}

/// A product photo with its badge and, when relevant, the sold-out veil.
class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto({
    required this.product,
    required this.width,
    required this.height,
    required this.radius,
    this.decodeWidth,
    this.badgeRightInset = 8,
    this.heroTag,
    this.showPrepTime = false,
  });
  final Product product;
  final double width;
  final Object? heroTag;

  /// Preparation time as a pill on the photo (cards with no meta line).
  final bool showPrepTime;

  /// Room kept free on the right of the badge (for an overlaid control).
  final double badgeRightInset;

  /// Null: the photo fills the height its parent gives it.
  final double? height;
  final double radius;

  /// Layout width when [width] is unbounded (decode-size hint only).
  final double? decodeWidth;

  @override
  Widget build(BuildContext context) {
    // Sold-out photos are dimmed, so the state is not carried by the
    // label alone.
    final photo = Opacity(
      opacity: product.available ? 1 : 0.55,
      child: ProductPhotoHero(
        tag: heroTag,
        child: FoodImage(
          asset: product.listImage,
          width: width.isFinite ? width : decodeWidth,
          height: height,
          radius: radius,
        ),
      ),
    );
    return Stack(
      fit: height == null ? StackFit.expand : StackFit.loose,
      children: [
        if (height == null) Positioned.fill(child: photo) else photo,
        ..._overlays(context),
      ],
    );
  }

  List<Widget> _overlays(BuildContext context) => [
    if (product.badge != ProductBadge.none)
      Positioned(
        top: 8,
        left: 8,
        right: badgeRightInset,
        // On a narrow photo the badge shrinks rather than losing letters.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topLeft,
          child: ProductBadgeChip(badge: product.badge),
        ),
      ),
    if (showPrepTime && product.available)
      Positioned(
        left: 8,
        bottom: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.schedule, size: 14, color: AppColors.text),
              const SizedBox(width: 4),
              Text(
                '${product.prepMinutes} min',
                semanticsLabel: 'Préparation ${product.prepMinutes} minutes',
                maxLines: 1,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    if (!product.available)
      Positioned(
        left: 8,
        right: 8,
        bottom: 8,
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.text,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              'Épuisé',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
  ];
}

/// Icon + short fact (preparation time, "Composable").
class _MetaLabel extends StatelessWidget {
  const _MetaLabel({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: AppColors.secondaryText),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: AppColors.secondaryText,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
  );
}

/// The price, always whole: on a narrow card it shrinks slightly instead
/// of being cut.
class _Price extends StatelessWidget {
  const _Price({required this.product, required this.style});
  final Product product;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        product.configurable
            ? 'dès ${Formatters.price(product.basePrice)}'
            : Formatters.price(product.basePrice),
        maxLines: 1,
        // 700: the strongest figure of a card (DESIGN.md).
        style: style?.copyWith(
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

bool _canAdd(BuildContext context, Product product) =>
    product.available &&
    context.select<CatalogController?, bool>((c) => c?.canOrder ?? true);

/// Product row of the catalogue, search and favourites lists.
class ProductListCard extends StatelessWidget {
  const ProductListCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.onAdd,
    this.heroTag,
  });
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  /// See [ProductPhotoHero].
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final photoWidth = MediaQuery.sizeOf(context).width < 360 ? 88.0 : 108.0;
    return PressableScale(
      child: Material(
        color: AppColors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            // The photo takes the height of the text beside it (never
            // less than a square), so no card has a hole under its picture.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: photoWidth),
                    child: SizedBox(
                      width: photoWidth,
                      child: _ProductPhoto(
                        product: product,
                        width: photoWidth,
                        height: null,
                        radius: AppRadius.md,
                        heroTag: heroTag,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleSmall?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (product.shortDescription.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            product.shortDescription,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                        ProvenanceNotice(
                          provenance: product.provenance,
                          compact: true,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            _MetaLabel(
                              icon: Icons.schedule,
                              label: '${product.prepMinutes} min',
                            ),
                            if (product.configurable)
                              const _MetaLabel(
                                icon: Icons.tune,
                                label: 'Composable',
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: _Price(
                                product: product,
                                style: t.titleMedium,
                              ),
                            ),
                            // Sold out: no button that looks tappable.
                            if (product.available)
                              AddButton(
                                label: 'Ajouter ${product.name}',
                                onPressed: _canAdd(context, product)
                                    ? onAdd
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Photo-first card used in the home carousels.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    required this.onTap,
    required this.onAdd,
    this.onFavorite,
    this.heroTag,
  });
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  /// Shows a heart on the photo when set.
  final VoidCallback? onFavorite;

  /// See [ProductPhotoHero].
  final Object? heroTag;

  static const double width = 196;
  static const double _photoHeight = 148;

  /// Height a row of tiles needs for [products] at the current text size:
  /// the tallest card decides, so verified products leave no empty band.
  static double heightFor(BuildContext context, Iterable<Product> products) {
    var notices = 0;
    for (final product in products) {
      final count = ProvenanceNotice.compactLines(product.provenance).length;
      if (count > notices) notices = count;
    }
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return _photoHeight + 68 + (40 + 17 * notices) * scale;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      width: width,
      child: PressableScale(
        child: Material(
          color: AppColors.white,
          clipBehavior: Clip.antiAlias,
          // Soft lift, as the reference's dish cards.
          elevation: 2,
          shadowColor: AppColors.text.withValues(alpha: 0.18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            onTap: onTap,
            // In a carousel the card takes the row height and the price
            // sits on its bottom edge; alone, it wraps its content.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        _ProductPhoto(
                          product: product,
                          width: double.infinity,
                          decodeWidth: width,
                          height: _photoHeight,
                          radius: 0,
                          badgeRightInset: onFavorite == null ? 8 : 52,
                          heroTag: heroTag,
                          showPrepTime: true,
                        ),
                        if (onFavorite != null)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: FavoriteButton(
                              product: product,
                              onPressed: onFavorite!,
                            ),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleSmall?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            product.shortDescription,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall?.copyWith(
                              color: AppColors.secondaryText,
                            ),
                          ),
                          ProvenanceNotice(
                            provenance: product.provenance,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 6, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: _Price(
                          product: product,
                          style: t.titleSmall?.copyWith(fontSize: 15),
                        ),
                      ),
                      if (product.available)
                        AddButton(
                          label: 'Ajouter ${product.name}',
                          onPressed: _canAdd(context, product) ? onAdd : null,
                          size: 36,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Heart on a product photo; filled when the dish is a favourite.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.product,
    required this.onPressed,
  });
  final Product product;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final on = context.select<CatalogController?, bool>(
      (c) => c?.isFavorite(product.id) ?? false,
    );
    final label = on
        ? 'Retirer ${product.name} des favoris'
        : 'Ajouter ${product.name} aux favoris';
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onPressed,
          radius: 24,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                  boxShadow: AppShadows.soft,
                ),
                child: PopIn(
                  key: ValueKey(on),
                  child: Icon(
                    on ? Icons.favorite : Icons.favorite_border,
                    size: 18,
                    color: on ? AppColors.primaryDeep : AppColors.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Toggles [product] in the favourites, or sends a guest to sign in first.
Future<void> toggleFavoriteOrSignIn(
  BuildContext context,
  Product product,
) async {
  final session = context.read<SessionController>();
  if (!session.isAuthenticated) {
    session.returnLocation = '${AppRoutes.product}/${product.id}';
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Connecte-toi pour retrouver tes favoris. Ton panier est conservé.',
        ),
      ),
    );
    context.push(AppRoutes.login);
    return;
  }
  // A light tap with the heart's pop.
  HapticFeedback.lightImpact();
  final refused = await context.read<CatalogController>().toggleFavorite(
    product.id,
  );
  if (refused == null || !context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text('Favori non enregistré : $refused')));
}

/// Round "add" control. The disc is [size] wide; the touch target is always
/// at least 48 dp (Android minimum, above iOS's 44 pt).
class AddButton extends StatelessWidget {
  const AddButton({
    super.key,
    required this.onPressed,
    this.size = 38,
    this.label = 'Ajouter au panier',
  });
  final VoidCallback? onPressed;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final target = size < 48 ? 48.0 : size;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          radius: target / 2,
          child: SizedBox(
            width: target,
            height: target,
            child: Center(
              child: AnimatedContainer(
                duration: AppMotion.fast,
                width: size,
                height: size,
                decoration: BoxDecoration(
                  // Vivid like the filled buttons: the white glyph is 3.8:1.
                  color: enabled
                      ? AppColors.primaryDeep
                      : AppColors.disabledFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add,
                  color: enabled ? Colors.white : AppColors.disabledLabel,
                  size: size * 0.55,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Section header with optional "Voir tout" action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontSize: 20),
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.secondaryText),
                ),
              ),
          ],
        ),
      ),
      if (actionLabel != null && onAction != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(actionLabel!),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
    ],
  );
}

/// A category shown as a small plate: round photo on a white rim.
class CategoryBubble extends StatelessWidget {
  const CategoryBubble({
    super.key,
    required this.category,
    required this.onTap,
    this.selected = false,
    this.asIcon = false,
  });
  final Category category;
  final VoidCallback onTap;
  final bool selected;

  /// An orange food glyph on a peach disc (home strip) instead of the photo.
  final bool asIcon;

  static const double _plate = 72;
  static const double _iconPlate = 60;

  /// Height of a row of bubbles at the current text size (two label lines).
  static double heightFor(BuildContext context, {bool asIcon = false}) =>
      (asIcon ? _iconPlate : _plate) +
      12 +
      32 * MediaQuery.textScalerOf(context).scale(1);

  /// Glyph for a category, from its slug or name (the API sends no icon).
  static IconData iconFor(Category category) {
    final key = '${category.slug} ${category.name}'.toLowerCase();
    // First match wins: specific words before broad ones.
    const map = <String, IconData>{
      'petit-dej': Icons.free_breakfast,
      'accompagnement': Icons.tapas,
      'bol': Icons.rice_bowl,
      'grill': Icons.outdoor_grill,
      'brais': Icons.outdoor_grill,
      'alloco': Icons.outdoor_grill,
      'brochette': Icons.outdoor_grill,
      'burger': Icons.lunch_dining,
      'pizza': Icons.local_pizza,
      'sandwich': Icons.bakery_dining,
      'wrap': Icons.bakery_dining,
      'boisson': Icons.local_drink,
      'jus': Icons.local_drink,
      'patisserie': Icons.cake,
      'pâtisserie': Icons.cake,
      'gâteau': Icons.cake,
      'gateau': Icons.cake,
      'cake': Icons.cake,
      'dessert': Icons.icecream,
      'salade': Icons.eco,
      'entree': Icons.eco,
      'entrée': Icons.eco,
      'poisson': Icons.set_meal,
      'poulet': Icons.kebab_dining,
      'viande': Icons.kebab_dining,
      'pâtes': Icons.ramen_dining,
      'pates': Icons.ramen_dining,
      'riz': Icons.rice_bowl,
      'ivoir': Icons.soup_kitchen,
      'afrique': Icons.soup_kitchen,
      'plats': Icons.dinner_dining,
      'menu': Icons.menu_book,
    };
    for (final entry in map.entries) {
      if (key.contains(entry.key)) return entry.value;
    }
    return Icons.restaurant;
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    // As wide as its name on one line when it fits, so no name is cut in
    // the middle of a word.
    constraints: const BoxConstraints(minWidth: 80, maxWidth: 128),
    child: IntrinsicWidth(
      child: PressableScale(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppMotion.base,
                width: asIcon ? _iconPlate : _plate,
                height: asIcon ? _iconPlate : _plate,
                padding: EdgeInsets.all(asIcon ? 0 : 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  // The reference's soft peach plate: lit from the top.
                  gradient: asIcon
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [AppColors.white, AppColors.surfaceSoft],
                        )
                      : null,
                  boxShadow: asIcon ? AppShadows.soft : null,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.surfaceSoft,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: asIcon
                    ? Icon(
                        iconFor(category),
                        size: 30,
                        color: AppColors.primaryDeep,
                      )
                    : FoodImage(
                        asset: category.imageAsset,
                        width: _plate - 12,
                        height: _plate - 12,
                        radius: _plate,
                      ),
              ),
              const SizedBox(height: 6),
              Text(
                category.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.action : AppColors.text,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 20,
  });
  final int value;

  /// Null disables both buttons (e.g. while the cart is being saved).
  final ValueChanged<int>? onChanged;
  final int min;
  final int max;

  // Removal is a separate, explicit action: the decrease control stops at
  // [min] instead of silently deleting the line.

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.surfaceSoft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepIcon(
          icon: Icons.remove,
          label: 'Diminuer la quantité',
          onTap: value <= min || onChanged == null
              ? null
              : () => onChanged!(value - 1),
        ),
        SizedBox(
          width: 34,
          // The count rolls up or down with the change, like the prices.
          child: ClipRect(
            child: RollingAmount(
              value: value,
              child: Text(
                '$value',
                semanticsLabel: 'Quantité : $value',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        _StepIcon(
          icon: Icons.add,
          label: 'Augmenter la quantité',
          onTap: value >= max || onChanged == null
              ? null
              : () => onChanged!(value + 1),
        ),
      ],
    ),
  );
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Tooltip(
      message: label,
      child: InkResponse(
        onTap: onTap,
        customBorder: const CircleBorder(),
        radius: 24,
        // Cible tactile de 48 px (minimum Android) ; seul le disque visuel reste à 32 px.
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 18,
                color: onTap == null ? AppColors.border : AppColors.text,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
