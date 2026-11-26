# Release Android signée

Une release ne se compile plus sans `android/key.properties` (décision du 26/11 : une version signée avec la clé de debug ne peut jamais être mise à jour par une version correctement signée). Les builds debug ne sont pas concernés.

## 1. Créer la clé de publication (une seule fois, par le propriétaire)

```bash
keytool -genkeypair -v -keystore ~/miadounou-express-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

`keytool` demande les mots de passe : les choisir soi-même, ne les donner à personne, ne jamais les écrire dans le dépôt.

**Sauvegarder immédiatement** le fichier `.jks` et ses mots de passe à deux endroits distincts hors du dépôt (gestionnaire de mots de passe + support chiffré). Sans cette clé, plus aucune mise à jour de l'app n'est possible sur le Play Store (sauf réinitialisation de la clé d'importation auprès de Google, si la signature par Google Play est activée).

## 2. Déclarer la clé au build

Créer `express/android/key.properties` (ignoré par Git) :

```properties
storeFile=/home/<utilisateur>/miadounou-express-upload.jks
storePassword=<mot de passe du keystore>
keyAlias=upload
keyPassword=<mot de passe de la clé>
```

## 3. Compiler et vérifier

```bash
cd express && flutter build appbundle --release --dart-define-from-file=.env
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

L'empreinte affichée doit être celle de la clé créée à l'étape 1, pas « Android Debug ».

## 4. Play Console

Activer la signature des applications par Google Play et importer l'AAB : la clé ci-dessus devient la clé d'importation.
