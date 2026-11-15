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
  ApiException(:final message) => message,
  CatalogApiException(:final message) => message,
  StateError(:final message) => message,
  _ => fallback,
};
