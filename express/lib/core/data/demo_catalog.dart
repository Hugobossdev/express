import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/order_models.dart';
import 'app_images.dart';

/// Deterministic demo catalog. No backend: all data is static and reproducible.
/// At integration time the backend remains the sole authority on prices/stock.
class DemoCatalog {
  static final DateTime _seedDate = DateTime(2024, 1, 1);

  static const List<Category> categories = [
    Category(
        id: 'cat_bowls',
        name: 'Bols signature',
        imageAsset: AppImages.jollof,
        tagline: 'Riz, attiéké, sauces'),
    Category(
        id: 'cat_grill',
        name: 'Grillades',
        imageAsset: AppImages.skewers,
        tagline: 'Braisé minute'),
    Category(
        id: 'cat_burger',
        name: 'Burgers',
        imageAsset: AppImages.burger,
        tagline: 'Pain brioché'),
    Category(
        id: 'cat_pizza',
        name: 'Pizzas',
        imageAsset: AppImages.pizza,
        tagline: 'Pâte fraîche'),
    Category(
        id: 'cat_sides',
        name: 'Accompagnements',
        imageAsset: AppImages.fries,
        tagline: 'À partager'),
    Category(
        id: 'cat_drinks',
        name: 'Boissons',
        imageAsset: AppImages.juice,
        tagline: 'Pressées du jour'),
    Category(
        id: 'cat_cakes',
        name: 'Pâtisserie',
        imageAsset: AppImages.cake,
        tagline: 'Sur commande'),
  ];

  static const List<DeliveryZone> zones = [
    DeliveryZone(
        id: 'zone_cocody',
        name: 'Cocody',
        city: 'Abidjan',
        served: true,
        deliveryFee: 1000,
        etaMinutes: 35),
    DeliveryZone(
        id: 'zone_plateau',
        name: 'Plateau',
        city: 'Abidjan',
        served: true,
        deliveryFee: 800,
        etaMinutes: 28),
    DeliveryZone(
        id: 'zone_marcory',
        name: 'Marcory',
        city: 'Abidjan',
        served: true,
        deliveryFee: 1200,
        etaMinutes: 40),
    DeliveryZone(
        id: 'zone_yopougon',
        name: 'Yopougon',
        city: 'Abidjan',
        served: true,
        deliveryFee: 1500,
        etaMinutes: 50),
    DeliveryZone(
        id: 'zone_bingerville',
        name: 'Bingerville',
        city: 'Abidjan',
        served: false,
        deliveryFee: 0,
        etaMinutes: 0),
    DeliveryZone(
        id: 'zone_grandbassam',
        name: 'Grand-Bassam',
        city: 'Sud-Comoé',
        served: false,
        deliveryFee: 0,
        etaMinutes: 0),
  ];

  // ---------------------------------------------------------------- builders

