# Gymmy

> **👉 New to this project (person or AI)? Read [`HANDOVER.md`](HANDOVER.md) first.**

Personal cross-platform (Flutter) gym tracker.

- **Get Lean** – the 12-week Get Lean program (4 waves × 3 weeks, 5 workouts/week) with guided workouts, set logging, rest timer per exercise, and main-lift progress charts.
- **Free log** – log any exercise, 60/75/90 s rest timer.
- **Weight** – daily morning weigh-in, interactive graph with 7-day trend and goal line.
- **Photos** – front/side/back check-ins with an upper-body guide and ghost overlay, per-pose timeline (swipe / flipbook), side-by-side compare.
- **Backup & restore** – one .zip with all data and photos.

All data stays on the device. Programs: Get Lean (12 weeks) and Ascension (16 weeks). Also: rest-over notifications, workout notes and feel rating.

> ⚠️ `assets/get_lean.json` is extracted from the purchased *Get Lean* guide by Barbell Brigade. Keep this repository **private**.

## Code
`lib/main.dart` app shell · `theme.dart` design tokens · `program.dart` / `program_page.dart` Get Lean · `workout_page.dart` free log · `rest_timer.dart` · `weight_page.dart` · `photos_page.dart`, `capture_page.dart`, `body_overlay.dart` progress photos · `photo_store*.dart` file / IndexedDB storage · `backup.dart`.

## Build
Flutter 3.50 (Material comes from the `material_ui` package).

- Android: `flutter build apk --release`
- Web: `flutter build web --release --no-web-resources-cdn` (host over https; see notes in the web build)
- iOS: open `ios/Runner.xcworkspace` in Xcode on a Mac, set your signing team, `flutter run --release`.

The release APK is signed with the debug key — fine for personal installs; create an upload key before publishing.
