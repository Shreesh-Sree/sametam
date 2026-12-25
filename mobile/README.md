# Flutter guest preview

Flutter 3.50.4 / Dart 3.14.4, Android wrapper and dependency lockfile checked in. From the repository root, follow the guest-preview command in README. The web build uses same-origin /api and locally bundled Noto fonts. This sample is not the live app, and contains no photo, account, or recording controls.

```sh
flutter pub get --enforce-lockfile
flutter test
flutter build web --no-web-resources-cdn
```

For Android, a reachable HTTPS URL hosting the preview is needed for device use; configure `--dart-define=API_BASE=https://.../api` at build time. The default development URL `http://10.0.2.2:8080` is an Android emulator-only address, not a production endpoint. Android SDK/Java toolchain setup is separate. Do not deploy the local development server publicly. The preview is not an authentication or production rollout.