  /// EX-14 configurable product #1 — Bol Miadounou (règles larges)
  static List<ModifierGroup> _bowlGroups() => const [
        ModifierGroup(
          id: 'grp_base',
          title: 'Choisis ta base',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 1,
          options: [
            ModifierOption(
                id: 'base_riz',
                label: 'Riz parfumé',
                priceDelta: 0,
                imageAsset: AppImages.jollof),
            ModifierOption(
                id: 'base_attieke',
                label: 'Attiéké',
                priceDelta: 0,
                imageAsset: AppImages.attieke),
            ModifierOption(
                id: 'base_frites',
                label: 'Frites maison',
                priceDelta: 500,
                imageAsset: AppImages.fries),
            ModifierOption(
              id: 'base_salade',
              label: 'Base salade (sans féculent)',
              priceDelta: 300,
              imageAsset: AppImages.salad,
              incompatibleWith: ['sauce_arachide'],
              note: 'Non compatible avec la sauce arachide',
            ),
          ],
        ),
        ModifierGroup(
          id: 'grp_protein',
          title: 'Choisis ta protéine',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 2,
          options: [
            ModifierOption(
                id: 'prot_poulet',
                label: 'Poulet braisé',
                priceDelta: 1500,
                imageAsset: AppImages.skewers),
            ModifierOption(
                id: 'prot_poisson',
                label: 'Poisson grillé',
                priceDelta: 2000,
                imageAsset: AppImages.fish,
                allergens: ['Poisson']),
            ModifierOption(
              id: 'prot_boeuf',
              label: 'Bœuf mijoté',
              priceDelta: 2200,
              imageAsset: AppImages.stew,
              available: false,
              note: 'Rupture de stock simulée',
            ),
            ModifierOption(
                id: 'prot_veggie',
                label: 'Légumes rôtis (végé)',
                priceDelta: 900,
                imageAsset: AppImages.salad),
          ],
        ),
        ModifierGroup(
          id: 'grp_veggies',
          title: 'Légumes et garnitures',
          subtitle: 'Jusqu\'à 4 choix',
          selection: ModifierSelection.multiple,
          min: 0,
          max: 4,
          step: 3,
          options: [
            ModifierOption(
                id: 'veg_tomate', label: 'Tomates fraîches', priceDelta: 200),
            ModifierOption(
                id: 'veg_oignon', label: 'Oignons confits', priceDelta: 200),
            ModifierOption(id: 'veg_avocat', label: 'Avocat', priceDelta: 700),
            ModifierOption(
                id: 'veg_chou', label: 'Chou croquant', priceDelta: 200),
            ModifierOption(
                id: 'veg_banane',
                label: 'Alloco (banane plantain)',
                priceDelta: 800),
          ],
        ),
        ModifierGroup(
          id: 'grp_sauce',
          title: 'Sauces',
          subtitle: 'Obligatoire · 1 à 2 choix',
          selection: ModifierSelection.multiple,
          min: 1,
          max: 2,
          step: 3,
          options: [
            ModifierOption(
                id: 'sauce_tomate',
                label: 'Sauce tomate maison',
                priceDelta: 0),
            ModifierOption(
              id: 'sauce_arachide',
              label: 'Sauce arachide',
              priceDelta: 500,
              allergens: ['Arachides'],
              incompatibleWith: ['base_salade'],
              note: 'Non compatible avec la base salade',
            ),
            ModifierOption(
                id: 'sauce_piment', label: 'Piment vert', priceDelta: 0),
            ModifierOption(
                id: 'sauce_yassa',
                label: 'Sauce yassa citron',
                priceDelta: 600,
                allergens: ['Moutarde']),
          ],
        ),
        ModifierGroup(
          id: 'grp_extra',
          title: 'Suppléments',
          subtitle: 'Optionnel',
          selection: ModifierSelection.multiple,
          min: 0,
          max: 3,
          step: 3,
          options: [
            ModifierOption(
                id: 'ex_oeuf',
                label: 'Œuf dur',
                priceDelta: 400,
                allergens: ['Œuf']),
            ModifierOption(
                id: 'ex_fromage',
                label: 'Fromage fondu',
                priceDelta: 700,
                allergens: ['Lait']),
            ModifierOption(
                id: 'ex_portion',
                label: 'Double portion de base',
                priceDelta: 1000),
          ],
        ),
      ];

