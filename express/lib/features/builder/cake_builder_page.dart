import 'package:miadounou/features/cart/cart_actions.dart';
import 'package:miadounou/features/builder/real_cake_catalog_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/data/app_images.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

typedef CakeOption = ({String label, int price});

/// EX-15 — Cake Builder : configurateur de gâteau personnalisé.
class CakeBuilderPage extends StatefulWidget {
  const CakeBuilderPage({super.key});

  @override
  State<CakeBuilderPage> createState() => _CakeBuilderPageState();
}

class _CakeBuilderPageState extends State<CakeBuilderPage> {
  static const int _basePrice = 12000;

  static const List<CakeOption> _sizes = [
    (label: '8 parts · 18 cm', price: 0),
    (label: '12 parts · 22 cm', price: 6000),
    (label: '20 parts · 28 cm', price: 14000),
    (label: '30 parts · 2 étages', price: 28000),
  ];
  static const List<CakeOption> _shapes = [
    (label: 'Rond', price: 0),
    (label: 'Carré', price: 1000),
    (label: 'Cœur', price: 2500),
    (label: 'Rectangle', price: 1500),
  ];
  static const List<CakeOption> _flavors = [
    (label: 'Vanille', price: 0),
    (label: 'Chocolat', price: 1500),
    (label: 'Red velvet', price: 3000),
    (label: 'Citron', price: 1500),
    (label: 'Coco-ananas', price: 2500),
  ];
  static const List<CakeOption> _creams = [
    (label: 'Chantilly', price: 0),
    (label: 'Crème au beurre', price: 1500),
    (label: 'Ganache chocolat', price: 2500),
    (label: 'Cream cheese', price: 3000),
  ];
  static const List<CakeOption> _fillings = [
    (label: 'Fruits rouges', price: 2000),
    (label: 'Praliné', price: 2500),
    (label: 'Caramel beurre salé', price: 2500),
    (label: 'Mangue fraîche', price: 2000),
  ];
  static const List<CakeOption> _decorations = [
    (label: 'Fleurs en sucre', price: 3000),
    (label: 'Macarons', price: 4000),
    (label: 'Feuille d\'or', price: 6000),
    (label: 'Topper personnalisé', price: 2500),
    (label: 'Bougies chiffres', price: 1000),
  ];
  static const List<({String label, Color color})> _colors = [
    (label: 'Ivoire', color: Color(0xFFF7EFE3)),
    (label: 'Corail', color: AppColors.primary),
    (label: 'Rose poudré', color: Color(0xFFF3C9D4)),
    (label: 'Bleu ciel', color: Color(0xFFBBD6EE)),
    (label: 'Vert sauge', color: Color(0xFFBCD4C1)),
    (label: 'Chocolat', color: Color(0xFF6B4A33)),
  ];

  int _step = 0;
  String _size = _sizes.first.label;
  String _shape = _shapes.first.label;
  String _flavor = _flavors.first.label;
  String _cream = _creams.first.label;
  final Set<String> _selectedFillings = <String>{};
  final Set<String> _selectedDecorations = <String>{};
  String _color = _colors.first.label;
  final TextEditingController _message = TextEditingController();
  final TextEditingController _reference = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  DateTime? _wantedDate;
  bool _quoteMode = false;

  static const List<String> _stepTitles = [
    'Format',
    'Parfums',
    'Décoration',
    'Détails et date',
  ];

