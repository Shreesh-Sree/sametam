# Flutter guest preview

Flutter 3.50.4 / Dart 3.14.4, Android wrapper and dependency lockfile checked in. From the repository root, follow the guest-preview command in README. The web build uses same-origin /api and locally bundled Anek and Tiro fonts. This sample is not the live app, and contains no photo, account, or recording controls.

```sh
flutter pub get --enforce-lockfile
flutter test
flutter build web --no-web-resources-cdn
```

For Android, a reachable HTTPS URL hosting the preview is needed for device use; configure `--dart-define=API_BASE=https://.../api` at build time. The default development URL `http://10.0.2.2:8080` is an Android emulator-only address, not a production endpoint. Android SDK/Java toolchain setup is separate. Do not deploy the local development server publicly. The preview is not an authentication or production rollout.

## Design

`lib/design/` holds the look: `tokens.dart` (colour, type, spacing, motion), `components.dart` (buttons, notices, language tiles), and `cover.dart` and `buta.dart` (the drawings). `lib/silk.dart` draws the cloth. These files hold no app rules and make no requests.

`test/covered_test.dart` looks for words that are covered, cut off or split in two on small, sideways and enlarged screens.

`test/look_test.dart` compares 68 pictures at 360, 390, 430 and 820 px with `test/looks`. They were made on Linux with Flutter 3.50.4.

```sh
flutter test test/look_test.dart                    # compare
flutter test test/look_test.dart --update-goldens   # accept a new look
flutter test -x look                                # everything else
```

`lib/reading_copy.dart` holds the reading buttons in ten languages. A line that is missing shows English, never Hindi, and `test/reading_copy_test.dart` checks that.

The interface wording and the reading buttons are drafts that no fluent speaker has checked.
