import '../repositories/http_api_client.dart';
import '../repositories/http_repositories.dart';

/// Customer-facing text for a failed action. API exceptions already carry
/// French copy written for customers; anything else (programming errors,
/// plugin exceptions) is replaced by [fallback] so that class names and
/// diagnostics never reach the screen.
String userErrorMessage(
  Object error, {
  String fallback = 'Une erreur est survenue. Réessaie.',
}) => switch (error) {
  ApiException() => apiErrorMessage(error),
  CatalogApiException(:final message) => message,
  StateError(:final message) => message,
  _ => fallback,
};

/// Checkout refusals the server still words in English (commerce.service.ts,
/// order creation and the quote that follows it).
const _checkoutRefusals = {
  'Insufficient stock':
      'Un article de ton panier n’est plus disponible en quantité suffisante.',
  'Stock changed; retry checkout': 'Le stock vient de changer.',
  'Insufficient ingredient stock':
      'Un plat de ton panier ne peut plus être préparé pour le moment.',
  'Ingredient stock changed': 'Le stock vient de changer.',
  'Kitchen at capacity':
      'La cuisine est complète pour le moment. Réessaie dans quelques minutes.',
  'Kitchen unavailable': 'La cuisine est indisponible pour le moment.',
  'Kitchen or zone unavailable': 'La cuisine ou la zone de livraison n’est plus disponible pour le moment.',
  'Address zone is not served': 'Cette adresse n’est plus desservie.',
  'Product not found': 'Un article de ton panier n’est plus au catalogue.',
  'Product is not served by this kitchen':
      'Un article de ton panier n’est pas livrable à cette adresse.',
  'Scheduling requirements changed; request a new quote':
      'Les délais de préparation ont changé.',
  'Recipe changed; request a new quote':
      'La composition d’un plat de ton panier a changé.',
  'Recipe status unavailable':
      'Un plat de ton panier n’est plus disponible pour le moment.',
  'Recipe kitchen unavailable':
      'Un plat de ton panier n’est plus disponible pour le moment.',
  'Coupon no longer valid': 'Ton code promotionnel n’est plus valable.',
  'Coupon changed': 'Ton code promotionnel vient d’être modifié ou utilisé.',
  'Quote used or expired': 'Le devis avait expiré.',
  'Address not found': 'Cette adresse n’existe plus. Choisis-en une autre ou ajoute-la à nouveau.',
  'Coupon invalid or exhausted':
      'Ce code promotionnel n’est pas valable ou a atteint sa limite.',
  'Product unavailable':
      'Un article de ton panier n’est plus disponible pour le moment.',
  'Variant unavailable or belongs to another product':
      'Le format choisi n’est plus disponible. Choisis-en un autre.',
  'Modifier unavailable or unknown':
      'Une option choisie n’est plus disponible. Vérifie tes choix.',
  'Incompatible modifiers':
      'Deux options choisies ne vont pas ensemble. Vérifie tes choix.',
  'Invalid modifiers': 'Une option choisie a changé. Vérifie ta composition.',
  'Unknown modifier group':
      'Une option choisie a changé. Vérifie ta composition.',
  'Invalid removals':
      'Un ingrédient à retirer a changé. Vérifie ta composition.',
  'Unknown removal':
      'Un ingrédient à retirer a changé. Vérifie ta composition.',
  'Quote not found':
      'Devis introuvable. Recalcule-le dans le panier avant de payer.',
};

/// Server failures whose raw text is technical (often English) get stable
/// French copy; business refusals keep the server's customer message.
String apiErrorMessage(ApiException error) => switch (error.code) {
  'RATE_LIMITED' => 'Trop de tentatives. Patiente un instant puis réessaie.',
  'PROVIDER_UNAVAILABLE' =>
    'Service momentanément indisponible. Réessaie dans quelques minutes.',
  'INTERNAL_ERROR' => 'Une erreur est survenue. Réessaie dans un instant.',
  'PAYMENT_ATTEMPT_IN_PROGRESS' => 'Un paiement est déjà en cours sur cette commande. Valide-le sur ton téléphone ou patiente environ deux minutes, puis réessaie.',
  'PAYMENT_CONFIRMED' => 'Ton paiement vient d’être confirmé : ta commande est validée. Si tu veux quand même l’annuler, recommence ; ton remboursement sera alors traité par notre équipe.',
  'PAYMENT_UNCERTAIN' => 'L’opérateur n’a pas répondu à la demande de paiement. Pour éviter un double débit, cette commande ne peut plus être payée : elle sera annulée à son échéance. Si ton compte a été débité, notre équipe vérifie et te rembourse.',
  _ when (error.statusCode ?? 0) >= 500 =>
    'Service momentanément indisponible. Réessaie dans quelques minutes.',
  'SLOT_FULL' => 'Ce créneau vient d’être pris. Ton panier est conservé : choisis un autre horaire.',
  'QUOTE_EXPIRED' => 'Le devis avait expiré.',
  _
      when RegExp(r'^Payment method \S+ is not configured$')
          .hasMatch(error.message) =>
    'Ce moyen de paiement n’est pas disponible. Choisis-en un autre.',
  _ when error.message.startsWith('Requested time must allow') => 'Ce créneau est trop proche ou trop lointain pour la cuisine. Choisis une autre date ou une autre heure.',
  _ when error.message.startsWith('Selection count invalid') =>
    'Il manque un choix, ou il y en a trop. Vérifie ta composition.',
  _ => _checkoutRefusals[error.message] ?? error.message,
};
