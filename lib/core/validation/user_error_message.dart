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
  _ when (error.statusCode ?? 0) >= 500 =>
    'Service momentanément indisponible. Réessaie dans quelques minutes.',
  _ => error.message,
};