  @override
  void dispose() {
    _message.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  int _priceOf(List<CakeOption> list, String label) => list
      .firstWhere(
        (o) => o.label == label,
        orElse: () => (label: label, price: 0),
      )
      .price;

  int get _total {
    var total = _basePrice;
    total += _priceOf(_sizes, _size);
    total += _priceOf(_shapes, _shape);
    total += _priceOf(_flavors, _flavor);
    total += _priceOf(_creams, _cream);
    for (final f in _selectedFillings) {
      total += _priceOf(_fillings, f);
    }
    for (final d in _selectedDecorations) {
      total += _priceOf(_decorations, d);
    }
    if (_message.text.trim().isNotEmpty) total += 1000;
    return total;
  }

  /// Complex cakes require a quote rather than an instant price.
  bool get _needsQuote =>
      _quoteMode ||
      _size == _sizes.last.label ||
      _selectedDecorations.length >= 3 ||
      _reference.text.trim().isNotEmpty;

  bool get _dateValid {
    final d = _wantedDate;
    if (d == null) return false;
    return d.isAfter(DateTime.now().add(const Duration(hours: 36)));
  }

  bool get _canSubmit => _dateValid;

  String get _composition {
    final parts = <String>[
      _size,
      _shape,
      'Parfum $_flavor',
      'Crème $_cream',
      if (_selectedFillings.isNotEmpty)
        'Garniture : ${_selectedFillings.join(', ')}',
      if (_selectedDecorations.isNotEmpty)
        'Déco : ${_selectedDecorations.join(', ')}',
      'Couleur $_color',
      if (_message.text.trim().isNotEmpty)
        'Message « ${_message.text.trim()} »',
      if (_wantedDate != null) 'Pour le ${Formatters.dateTime(_wantedDate!)}',
      if (_reference.text.trim().isNotEmpty)
        'Référence : ${_reference.text.trim()}',
      if (_notes.text.trim().isNotEmpty) _notes.text.trim(),
    ];
    return parts.join(' · ');
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now.add(const Duration(days: 2)),
      lastDate: now.add(const Duration(days: 180)),
      initialDate: now.add(const Duration(days: 3)),
      helpText: 'Date souhaitée',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 14, minute: 0),
      helpText: 'Heure de retrait / livraison',
    );
    if (!mounted) return;
    setState(
      () => _wantedDate = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 14,
        time?.minute ?? 0,
      ),
    );
  }

  Future<void> _submit() async {
    if (!AppEnvironment.useDemoData) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Gâteau personnalisé'),
          content: const Text(
            'La configuration de gâteau doit encore être envoyée au contrat serveur avec ses options et son image de référence. Aucun panier réel n’a été modifié.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
      return;
    }
    if (_needsQuote) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Demande de devis envoyée'),
          content: Text(
            'Ta demande de gâteau personnalisé a été enregistrée en mode démonstration.\n\n$_composition\n\nEstimation indicative : ${Formatters.price(_total)}. Notre pâtissier confirmera le prix final sous 24 h.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                context.go(AppRoutes.home);
              },
              child: const Text('Terminer'),
            ),
          ],
        ),
      );
      return;
    }

    final now = DateTime.now();
    final item = CartItem(
      id: 'ci_cake_${now.microsecondsSinceEpoch}',
      productId: 'p_cake_custom',
      productName: 'Gâteau personnalisé',
      imageAsset: AppImages.cake,
      unitBasePrice: _total,
      quantity: 1,
      createdAt: now,
      updatedAt: now,
      variantLabel: _size,
      note: _composition,
      allergens: const ['Gluten', 'Lait', 'Œuf'],
    );
    if (!await performCartAction(
      context,
      () => context.read<CartController>().addItem(item),
    )) {
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gâteau personnalisé ajouté au panier')),
    );
    context.go(AppRoutes.cart);
  }

  @override
  Widget build(BuildContext context) {
    if (!AppEnvironment.useDemoData) return const RealCakeCatalogPage();
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Cake Builder'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
      ),
      body: Column(
        children: [
          if (!AppEnvironment.useDemoData)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.m),
              child: Text(
                'Aperçu uniquement : ce configurateur ne transmet pas de commande ni de devis personnalisé. Les gâteaux du catalogue utilisent le parcours de commande standard.',
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              0,
              AppSpacing.m,
              AppSpacing.s,
            ),
            child: StepProgressBar(
              current: _step,
              total: _stepTitles.length,
              labels: _stepTitles,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                AppSpacing.s,
                AppSpacing.m,
                AppSpacing.xl,
              ),
              children: [
                if (_step == 0) ...[
                  _OptionGroup(
                    title: 'Taille',
                    options: _sizes,
                    selected: {_size},
                    onTap: (l) => setState(() => _size = l),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  _OptionGroup(
                    title: 'Forme',
                    options: _shapes,
                    selected: {_shape},
                    onTap: (l) => setState(() => _shape = l),
                  ),
                ] else if (_step == 1) ...[
                  _OptionGroup(
                    title: 'Parfum du biscuit',
                    options: _flavors,
                    selected: {_flavor},
                    onTap: (l) => setState(() => _flavor = l),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  _OptionGroup(
                    title: 'Crème',
                    options: _creams,
                    selected: {_cream},
                    onTap: (l) => setState(() => _cream = l),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  _OptionGroup(
                    title: 'Garnitures (optionnel)',
                    options: _fillings,
                    selected: _selectedFillings,
                    multiple: true,
                    onTap: (l) => setState(() {
                      if (!_selectedFillings.remove(l))
                        _selectedFillings.add(l);
                    }),
                  ),
                ] else if (_step == 2) ...[
                  Text('Couleur dominante', style: t.titleMedium),
                  const SizedBox(height: AppSpacing.s),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: _colors.map((c) {
                      final selected = _color == c.label;
                      return GestureDetector(
                        onTap: () => setState(() => _color = c.label),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: c.color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.border,
                                  width: selected ? 3 : 1,
                                ),
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.white,
                                      size: 22,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 5),
                            SizedBox(
                              width: 62,
                              child: Text(
                                c.label,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.labelSmall,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  _OptionGroup(
                    title: 'Décorations',
                    options: _decorations,
                    selected: _selectedDecorations,
                    multiple: true,
                    onTap: (l) => setState(() {
                      if (!_selectedDecorations.remove(l))
                        _selectedDecorations.add(l);
                    }),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  TextField(
                    controller: _message,
                    maxLength: 40,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Message sur le gâteau (+1 000 FCFA)',
                      hintText: 'Joyeux anniversaire Awa !',
                      counterText: '',
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      FoodImage(asset: AppImages.cake, width: 76, height: 76),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Ton gâteau sur mesure', style: t.titleMedium),
                            Text(
                              'Préparé par notre pâtisserie',
                              style: t.bodySmall?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.l),
                  AppCard(
                    onTap: _pickDate,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.event_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Date et heure souhaitées',
                                style: t.titleSmall,
                              ),
                              Text(
                                _wantedDate == null
                                    ? 'Choisis une date (48 h minimum)'
                                    : Formatters.dateTime(_wantedDate!),
                                style: t.bodySmall?.copyWith(
                                  color: _wantedDate == null
                                      ? AppColors.danger
                                      : AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.secondaryText,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  TextField(
                    controller: _reference,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Lien d\'image de référence (optionnel)',
                      hintText: 'https://…',
                      prefixIcon: Icon(
                        Icons.image_outlined,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  TextField(
                    controller: _notes,
                    maxLines: 3,
                    maxLength: 200,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Précisions pour le pâtissier',
                      counterText: '',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  SwitchListTile(
                    value: _quoteMode,
                    activeThumbColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Demander un devis personnalisé',
                      style: t.titleSmall?.copyWith(fontSize: 14.5),
                    ),
                    subtitle: Text(
                      'Pour les créations complexes ou les grands volumes.',
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                    onChanged: (v) => setState(() => _quoteMode = v),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  AppCard(
                    color: AppColors.surfaceSoft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Récapitulatif', style: t.titleSmall),
                        const SizedBox(height: 6),
                        Text(
                          _composition,
                          style: t.bodySmall?.copyWith(height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  if (_needsQuote) ...[
                    const SizedBox(height: AppSpacing.m),
                    const AppNotice(
                      icon: Icons.request_quote_outlined,
                      title: 'Mode devis',
                      message: 'Cette création nécessite une validation du pâtissier. Le prix affiché est une estimation indicative.',
                    ),
                  ],
                  const SizedBox(height: AppSpacing.m),
                  const AppNotice(
                    tone: AppNoticeTone.warning,
                    icon: Icons.warning_amber_rounded,
                    message: 'Contient gluten, lait et œuf. Cuisine partagée : la présence de traces ne peut pas être exclue.',
                  ),
                  if (AppEnvironment.useDemoData) ...[
                    const SizedBox(height: AppSpacing.m),
                    const Center(
                      child: DemoDataBadge(
                        label: 'Tarification de démonstration',
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _needsQuote
                            ? 'Estimation indicative'
                            : AppEnvironment.useDemoData
                            ? 'Total simulé'
                            : 'Prix indicatif',
                        style: t.labelSmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      Text(
                        Formatters.price(_total),
                        style: t.titleLarge?.copyWith(fontSize: 21),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s + 4),
            Row(
              children: [
                if (_step > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _step--),
                      child: const Text('Retour'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s + 4),
                ],
                Expanded(
                  flex: 2,
                  child: _step < _stepTitles.length - 1
                      ? ElevatedButton(
                          onPressed: () => setState(() => _step++),
                          child: const Text('Continuer'),
                        )
                      : ElevatedButton(
                          onPressed: _canSubmit ? _submit : null,
                          child: Text(
                            !_canSubmit
                                ? 'Choisis une date valide'
                                : _needsQuote
                                ? 'Demander un devis'
                                : 'Ajouter au panier',
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionGroup extends StatelessWidget {
  const _OptionGroup({
    required this.title,
    required this.options,
    required this.selected,
    required this.onTap,
    this.multiple = false,
  });

  final String title;
  final List<CakeOption> options;
  final Set<String> selected;
  final ValueChanged<String> onTap;
  final bool multiple;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: t.titleMedium),
        const SizedBox(height: AppSpacing.s),
        ...options.map((o) {
          final isSelected = selected.contains(o.label);
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s),
            child: Material(
              color: isSelected ? AppColors.surfaceSoft : AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => onTap(o.label),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.border,
                      width: isSelected ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          o.label,
                          style: t.titleSmall?.copyWith(fontSize: 14.5),
                        ),
                      ),
                      Text(
                        Formatters.priceDelta(o.price),
                        style: t.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: o.price == 0
                              ? AppColors.secondaryText
                              : AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        multiple
                            ? (isSelected
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded)
                            : (isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked),
                        size: 22,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
