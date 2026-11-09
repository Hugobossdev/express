import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/product_widgets.dart';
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
      title: 'Une dark kitchen, mille combinaisons',
      body: 'Nos cuisines préparent chaque plat à la commande. Aucun stock de plats finis, que du frais.',
    ),
    _Slide(
      image: AppImages.jollof,
      title: 'Compose ton repas comme tu l\'aimes',
      body: 'Base, protéine, légumes, sauces et suppléments : le Food Builder calcule le prix en direct.',
    ),
    _Slide(
      image: AppImages.skewers,
      title: 'Suivi de A à Z',
      body: 'Paiement, préparation et livraison suivis séparément, avec un support joignable à tout moment.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
                                                (constraints.maxHeight * 0.55)
                                                    .clamp(160.0, 400.0),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(28),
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
                            duration: const Duration(milliseconds: 220),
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
                            } else {
                              _controller.nextPage(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut,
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
