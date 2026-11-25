import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Allergènes facultatifs (décision du 24/11/2026) : aucun écran client ne
/// parle de traces, de cuisine partagée ni ne promet une absence d'allergène.
void main() {
  test('aucun texte client sur les traces ou l’absence d’allergène', () {
    const forbidden = [
      'présence de traces',
      'cuisine partagée',
      'cuisine est partagée',
      'sans allergène',
      'ceux vérifiés par la cuisine',
    ];
    final hits = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final text = file.readAsStringSync().toLowerCase();
      for (final phrase in forbidden) {
        if (text.contains(phrase)) hits.add('${file.path} : $phrase');
      }
    }
    expect(hits, isEmpty);
  });
}
