import 'dart:io';

/// Police Material du SDK Flutter qui exécute les tests, quelle que soit la machine.
String materialIconsPath() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (dir.parent.path != dir.path) {
    final font = File(
      '${dir.path}/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (font.existsSync()) return font.path;
    dir = dir.parent;
  }
  throw StateError('Police MaterialIcons introuvable dans le SDK Flutter.');
}