  /// Configurable product #2 — Burger (règles strictes, 1 sauce obligatoire)
  static List<ModifierGroup> _burgerGroups() => const [
        ModifierGroup(
          id: 'grp_bun',
          title: 'Choisis ton pain',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 1,
          options: [
            ModifierOption(
                id: 'bun_brioche',
                label: 'Pain brioché',
                priceDelta: 0,
                allergens: ['Gluten', 'Œuf']),
            ModifierOption(
                id: 'bun_complet',
                label: 'Pain complet',
                priceDelta: 300,
                allergens: ['Gluten']),
            ModifierOption(
              id: 'bun_sans',
              label: 'Sans pain (bowl)',
              priceDelta: 0,
              incompatibleWith: ['ex_bacon'],
              note: 'Format bowl : bacon indisponible',
            ),
          ],
        ),
        ModifierGroup(
          id: 'grp_steak',
          title: 'Protéine',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 2,
          options: [
            ModifierOption(
                id: 'steak_boeuf', label: 'Steak de bœuf 150g', priceDelta: 0),
            ModifierOption(
                id: 'steak_double', label: 'Double steak', priceDelta: 2000),
            ModifierOption(
                id: 'steak_poulet',
                label: 'Poulet pané',
                priceDelta: 500,
                allergens: ['Gluten']),
            ModifierOption(
                id: 'steak_veggie',
                label: 'Galette végétale',
                priceDelta: 300,
                allergens: ['Soja']),
          ],
        ),
        ModifierGroup(
          id: 'grp_topping',
          title: 'Garnitures',
          subtitle: 'Jusqu\'à 5 choix',
          selection: ModifierSelection.multiple,
          min: 0,
          max: 5,
          step: 3,
          options: [
            ModifierOption(
                id: 'top_cheddar',
                label: 'Cheddar',
                priceDelta: 500,
                allergens: ['Lait']),
            ModifierOption(id: 'top_salade', label: 'Salade', priceDelta: 0),
            ModifierOption(id: 'top_tomate', label: 'Tomate', priceDelta: 0),
            ModifierOption(
                id: 'top_oignon', label: 'Oignons grillés', priceDelta: 200),
            ModifierOption(
                id: 'top_cornichon', label: 'Cornichons', priceDelta: 200),
            ModifierOption(
                id: 'ex_bacon',
                label: 'Bacon de bœuf',
                priceDelta: 900,
                incompatibleWith: ['bun_sans']),
          ],
        ),
        ModifierGroup(
          id: 'grp_bsauce',
          title: 'Sauce',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 3,
          options: [
            ModifierOption(
                id: 'bs_maison',
                label: 'Sauce maison',
                priceDelta: 0,
                allergens: ['Œuf', 'Moutarde']),
            ModifierOption(id: 'bs_bbq', label: 'BBQ fumée', priceDelta: 200),
            ModifierOption(
                id: 'bs_piment', label: 'Piment doux', priceDelta: 200),
            ModifierOption(
                id: 'bs_truffe',
                label: 'Crème truffée',
                priceDelta: 1200,
                available: false,
                note: 'Rupture de stock simulée'),
          ],
        ),
      ];

  /// Configurable product #3 — Pizza (2 étapes, min 2 garnitures)
  static List<ModifierGroup> _pizzaGroups() => const [
        ModifierGroup(
          id: 'grp_size',
          title: 'Taille de la pizza',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 1,
          options: [
            ModifierOption(
                id: 'size_27', label: '27 cm · 1 personne', priceDelta: 0),
            ModifierOption(
                id: 'size_33', label: '33 cm · 2 personnes', priceDelta: 2500),
            ModifierOption(
                id: 'size_40', label: '40 cm · à partager', priceDelta: 4500),
          ],
        ),
        ModifierGroup(
          id: 'grp_cheese',
          title: 'Base fromagère',
          subtitle: 'Obligatoire · 1 choix',
          selection: ModifierSelection.single,
          min: 1,
          max: 1,
          step: 2,
          options: [
            ModifierOption(
                id: 'ch_mozza',
                label: 'Mozzarella',
                priceDelta: 0,
                allergens: ['Lait']),
            ModifierOption(
                id: 'ch_chevre',
                label: 'Chèvre',
                priceDelta: 800,
                allergens: ['Lait']),
            ModifierOption(
              id: 'ch_sans',
              label: 'Sans fromage',
              priceDelta: 0,
              incompatibleWith: ['pz_4fromages'],
              note: 'Incompatible avec la garniture 4 fromages',
            ),
          ],
        ),
        ModifierGroup(
          id: 'grp_pztop',
          title: 'Garnitures',
          subtitle: 'Obligatoire · 2 à 5 choix',
          selection: ModifierSelection.multiple,
          min: 2,
          max: 5,
          step: 3,
          options: [
            ModifierOption(
                id: 'pz_poulet', label: 'Poulet mariné', priceDelta: 900),
            ModifierOption(
                id: 'pz_thon',
                label: 'Thon',
                priceDelta: 900,
                allergens: ['Poisson']),
            ModifierOption(
                id: 'pz_champignon', label: 'Champignons', priceDelta: 500),
            ModifierOption(
                id: 'pz_poivron', label: 'Poivrons', priceDelta: 400),
            ModifierOption(
                id: 'pz_olive', label: 'Olives noires', priceDelta: 400),
            ModifierOption(
                id: 'pz_4fromages',
                label: 'Mélange 4 fromages',
                priceDelta: 1200,
                allergens: ['Lait'],
                incompatibleWith: ['ch_sans']),
            ModifierOption(
                id: 'pz_ananas',
                label: 'Ananas',
                priceDelta: 400,
                available: false,
                note: 'Rupture de stock simulée'),
          ],
        ),
      ];

