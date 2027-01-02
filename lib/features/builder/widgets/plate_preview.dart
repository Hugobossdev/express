import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/widgets/builder_recap.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// One thing drawn on the plate.
@immutable
class PlateItem {
  const PlateItem({
    required this.key,
    required this.groupId,
    required this.label,
    required this.slot,
    this.image,
    this.detail,
    this.count = 1,
    this.role = 'extra',
    this.half,
  });
  final String key, groupId, label;
  final PlateSlot slot;
  final String? image, detail;
  final int count;
  final String role;

  /// Left (0) or right (1) part of a base shared in two.
  final int? half;
  bool get ramekin => role == 'sauce';

  String get semantics => [
    count > 1 ? '$count× $label' : label,
    if (detail != null) detail!,
    if (ramekin) 'à part',
  ].join(', ');

  @override
  bool operator ==(Object other) =>
      other is PlateItem &&
      other.key == key &&
      other.semantics == semantics &&
      other.image == image;
  @override
  int get hashCode => Object.hash(key, semantics, image);
}

// Where each role goes when the kitchen set no slot: base at the back with
// its name near the top, protein and sides in front, sauces beside the plate.
const _slots = {
  'base': [PlateSlot(50, 44, 78, 0)],
  'protein': [PlateSlot(67, 71, 42, 2), PlateSlot(50, 74, 36, 3)],
  'side': [PlateSlot(29, 72, 38, 1), PlateSlot(48, 86, 26, 1)],
  'sauce': [PlateSlot(113, 24, 32, 4), PlateSlot(113, 60, 32, 4)],
  'extra': [
    PlateSlot(86, 44, 26, 5),
    PlateSlot(14, 44, 26, 5),
    PlateSlot(50, 90, 26, 5),
  ],
};

/// Behind a name when the kitchen has no photo: one tint per role.
Color _tint(String role) => Color.alphaBlend(switch (role) {
  'base' => AppColors.primaryLight.withValues(alpha: 0.16),
  'protein' => AppColors.primaryDeep.withValues(alpha: 0.26),
  'side' => AppColors.success.withValues(alpha: 0.2),
  'sauce' => AppColors.warning.withValues(alpha: 0.22),
  _ => AppColors.primaryLight.withValues(alpha: 0.38),
}, AppColors.white);

/// The chosen options as they sit on the plate, back to front. Size and spice
/// change the plate without being a thing on it.
List<PlateItem> plateItems(FoodBuilderController b) {
  final items = <PlateItem>[];
  final used = <String, int>{};
  for (final g in b.product.modifierGroups) {
    if (g.role == 'portion' || g.isSpice) continue;
    final role = _slots.containsKey(g.role) ? g.role! : 'extra';
    for (final m in b.selectedModifiers.where((m) => m.groupId == g.id)) {
      final option = g.options.firstWhere((o) => o.id == m.optionId);
      final parts = [
        for (final id in option.mixOf)
          g.options.where((o) => o.id == id).firstOrNull,
      ].nonNulls.toList();
      if (parts.length == 2 && m.servings.length == 2) {
        for (final (i, part) in parts.indexed) {
          items.add(
            PlateItem(
              key: '${option.id}/${part.id}',
              groupId: g.id,
              label: part.label,
              image: part.imageAsset,
              slot: option.plate ?? _slots['base']!.first,
              role: role,
              half: i,
              detail: '${m.servings[i].quantity} ${m.servings[i].unit}',
            ),
          );
        }
        continue;
      }
      final defaults = _slots[role]!;
      final rank = used.update(role, (n) => n + 1, ifAbsent: () => 0);
      items.add(
        PlateItem(
          key: option.id,
          groupId: g.id,
          label: option.label,
          image: option.imageAsset,
          slot: option.plate ?? defaults[rank % defaults.length],
          detail: m.servings.isEmpty || m.quantity > 1
              ? null
              : m.servings.map((s) => '${s.quantity} ${s.unit}').join(', '),
          count: m.quantity,
          role: role,
        ),
      );
    }
  }
  return items..sort((a, b) => a.slot.layer.compareTo(b.slot.layer));
}

/// The plate being composed, seen from above. An illustration of the choices,
/// never a photo of the result: an option without photo shows its name.
class PlatePreview extends StatelessWidget {
  const PlatePreview({super.key, required this.compact, this.onTapGroup});

  /// Small summary that leaves the screen to the choices.
  final bool compact;
  final ValueChanged<String>? onTapGroup;

