# Current owner decision — 2026-10-14
The owner explicitly requested a real Mapbox frontend/backend integration (replacing Google Maps).
Express already uses the shared NestJS Core API by default. USE_DEMO_DATA=true is
an explicit optional demo mode. The older demo-only/no-network constraints below
are historical and superseded by the root AGENTS.md and the current request.
Keep the existing Flutter navigation, repositories, Provider state and light theme.
Maps configuration and verification are documented in ../docs/api/MAPBOX.md.

# AGENTS — Working effectively in this codebase

## 1) Project overview and purpose
- MIADOUNOU EXPRESS is a front-end-only demo for a dark-kitchen and customizable meal delivery app.
- Target: Mobile-first (Android/iOS) with a functional Dreamflow web preview. No real backend.
- Data is deterministic and bundled locally (catalog, prices, zones, orders, support). Repositories are mocked and can be replaced later by real HTTP clients.
- UX highlights: modern light theme, 5-tab shell, configurable products (Food Builder), cart/checkout demo, order tracking demo, support tickets demo.

## 2) Architectural patterns and conventions
- Feature-first structure under lib/features with pages grouped by domain (home, catalog, cart, checkout, orders, account, startup, support, etc.).
- go_router for navigation with a ShellRoute for the 5-tab layout. Use AppRoutes constants and context.go/context.push/context.pop. Do not use Navigator.push/pop for app navigation (allowed only for local bottom sheets/dialogs where needed).
- State management: Provider + ChangeNotifier controllers in lib/core/state. Controllers orchestrate async flows, hold UI state, and notify listeners.
- Repository pattern: contracts in lib/core/repositories/repositories.dart, mock implementations in lib/core/repositories/mock_repositories.dart. Switches (MockFailureSwitches) simulate offline/errors.
- Domain models in lib/core/models are immutable with toJson/fromJson/copyWith where relevant; prices use integer FCFA.
- Design tokens + theming centralized in lib/theme.dart. Shared UI building blocks in lib/shared/widgets.

## 3) Important directories
- lib/theme.dart: Color tokens, spacing, radii, shadows, and ThemeData (always-light).
- lib/nav.dart: AppRoutes (string constants) and AppRouter (GoRouter+ShellRoute). Add new routes here.
- lib/core/models: Immutable domain models (catalog, cart, orders, user, addresses, tickets) with serialization helpers.
- lib/core/repositories: Repository interfaces and demo mock implementations (deterministic, no I/O).
- lib/core/data: Static demo data (DemoCatalog, AppImages registry of bundled assets).
- lib/core/state: ChangeNotifier controllers for catalog, cart, session, orders, support.
- lib/shared/widgets: Reusable UI components (brand, product cards, app state views, skeletons, etc.).
- lib/features/*: Screens grouped by functional area. New pages should live under an appropriate feature folder.
- assets/images: Bundled demo photos referenced through AppImages constants.

## 4) Code style guidelines and naming
- Imports: prefer absolute package imports (package:miadounou/...) rather than relative paths.
- Navigation: must use go_router via context.go/context.push/context.pop and AppRoutes constants. Never call Navigator for page navigation. Navigator.pop is acceptable for closing sheets/dialogs you opened locally.
- State: Keep business/UI state inside controllers (ChangeNotifier). Expose read-only getters to widgets and call notifyListeners() on change. Log errors with debugPrint().
- Theming: Never hard-code colors in pages/components. Use tokens from theme.dart (AppColors, AppSpacing, AppRadius, AppShadows) and current TextTheme (titleLarge/bodyMedium/labelSmall...).
- Icons: Use Material Icons with explicit color from the theme; ensure contrast against backgrounds.
- Flutter version conventions: Use modern Data-suffixed theme classes (e.g., CardThemeData) and Color.withValues instead of withOpacity.
- Widgets: Prefer small, focused public widget classes; avoid private builder functions returning widgets for complex UI.
- Text and currency: UI text is primarily French; format prices with Formatters.price (XOF/FCFA).

## 5) Common implementation patterns
- Add a new screen
  1) Create a StatelessWidget/StatefulWidget under an existing or new folder in lib/features/<domain>.
  2) Add a route path in AppRoutes and register it in AppRouter (lib/nav.dart). Use pageBuilder with CustomTransitionPage where appropriate for smooth fades.
  3) Navigate with context.go or context.push using AppRoutes and query/path params (see nav.dart examples).

- Use controllers and repos
  - Inject repositories and controllers in main.dart via MultiProvider. New controllers should accept repository interfaces from lib/core/repositories/repositories.dart.
  - Async flows: set a LoadState (idle/loading/ready/error), update error strings, and always notifyListeners() in finally.
  - Simulate failures by toggling MockFailureSwitches.offline/catalogFails in mock layer when you need to exercise error UI.

- Data and assets
  - New demo data: extend DemoCatalog (lib/core/data/demo_catalog.dart). Register new images in AppImages (lib/core/data/app_images.dart) and place files under assets/images/.
  - Always reference images via AppImages constants. FoodImage and errorBuilder patterns are already provided.

- UI building blocks
  - Prefer shared components: ProductListCard/ProductTile, CategoryBubble, SectionHeader, StickyActionBar, AppCard, AppStateMessage, SkeletonBox/CatalogSkeleton, DemoDataBadge, AppNotice, QuantityStepper.
  - Price and time formatting via core/utils/formatters.dart.

- Cart and checkout
  - For non-configurable products: QuickAddSheet.show(context, product) to add with variants/quantity/note.
  - For configurable products: route to '${AppRoutes.builder}/<productId>'.
  - CartController keeps items, coupon, quote, zone, slot, and payment label. Quote is recomputed via PricingRepository on each change.

## 6) Project-specific rules and constraints
- No backend connected by default. To integrate Firebase or Supabase later, use the Dreamflow Firebase/Supabase panel. Do not add CLI-based setup in this repo.
- OTP login is demo-only. The valid OTP is hardcoded ("000000") in MockAuthRepository; never depend on it for real security.
- Currency is FCFA (XOF) integers; all price math uses ints and formatting helpers.
- Always-light UI: darkTheme == lightTheme; design must preserve contrast on light backgrounds.
- Navigation contract: use AppRoutes constants + go_router only; do not invent new URL patterns without updating nav.dart.
- Error/Offline simulation via MockFailureSwitches; do not call real network.
- Quantity limits and builder rules exist in UI logic (e.g., QuantityStepper clamps to [1..20], ModifierGroup min/max rules). Respect them when extending flows.
- Do not invent backend endpoints; repository contracts are the API boundary. Replace mock implementations with real ones later but keep the contracts stable.

---
If you keep to these patterns—routes in nav.dart, state in controllers, data in DemoCatalog/AppImages, theme tokens only, and go_router navigation—the app will remain consistent and easy to extend or swap to a real backend later without touching the feature UIs.