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
      Icons.shopping_cart_outlined,
      Icons.shopping_cart,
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
      // A floating white capsule; the cart sits in the middle as a raised
      // orange disc, the only tab without a visible label.
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
          // Like the iOS tab bar, labels grow only slightly with the text
          // size; the bar grows with them instead of clipping.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.raised,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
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
                            customBorder: const StadiumBorder(),
                            // Tapping the current tab returns to its root.
                            onTap: () =>
                                shell.goBranch(i, initialLocation: i == index),
                            child: isCart
                                ? _CartDisc(
                                    tab: tab,
                                    selected: selected,
                                    count: cartCount,
                                  )
                                : _TabItem(tab: tab, selected: selected),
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
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.tab, required this.selected});
  final _TabSpec tab;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.action : AppColors.secondaryText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 6),
        // The active tab sits on a peach pill; its icon takes the deep
        // orange (3.2:1 on peach), the label keeps the readable ink.
        AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppMotion.base,
          curve: AppMotion.enter,
          width: 52,
          height: 30,
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: PopIn(
            key: ValueKey(selected),
            child: Icon(
              selected ? tab.activeIcon : tab.icon,
              size: 24,
              color: selected ? AppColors.primaryDeep : color,
            ),
          ),
        ),
        const SizedBox(height: 2),
        // On narrow phones a long label shrinks a little instead of being cut.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tab.label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// The cart: an orange disc lifted above the capsule, its count on a badge.
class _CartDisc extends StatelessWidget {
  const _CartDisc({
    required this.tab,
    required this.selected,
    required this.count,
  });
  final _TabSpec tab;
  final bool selected;
  final int count;

  static const double _size = 58;

  @override
  Widget build(BuildContext context) => OverflowBox(
    maxHeight: double.infinity,
    alignment: Alignment.center,
    child: Transform.translate(
      offset: const Offset(0, -14),
      child: Badge(
        isLabelVisible: count > 0,
        offset: const Offset(-2, 0),
        label: PopIn(key: ValueKey(count), child: Text('$count')),
        backgroundColor: AppColors.danger,
        textColor: Colors.white,
        child: Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            // The reference's glossy disc: light orange top-left to deep.
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: selected
                  ? const [AppColors.primaryDeep, AppColors.action]
                  : const [AppColors.primaryLight, AppColors.primaryDeep],
            ),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.white, width: 4),
            boxShadow: AppShadows.raised,
          ),
          child: Icon(
            selected ? tab.activeIcon : tab.icon,
            size: 26,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

class _TabSpec {
  final String path;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _TabSpec(this.path, this.icon, this.activeIcon, this.label);
}
