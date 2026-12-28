import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

// firebase_core_web injecte un script en ligne par service ; la CSP de
// web/_headers ne les laisse passer que par leur empreinte. Sans elle, les
// notifications push s'arrêtent sur le web sans autre signe.
void main() {
  test('la CSP web autorise les scripts en ligne de FlutterFire', () {
    final packages =
        jsonDecode(
              File('.dart_tool/package_config.json').readAsStringSync(),
            )['packages']
            as List;
    final root = packages.firstWhere(
      (package) => package['name'] == 'firebase_core_web',
    )['rootUri'];
    final source = File.fromUri(
      Uri.parse('$root/lib/src/firebase_core_web.dart'),
    );
    final version = RegExp(r"supportedFirebaseJsSdkVersion = '([^']+)'")
        .firstMatch(
          File('${source.parent.path}/firebase_sdk_version.dart')
              .readAsStringSync(),
        )![1];
    // Une chaîne Dart à triple guillemet perd son premier saut de ligne.
    final templates = RegExp(r"'''\n?([\s\S]*?)'''")
        .allMatches(source.readAsStringSync())
        .map((match) => match[1]!)
        .where((template) => template.contains('ff_trigger'));
    final expected = [
      for (final (name, service) in [
        ('firebase_core', 'app'),
        ('firebase_messaging', 'messaging'),
      ])
        for (final template in templates)
          "'sha256-${base64.encode(sha256.convert(utf8.encode(template.replaceAll(r'$windowVar', name).replaceAll(r'$stringUrl', 'https://www.gstatic.com/firebasejs/$version/firebase-$service.js'))).bytes)}'",
    ];
    // Deux services, chacun avec et sans Trusted Types.
    expect(expected, hasLength(4));
    final headers = File('web/_headers').readAsStringSync();
    for (final hash in expected) {
      expect(
        headers,
        contains(hash),
        reason:
            'script-src de web/_headers doit contenir : ${expected.join(' ')}',
      );
    }
  });
}