  static List<Product> products() {
    final d = _seedDate;
    return [
      Product(
        id: 'p_bowl_signature',
        name: 'Bol Miadounou',
        shortDescription: 'Compose ton bol du jour',
        description:
            'Le bol signature de la dark kitchen MIADOUNOU EXPRESS. Choisis ta base, ta protéine, tes légumes et tes sauces. Préparé à la commande dans notre cuisine.',
        categoryId: 'cat_bowls',
        basePrice: 3500,
        imageAsset: AppImages.jollof,
        configurable: true,
        badge: ProductBadge.populaire,
        prepMinutes: 22,
        allergens: ['Peut contenir des traces d\'arachides et de gluten'],
        modifierGroups: _bowlGroups(),
        tags: ['composable', 'populaire'],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_burger_express',
        name: 'Burger Express',
        shortDescription: 'Pain brioché, steak 150g',
        description:
            'Notre burger signature monté à la commande. Pain brioché moelleux, steak snacké, sauce maison.',
        categoryId: 'cat_burger',
        basePrice: 4200,
        imageAsset: AppImages.burger,
        configurable: true,
        badge: ProductBadge.bestSeller,
        prepMinutes: 18,
        allergens: ['Gluten', 'Lait', 'Œuf'],
        modifierGroups: _burgerGroups(),
        tags: ['composable', 'best-seller'],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_pizza_atelier',
        name: 'Pizza Atelier',
        shortDescription: 'Pâte fraîche 48h',
        description:
            'Pizza à composer sur pâte maturée 48 heures, cuite au four à sole. Choisis ta taille, ta base fromagère et tes garnitures.',
        categoryId: 'cat_pizza',
        basePrice: 5500,
        imageAsset: AppImages.pizza,
        configurable: true,
        badge: ProductBadge.nouveau,
        prepMinutes: 25,
        allergens: ['Gluten', 'Lait'],
        modifierGroups: _pizzaGroups(),
        tags: ['composable', 'nouveau'],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_poisson_braise',
        name: 'Poisson braisé entier',
        shortDescription: 'Attiéké et piment vert',
        description:
            'Poisson entier braisé au feu de bois, servi avec attiéké frais, oignons et piment vert.',
        categoryId: 'cat_grill',
        basePrice: 6500,
        imageAsset: AppImages.fish,
        badge: ProductBadge.bestSeller,
        prepMinutes: 30,
        allergens: ['Poisson'],
        variants: const [
          ProductVariant(
              id: 'v_fish_small', label: 'Portion simple', priceDelta: 0),
          ProductVariant(
              id: 'v_fish_large', label: 'Grande portion', priceDelta: 2000),
          ProductVariant(
              id: 'v_fish_family',
              label: 'Format famille',
              priceDelta: 5000,
              available: false),
        ],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_brochettes',
        name: 'Brochettes de poulet',
        shortDescription: 'Marinade citron-gingembre',
        description:
            'Trois brochettes de poulet marinées, grillées minute, servies avec une sauce au choix.',
        categoryId: 'cat_grill',
        basePrice: 3000,
        imageAsset: AppImages.skewers,
        badge: ProductBadge.populaire,
        prepMinutes: 16,
        variants: const [
          ProductVariant(id: 'v_br_3', label: '3 brochettes', priceDelta: 0),
          ProductVariant(id: 'v_br_6', label: '6 brochettes', priceDelta: 2500),
        ],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_attieke_poisson',
        name: 'Attiéké garba',
        shortDescription: 'Semoule de manioc, thon',
        description:
            'Attiéké frais, thon frit, tomates et oignons. Le classique du midi.',
        categoryId: 'cat_bowls',
        basePrice: 2500,
        imageAsset: AppImages.attieke,
        prepMinutes: 14,
        allergens: ['Poisson'],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_sauce_arachide',
        name: 'Sauce arachide & riz',
        shortDescription: 'Mijotée 4 heures',
        description:
            'Sauce arachide traditionnelle mijotée longuement, servie avec du riz parfumé.',
        categoryId: 'cat_bowls',
        basePrice: 3200,
        imageAsset: AppImages.stew,
        prepMinutes: 20,
        allergens: ['Arachides'],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_salade_fraiche',
        name: 'Salade fraîcheur',
        shortDescription: 'Avocat, crudités, graines',
        description:
            'Bol de crudités de saison, avocat, graines torréfiées et vinaigrette citron.',
        categoryId: 'cat_bowls',
        basePrice: 2800,
        imageAsset: AppImages.salad,
        badge: ProductBadge.nouveau,
        prepMinutes: 10,
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_alloco',
        name: 'Alloco maison',
        shortDescription: 'Banane plantain frite',
        description: 'Banane plantain mûre frite, servie avec sauce piment.',
        categoryId: 'cat_sides',
        basePrice: 1200,
        imageAsset: AppImages.plantain,
        prepMinutes: 10,
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_frites',
        name: 'Frites maison',
        shortDescription: 'Coupées à la main',
        description:
            'Pommes de terre fraîches coupées à la main, double cuisson.',
        categoryId: 'cat_sides',
        basePrice: 1500,
        imageAsset: AppImages.fries,
        prepMinutes: 9,
        variants: const [
          ProductVariant(
              id: 'v_fr_s', label: 'Portion individuelle', priceDelta: 0),
          ProductVariant(
              id: 'v_fr_l', label: 'Grande portion', priceDelta: 800),
        ],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_jus_orange',
        name: 'Jus d\'orange pressé',
        shortDescription: 'Pressé à la commande',
        description: 'Oranges pressées minute, sans sucre ajouté. 50 cl.',
        categoryId: 'cat_drinks',
        basePrice: 1000,
        imageAsset: AppImages.juice,
        prepMinutes: 5,
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_gateau_choco',
        name: 'Gâteau chocolat',
        shortDescription: 'Part généreuse',
        description:
            'Gâteau au chocolat intense, ganache maison. Disponible aussi en format entier sur commande.',
        categoryId: 'cat_cakes',
        basePrice: 2000,
        imageAsset: AppImages.cake,
        prepMinutes: 5,
        available: false,
        allergens: ['Gluten', 'Lait', 'Œuf'],
        createdAt: d,
        updatedAt: d,
      ),
      Product(
        id: 'p_plateau_partage',
        name: 'Plateau à partager',
        shortDescription: 'Pour 4 personnes',
        description:
            'Assortiment de grillades, alloco, attiéké et sauces. Idéal pour 4 personnes.',
        categoryId: 'cat_grill',
        basePrice: 14500,
        imageAsset: AppImages.spread,
        badge: ProductBadge.promo,
        prepMinutes: 40,
        createdAt: d,
        updatedAt: d,
      ),
    ];
  }

  static const List<Coupon> coupons = [
    Coupon(code: 'MIA10', label: 'Remise démo 1 000 FCFA', discount: 1000),
    Coupon(
        code: 'LIVRAISON0',
        label: 'Livraison offerte (démo)',
        freeDelivery: true),
  ];
}
