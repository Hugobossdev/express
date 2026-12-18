/// Dial codes of the countries served, shared by every phone input.
const kSupportedDialCodes = ['+225', '+228', '+229', '+233'];

/// User-facing constraints mirror the API; the server still validates every input.
abstract final class FormValidators {
  static String? text(
    String? input, {
    required String label,
    int min = 1,
    required int max,
    bool multiline = false,
  }) {
    final value = (input ?? '').trim();
    if (value.length < min) return '$label : $min caractères minimum.';
    if (value.length > max) return '$label : $max caractères maximum.';
    final controls = multiline
        ? RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f]')
        : RegExp(r'[\x00-\x1f\x7f-\x9f]');
    if (controls.hasMatch(value)) {
      return '$label contient un caractère invalide.';
    }
    return null;
  }

  static String? email(String? input) {
    final value = (input ?? '').trim();
    final parts = value.split('@');
    if (value.length > 254 ||
        parts.length != 2 ||
        parts.first.length > 64 ||
        !RegExp(
          r'^[^@\s\x00-\x1f\x7f]+@[^@\s\x00-\x1f\x7f]+\.[^@\s\x00-\x1f\x7f]+$',
        ).hasMatch(value)) {
      return 'Indique une adresse e-mail valide (254 caractères maximum).';
    }
    return null;
  }

  static String? phone(String? input, String dialCode) {
    final value = (input ?? '').trim();
    if (!RegExp(r'^\d{8,12}$').hasMatch(value) ||
        !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch('$dialCode$value')) {
      return 'Indique un numéro valide avec son indicatif.';
    }
    return null;
  }
}
