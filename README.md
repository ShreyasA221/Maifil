# Maifil

Private, offline Android music player that sorts songs by film, singer and music director. See [CLAUDE.md](CLAUDE.md) for the full plan.

## Develop

```
flutter pub get
flutter analyze
flutter test
```

`lib/core` is plain Dart (normaliser, tag cleaning, matcher) and must not import Flutter.

## Signing key (once)

Every build must use the same key, or Android refuses the update. Keep a backup of the file and password outside this repo: a lost key means uninstalling, which loses app data.

1. Create the key in Git Bash, in a folder outside this repo. Use letters and digits only for the password:

   ```
   keytool -genkeypair -keystore maifil.jks -storetype PKCS12 -alias maifil -keyalg RSA -keysize 4096 -validity 20000 -dname "CN=Maifil"
   base64 -w0 maifil.jks > maifil.txt
   ```

2. In GitHub, open Settings > Secrets and variables > Actions and add:
   - `KEYSTORE_BASE64`: the contents of `maifil.txt`
   - `KEYSTORE_PASSWORD`: the password

3. Delete `maifil.txt`.

Each push then builds an APK, listed under Artifacts on the workflow run.
