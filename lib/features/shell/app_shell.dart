import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/cart_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/motion.dart';
import '../../theme.dart';

/// Persistent 5-tab shell. Cart state lives above the shell so tab switches
/// and back navigations always preserve selections.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const List<_TabSpec> _tabs = [
    _TabSpec(AppRoutes.home, Icons.home_outlined, Icons.home, 'Accueil'),
    _TabSpec(
      AppRoutes.explore,
      Icons.explore_outlined,
      Icons.explore,
      'Explorer',
    ),
    _TabSpec(
      AppRoutes.cart,
      Icons.shopping_bag_outlined,
      Icons.shopping_bag,
      'Panier',
    ),
    _TabSpec(
      AppRoutes.orders,
      Icons.receipt_long_outlined,
      Icons.receipt_long,
      'Commandes',
    ),
    _TabSpec(AppRoutes.account, Icons.person_outline, Icons.person, 'Compte'),
  ];

  @override
  Widget build(BuildContext context) {
    final index = shell.currentIndex;
    final cartCount = context.select<CartController, int>((c) => c.count);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: shell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg + 4),
          ),
          boxShadow: AppShadows.raised,
        ),
        child: SafeArea(
          top: false,
          // Like the iOS tab bar, labels grow only slightly with the text
          // size; the bar grows with them instead of clipping.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 66),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(_tabs.length, (i) {
                    final tab = _tabs[i];
                    final selected = i == index;
                    final isCart = tab.path == AppRoutes.cart;
                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: selected,
                        label: isCart && cartCount > 0
                            ? '${tab.label}, $cartCount article${cartCount > 1 ? 's' : ''}'
                            : tab.label,
                        excludeSemantics: true,
                        child: InkWell(
                          // Tapping the current tab returns to its root.
                          onTap: () =>
                              shell.goBranch(i, initialLocation: i == index),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(height: 8),
                              if (isCart)
                                // The cart stands out as a raised orange
                                // button; the count sits on a red badge.
                                Badge(
                                  isLabelVisible: cartCount > 0,
                                  offset: const Offset(2, -2),
                                  label: PopIn(
                                    key: ValueKey(cartCount),
                                    child: Text('$cartCount'),
                                  ),
                                  backgroundColor: AppColors.danger,
                                  textColor: Colors.white,
                                  // Laid out at the pill's height so every
                                  // label sits on one line; the disc
                                  // overflows upward.
                                  child: SizedBox(
                                    width: 56,
                                    height: 30,
                                    child: OverflowBox(
                                      maxHeight: 48,
                                      child: Transform.translate(
                                        offset: const Offset(0, -10),
                                        child: Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? AppColors.action
                                                : AppColors.primary,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.white,
                                              width: 3,
                                            ),
                                            boxShadow: AppShadows.raised,
                                          ),
                                          child: Icon(
                                            selected
                                                ? tab.activeIcon
                                                : tab.icon,
                                            size: 22,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                // The current tab sits on a soft pill; its icon
                                // is filled, so colour is not the only cue.
                                AnimatedContainer(
                                  duration: AppMotion.base,
                                  curve: AppMotion.enter,
                                  width: 56,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.surfaceSoft
                                        : AppColors.surfaceSoft.withValues(
                                            alpha: 0,
                                          ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                  child: PopIn(
                                    key: ValueKey(selected),
                                    child: Icon(
                                      selected ? tab.activeIcon : tab.icon,
                                      size: 24,
                                      color: selected
                                          ? AppColors.action
                                          : AppColors.secondaryText,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 4),
                              // On narrow phones a long label shrinks a
                              // little instead of being cut.
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tab.label,
                                    maxLines: 1,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? AppColors.action
                                              : AppColors.secondaryText,
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  final String path;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _TabSpec(this.path, this.icon, this.activeIcon, this.label);
}
