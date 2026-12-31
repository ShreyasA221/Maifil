# Maifil

Private, offline Android player for a Carvaan song collection. Tap a station and it plays. See [CLAUDE.md](CLAUDE.md) for the full plan.

## Develop

```
flutter pub get
flutter analyze
flutter test
```

## Signing key (once)

Every build must use the same key, or Android refuses the update. Keep a backup of the file and password outside this repo: a lost key means uninstalling, which loses app data.

1. Create the key in the `android` folder:

   ```
   keytool -genkeypair -keystore maifil.jks -storetype PKCS12 -alias maifil -keyalg RSA -keysize 4096 -validity 20000 -dname "CN=Maifil"
   ```

2. Create `android/key.properties`. Git ignores both files.

   ```
   storeFile=maifil.jks
   storePassword=YOUR_PASSWORD
   keyAlias=maifil
   keyPassword=YOUR_PASSWORD
   ```

## Build

```
flutter build apk --release
```

The APK is `build/app/outputs/flutter-apk/app-release.apk`. Without `key.properties` it is unsigned and will not install.
