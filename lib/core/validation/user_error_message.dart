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
  _ => error.message,
};
