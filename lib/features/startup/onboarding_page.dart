import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../shared/widgets/motion.dart';
import '../../theme.dart';

/// EX-02 Onboarding
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _index = 0;

  static const List<_Slide> _slides = [
    _Slide(
      image: AppImages.spread,
      title: 'Une cuisine, mille combinaisons',
      body: 'Nos cuisines préparent chaque plat à la commande. Aucun stock de plats finis, que du frais.',
    ),
    _Slide(
      image: AppImages.jollof,
      title: 'Compose ton repas comme tu l\'aimes',
      body: 'Base, protéine, légumes, sauces et suppléments : le prix se recalcule à chaque choix.',
    ),
    _Slide(
      image: AppImages.skewers,
      title: 'Suivi de A à Z',
      body: 'Paiement, préparation et livraison suivis étape par étape, avec un support joignable de 9 h à 22 h.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// How far step [index] is from the page being shown (0 = current,
  /// 1 = a full page away). Always 0 when "reduce motion" is on.
  double _distanceFrom(BuildContext context, int index) {
    if (MediaQuery.disableAnimationsOf(context)) return 0;
    if (!_controller.hasClients || !_controller.position.haveDimensions) {
      return (index - _index).abs().clamp(0, 1).toDouble();
    }
    final page = _controller.page ?? _index.toDouble();
    return (page - index).abs().clamp(0.0, 1.0);
  }

  void _finish() {
    context.read<SessionController>().completeOnboarding();
    // Only French exists for now: the language step comes back with the
    // first translation (see the launch inventory, lot 3).
    context.go(AppRoutes.zone);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: constraints.maxWidth.clamp(320.0, double.infinity),
              child: SingleChildScrollView(
                child: SizedBox(
                  height: constraints.maxHeight.clamp(480.0, double.infinity),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.s),
                          child: TextButton(
                            onPressed: _finish,
                            child: const Text('Passer'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _controller,
                          itemCount: _slides.length,
                          onPageChanged: (i) => setState(() => _index = i),
                          itemBuilder: (context, i) {
                            final s = _slides[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.l,
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) =>
                                    SingleChildScrollView(
                                      child: Column(
                                        children: [
                                          SizedBox(
                                            height:
                                                (constraints.maxHeight * 0.58)
                                                    .clamp(160.0, 420.0),
                                            // The photo follows the swipe:
                                            // it settles to full size as
                                            // its step becomes current.
                                            child: AnimatedBuilder(
                                              animation: _controller,
                                              builder: (context, child) =>
                                                  Transform.scale(
                                                    scale:
                                                        1 -
                                                        0.08 *
                                                            _distanceFrom(
                                                              context,
                                                              i,
                                                            ),
                                                    child: child,
                                                  ),
                                              child: FoodImage(
                                                asset: s.image,
                                                width: double.infinity,
                                                height: double.infinity,
                                                radius: 28,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.l),
                                          Text(
                                            s.title,
                                            textAlign: TextAlign.center,
                                            style: t.headlineSmall,
                                          ),
                                          const SizedBox(
                                            height: AppSpacing.s + 4,
                                          ),
                                          Text(
                                            s.body,
                                            textAlign: TextAlign.center,
                                            style: t.bodyMedium?.copyWith(
                                              color: AppColors.secondaryText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.l),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          _slides.length,
                          (i) => AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : AppMotion.base,
                            curve: AppMotion.enter,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _index ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _index
                                  ? AppColors.primary
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.l),
                        child: ElevatedButton(
                          onPressed: () {
                            if (_index == _slides.length - 1) {
                              _finish();
                            } else if (MediaQuery.disableAnimationsOf(
                              context,
                            )) {
                              _controller.jumpToPage(_index + 1);
                            } else {
                              _controller.nextPage(
                                duration: AppMotion.base,
                                curve: AppMotion.enter,
                              );
                            }
                          },
                          child: Text(
                            _index == _slides.length - 1
                                ? 'Commencer'
                                : 'Suivant',
                          ),
                        ),
                      ),
                    ],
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

class _Slide {
  final String image;
  final String title;
  final String body;
  const _Slide({required this.image, required this.title, required this.body});
}
