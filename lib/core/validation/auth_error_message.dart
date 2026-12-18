import '../repositories/http_api_client.dart';

/// Keep provider responses and exception diagnostics out of the sign-in UI.
String authErrorMessage(Object error, {required String fallback}) {
  if (error is ApiException) {
    if (error.code == 'ACCOUNT_DELETION_PENDING') {
      return 'Ce compte est en cours de suppression : tu ne peux plus t’y connecter.';
    }
    if (error.statusCode == 429) {
      return 'Trop de demandes. Patiente quelques minutes avant de réessayer.';
    }
    if ((error.statusCode ?? 0) >= 500) {
      return 'La connexion est momentanément indisponible. Réessaie plus tard.';
    }
    // Exceptions raised by the client already carry user-facing French copy.
    if (error.statusCode == null) return error.message;
  }
  return fallback;
}