  @override
  Widget build(BuildContext context) {
    final items = context.select<FoodBuilderController, _Items>(
      (b) => _Items(plateItems(b)),
    );
    final t = Theme.of(context).textTheme;
    final caption = items.list.isEmpty
        ? 'Choisis ta base pour commencer'
        : items.list
              .map((i) => i.detail == null ? i.label : '${i.detail} ${i.label}')
              .join(' · ');
    final height = compact
        ? 72.0
        : (MediaQuery.sizeOf(context).height * 0.24).clamp(150.0, 210.0);
    final plate = _Plate(
      items: items.list,
      diameter: height,
      onTapGroup: compact ? null : onTapGroup,
    );
    final text = Text(
      caption,
      maxLines: compact ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: compact ? TextAlign.start : TextAlign.center,
      style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
    );
    final summary = Semantics(
      button: true,
      label: 'Voir ma composition',
      value: caption,
      excludeSemantics: true,
      onTap: () => showCompositionSheet(context),
      child: InkWell(
        onTap: () => showCompositionSheet(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              if (compact) ...[plate, const SizedBox(width: AppSpacing.s)],
              Expanded(child: text),
              const Icon(Icons.expand_more, color: AppColors.primaryDeep),
            ],
          ),
        ),
      ),
    );
    return Material(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
        child: SmoothSize(
          alignment: Alignment.topCenter,
          child: compact
              ? summary
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: AppSpacing.s),
                    plate,
                    summary,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Lets `select` compare the drawn items, so typing a note or changing the
/// number of plates does not redraw them.
class _Items {
  const _Items(this.list);
  final List<PlateItem> list;
  @override
  bool operator ==(Object other) =>
      other is _Items &&
      other.list.length == list.length &&
      Iterable<int>.generate(list.length)
          .every((i) => other.list[i] == list[i]);
  @override
  int get hashCode => Object.hashAll(list);
}

class _Plate extends StatelessWidget {
  const _Plate({required this.items, required this.diameter, this.onTapGroup});
  final List<PlateItem> items;
  final double diameter;
  final ValueChanged<String>? onTapGroup;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      // The sauces stand to the right of the plate.
      width: diameter * 1.3,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white,
                border: Border.all(color: AppColors.border, width: 2),
                boxShadow: AppShadows.soft,
              ),
            ),
          ),
          for (final item in items) _placed(item),
        ],
      ),
    ),
  );

  Widget _placed(PlateItem item) {
    final drawn = diameter * item.slot.scale / 100;
    // Small pieces keep a full touch target around them.
    final box = onTapGroup == null ? drawn : math.max(48.0, drawn);
    final half = item.half;
    return Positioned(
      key: ValueKey(item.key),
      left:
          (diameter * item.slot.x / 100 - box / 2).clamp(
            0,
            diameter * 1.3 - box,
          ) +
          (half == 1 ? box / 2 : 0),
      top: (diameter * item.slot.y / 100 - box / 2).clamp(0, diameter - box),
      width: half == null ? box : box / 2,
      height: box,
      child: PopIn(
        child: _Piece(
          item: item,
          size: drawn,
          onTap: onTapGroup == null ? null : () => onTapGroup!(item.groupId),
        ),
      ),
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({required this.item, required this.size, this.onTap});
  final PlateItem item;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final image = item.image;
    final width = item.half == null ? size : size / 2;
    final round = Radius.circular(size / 2);
    final shape = switch (item.half) {
      0 => BorderRadius.horizontal(left: round),
      1 => BorderRadius.horizontal(right: round),
      _ => BorderRadius.all(round),
    };
    final named = Container(
      color: _tint(item.role),
      padding: EdgeInsets.all(size * 0.06),
      // The front of a base is covered by what sits on it.
      alignment: item.role == 'base'
          ? Alignment(switch (item.half) {
              0 => 0.3,
              1 => -0.3,
              _ => 0,
            }, -0.55)
          : Alignment.center,
      // Too small to read: the caption beside the plate names it.
      child: onTap == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 64),
                child: Text(
                  item.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: t.labelMedium?.copyWith(
                    color: AppColors.text,
                    height: 1.1,
                  ),
                ),
              ),
            ),
    );
    final piece = Container(
      width: width,
      height: size,
      padding: EdgeInsets.all(item.ramekin ? size * 0.07 : 0),
      decoration: BoxDecoration(
        borderRadius: shape,
        color: item.ramekin ? AppColors.white : _tint(item.role),
        border: Border.all(
          color: item.ramekin ? AppColors.muted : AppColors.white,
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: image != null
            ? FoodImage(
                asset: image,
                width: width,
                height: size,
                radius: 0,
                fallback: named,
              )
            : named,
      ),
    );
    final drawing = Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        piece,
        if (item.count > 1)
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.action,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: PopIn(
                key: ValueKey(item.count),
                child: Text(
                  '×${item.count}',
                  textScaler: TextScaler.noScaling,
                  style: t.labelSmall?.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
    if (onTap == null) return drawing;
    return Semantics(
      button: true,
      label: item.semantics,
      hint: 'Modifier ce choix',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(onTap: onTap, radius: size / 2, child: drawing),
      ),
    );
  }
}
