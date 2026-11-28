# Start here

**Read [`HANDOVER.md`](HANDOVER.md) first.** It covers the project, the rules that protect the user's data, build/release steps and the code map.

Non-negotiables (details in HANDOVER.md §2):
- Never change the signing key (`android/app/gymmy-signing.keystore`) or the application ID `app.gymmy.tracker`.
- Bump `version:` in `pubspec.yaml` for every build; build with `flutter build apk --release --split-per-abi` and ship the arm64 APK.
- Keep storage keys/JSON backward-compatible; keep the repo private.
- Material widgets come from `package:material_ui/material_ui.dart` (Flutter 3.50+).
