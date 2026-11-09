> Cible actuelle au 17 octobre 2026 : Admin est officiellement Flutter Web dans admin/. Les mentions antérieures de prototype/Next.js sont historiques ; voir [ADR 0002](decisions/0002-admin-flutter-web.md).

# Version Flutter commune

Mise à jour du 2026-10-14 : Express, Dely et le prototype Admin Flutter Web utilisent Flutter **3.47.7 stable**, Dart **3.13.5**.

Le SDK Windows commun est `C:\flutter`, accessible par `flutter` dans le PATH. Chaque projet contient un `.fvmrc` fixant Flutter 3.47.7 pour les environnements utilisant FVM. FVM reste facultatif et n'est pas installé par ce lot. Les trois `pubspec.yaml` exigent Dart ^3.13.5 et Flutter >=3.47.7 ; conserver leurs fichiers `pubspec.lock` dans le contrôle de version.

## Utilisation

Dans chacun des dossiers `express`, `dely`, `admin` :

```powershell
flutter --version
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build web --no-wasm-dry-run
```

Pour Express avec les variables Mapbox locales, utiliser `scripts/run-express.ps1 -Target web -Build`. Les jetons vides désactivent toujours la cartographie ; une mise à jour Flutter ne les configure pas.

Avec FVM déjà installé : `fvm install`, puis `fvm flutter pub get` dans le projet choisi. Le fichier `.fvmrc` sélectionne la même version dans les trois apps. Ne pas versionner le cache `.fvm/`.

## Maintenance

Le canal stable du SDK Windows suit `origin/stable` sur le dépôt officiel `https://github.com/flutter/flutter.git`. L'installation précédente 3.35.5 n'avait aucun upstream et son cache annonçait « unknown source » : le suivi a été rétabli et l'ancien fichier d'identité conservé dans `C:\flutter\bin\cache\flutter.version.pre-upgrade.json` avant régénération.

La mise à jour du SDK est distincte d'une montée majeure de tous les packages applicatifs : `pub get` conserve autant que possible les versions verrouillées, en adaptant les dépendances imposées par le SDK. Les éventuelles adaptations de code et les résultats effectifs figurent dans `PROJECT_STATE.md`.

Pour revenir sur un environnement isolé à l'ancien SDK, utiliser FVM avec 3.35.5 et restaurer les pubspec/lock correspondants depuis une sauvegarde ou Git ; les nouvelles contraintes empêchent volontairement de lancer silencieusement ce lot avec l'ancien Dart. Ne pas forcer la résolution des packages avec un SDK incompatible.

Les builds Android/iOS dépendent des outils natifs disponibles ; iOS nécessite macOS/Xcode. Le back-office de production reste la cible Next.js de l'architecture, distincte du prototype Flutter Web existant.

## Vérifications natives locales

Flutter Doctor confirme Flutter/Chrome/réseau. Android SDK 36.1.0 est détecté, mais certaines licences Android ne sont pas acceptées et deux adb sont présents (`Android/Sdk/platform-tools` et `C:\platform-tools`). L'acceptation des licences et le choix d'un adb unique restent à traiter avant validation native. Visual Studio/C++ n'est pas installé pour Windows Desktop ; ce n'est pas une cible demandée pour les trois apps. Aucun build Android/iOS ni test sur appareil n'est présenté comme exécuté.

Dely avait un `pubspec.lock` de 16 103 octets entièrement nuls. Il a été sauvegardé dans `.dart_tool/pubspec.lock.corrupt.pre-upgrade.bak` puis régénéré avec les contraintes applicatives existantes. Express et Admin ont conservé leurs packages applicatifs verrouillés, avec six dépendances SDK/test ajustées par pub get.
