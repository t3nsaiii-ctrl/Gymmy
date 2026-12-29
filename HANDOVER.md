# HANDOVER: read this first

> For any AI assistant (Gemini, Claude, Copilot…) or developer picking up **Gymmy**.
> Read this whole file before changing anything. Last updated: 28 Nov 2026, app version **2.2.0 (versionCode 2015)**.

---

## 1. What Gymmy is

A personal, cross-platform **Flutter** gym tracker built for one user on an Android phone. All data stays on the device: no accounts, no server.

| Tab | What it does |
|---|---|
| **Program** | Guided training programs with set logging. Two built in: **Get Lean** (12 weeks, 5 days/week) and **Ascension** (16 weeks in 4 phases, 4 days/week). Switch via the title dropdown. Each program keeps its own progress. |
| **Free log** | Log any exercise by date; 60/75/90 s rest timer. |
| **Weight** | Daily morning weigh-in, interactive graph (daily dots + 7-day trend + goal line, 1M/3M/All), history. |
| **Photos** | Front/side/back progress check-ins with an upper-body guide overlay and "ghost" of the last photo; per-pose timeline (swipe/slider/flipbook); side-by-side compare. |

Also: rest timer (bar pinned under the workout header; phone notification if the app is in the background), workout notes + "How did it feel?" 1–6 emoji rating, backup/restore to a single `.zip`, **last session's weights pre-filled** (grey hints, filled on tick); within a workout, whatever you enter in a set **carries to the later sets** of that exercise (reps only when the target matches; sets you typed yourself are never overwritten; tracked in-memory in `ProgramStore.autoFilled`) with a "+2.5 kg" progression nudge when every set hit the top of its rep range, a **"This week" summary** card (Mon–Sun strip with each day's feel emoji or a tick, today ringed red; workouts, weight vs last week, week streak), a **morning weigh-in reminder** (bell on the Weight tab), and a **progress-photo reminder** the morning after finishing a wave/phase.

## 2. Critical rules (breaking these hurts the user)

1. **Never change the Android signing key or the application ID.**
   - Builds are signed with `android/app/gymmy-signing.keystore` (configured in `android/app/build.gradle.kts`, password `android`, alias `androiddebugkey`). It is committed on purpose so builds stay update-compatible. The repo is public (the owner's choice), so treat this key as public: fine for sideloading, **never use it for a Play Store release**. SHA-256: `5a964bdf98c821faa394b602f30f9bb72ae363e3356c70c661c8fbba1143ff03`.
   - Application ID `app.gymmy.tracker` must stay (the *display name* is "Gymmy"). It replaced an earlier ID in v2.0.0, which required one reinstall + backup restore.
   - A different key or ID means Android refuses the update, and the user has to uninstall, **losing all data** unless they restore a backup.
2. **Always bump `version:` in `pubspec.yaml`** (e.g. `2.0.0+11` → `2.0.1+12`) for every build you give the user.
3. **Always build with `--split-per-abi` and ship the arm64 APK.** Split builds get versionCode = 2000 + build number (arm64), e.g. 2011. A universal (non-split) build would get a *lower* versionCode (e.g. 9) and fail to install over the current app.
4. **Respect the program content.** `assets/get_lean.json` is extracted from a purchased guide (Barbell Brigade "Get Lean") and Ascension is the user's personal training plan. The owner made the repo public deliberately (Nov 2026). Don't spread this content further (e.g. app stores, other repos) without asking.
5. **Never lose user data.** Storage keys/JSON shapes (section 5) must stay backward-compatible. Add fields as optional, and don't rename keys.
6. **Keep the UI clean.** The user likes the current minimal "plates & chalk" look. Ask before adding visual clutter.
7. **No personal details in the repo.** Don't add the owner's name, location or other personal info to code, docs or commit metadata (commits are authored as "Gymmy").

## 3. How to build and release

**Toolchain used:** Flutter **3.50.1** (Dart 3.14), Android SDK platforms 35/36/37, build-tools 35.0.0, JDK 21.
- Material widgets come from the **`material_ui`** package (Flutter ≥3.50 split it out): `import 'package:material_ui/material_ui.dart';`, not `package:flutter/material.dart`.
- `compileSdk = 37` is required by `flutter_local_notifications` 23.
- Core library desugaring is enabled (also required by notifications).

```bash
flutter pub get
flutter analyze                       # must show no errors/warnings
flutter build apk --release --split-per-abi
# ship: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Verify before shipping (this has gone wrong before):
```bash
aapt dump badging build/app/outputs/flutter-apk/app-arm64-v8a-release.apk | grep ^package   # check versionName/versionCode
apksigner verify --print-certs <apk> | grep SHA-256                                          # must match the key above
```

**Distribution:** the APK lives on the **`downloads`** branch (orphan branch, only `Gymmy.apk` + `README.md`). The user's permanent link is
`https://github.com/t3nsaiii-ctrl/Gymmy/raw/downloads/Gymmy.apk` (public repo, so no sign-in needed).
To release: commit code to `main`, then replace `Gymmy.apk` on `downloads`, update its README version line, and push. GitHub Releases were not available to the previous assistant's session, but you can use them if you have access.

**Icons:** `dart run flutter_launcher_icons` (config at the bottom of `pubspec.yaml`, sources in `assets/icon/`).
**Launch screen:** `dart run flutter_native_splash:create` (config in `pubspec.yaml`).

**Web:** builds and works (`flutter build web --release --no-web-resources-cdn`, then set `<base href="./">` in `build/web/index.html`). It must be hosted over https (e.g. Netlify Drop) for the camera to work. **Parked** by the user for now.
**iOS:** ready to build but **never built yet** (needs a Mac, or Codemagic in the cloud). See **[`IOS_SETUP.md`](IOS_SETUP.md)**. Done: bundle ID `app.gymmy.tracker`, icons/launch screen, camera strings, iOS 15 minimum, notification delegate in `AppDelegate.swift`, `ITSAppUsesNonExemptEncryption=false`, iPad-safe share sheet, Swift Package Manager plugins (no CocoaPods). `codemagic.yaml` has `ios-check` (free unsigned compile) and `ios-testflight` (signed upload; needs an Apple Developer account, an App Store Connect app record and an API key named `Gymmy ASC key` in Codemagic). The first build will probably need small fixes.

## 4. Code map (`lib/`)

| File | Purpose |
|---|---|
| `main.dart` | App start, theme, 4-tab shell, loads stores, inits notifications, phone-width layout on wide screens. |
| `theme.dart` | Design tokens `C` (colours), fonts, `buildTheme()`, `numeral()` text style, `SectionTitle`, `PlateDot`. |
| `program.dart` | Program model: `ProgramMeta` (per-program settings) + `programs` list, `ProgDay/ProgGroup/ProgExercise`, logs (`DayLog`, `SetLog`), `ProgramStore` (one program), `Programs` (all + active). Rest/sets/reps parsing. |
| `program_page.dart` | Program home (hero, wave/phase bar, next workout, `_TodayShortcuts` weigh-in/photos row, `_WeekSummary`, main-lift charts, schedule grid, program switcher, guide sheet) and the workout screen (`ProgramDayPage`, rest bar `_MiniTimer`, exercise cards, set rows, round markers). |
| `rest_timer.dart` | `RestTimer` (wall-clock based, wakelock, finish alert, app-lifecycle → notification) and the Free-log `RestTimerCard`. |
| `notifications.dart` | `RestNotifier`: all system notifications. IDs: `1001` rest over, `2000–2006` next 7 morning weigh-ins (re-synced on app open/resume, weight logged, setting change; today skipped once logged), `3001` photo check-in (cancelled when a photo is saved). Channels `rest_timer`, `reminders`. |
| `swap_sheet.dart` | Swap-exercise sheet and suggested alternatives by movement (`swapSuggestions`). Swaps live in `ProgramStore`: per-workout in `DayLog.swaps` (JSON `w`, key `"g.e"`), rest-of-program as `SwapRule`s in pref `<logsKey>_swaps`. Always use `prog.exerciseAt()/nameAt()` for the exercise actually done (history, pre-fill and lift charts follow it). The sheet's "Add superset" tab adds a partner instead: per-workout in `DayLog.pairs` (JSON `p`), rest-of-program as `SwapRule`s in pref `<logsKey>_pairs`; partner sets live under key `"g.e.p"` (`partnerAt`, `partnerSetsFor`, `addPartner`, `removePartner`). `previous()`/`topWeightByWeek()` include partners via `_slots()`. Program supersets/circuits (`ProgramStore.isSupersetGroup`) and added ones render as one `_SupersetCard`: one tick per round marks that set done for every exercise and starts the last exercise's rest. |
| `feel_notes.dart` | `FeelAndNotes` widget: 1–6 emoji scale + notes box; `feelScale`, `feelEmoji()`. |
| `workout_page.dart` | Free log screen + add-exercise / log-set dialogs. |
| `weight_page.dart` | Weight screen + interactive `WeightChart` (custom painter, scrubbing). |
| `store.dart` | `AppStore`: free-log workouts, weights, goal, rest default, free-log day notes, photo cache/index, backup timestamp. |
| `photos_page.dart` | Check-in list, `PoseImage`, `PoseTimelinePage`, `ComparePage`. |
| `capture_page.dart` | Camera flow (front→side→back), self-timer, ghost overlay, retake. |
| `body_overlay.dart` | Upper-body guide silhouette painter (side pose has arms stretched forward). |
| `photo_store*.dart` | Photo storage abstraction: files on Android/iOS (`_io`), IndexedDB on web (`_web`), chosen by conditional import. |
| `backup.dart` | Build/restore backup `.zip` (`data.json` with all prefs + `photos/<id>/<pose>.jpg`) and the backup sheet. |

`assets/`: `get_lean.json`, `ascension.json` (program data), `fonts/` (Barlow, Barlow Condensed: TTF converted from fontsource), `icon/` (icon.png, foreground.png, mark.png, splash.png + SVG sources).
`tools/`: Python scripts used to extract program data from the PDFs and to draw icons (paths inside are from the original sandbox; adjust before reuse).

## 5. Data and storage (backward compatibility matters)

**SharedPreferences keys:** `workouts` (free log, JSON map date→exercises), `weights` (date→kg), `goalWeight`, `restSeconds`, `dayNotes` (free-log date→{n: note, f: feel}), `weighReminderOn`, `weighReminderMinutes` (minutes after midnight, default 450), `activeProgram`, `lastBackup`, plus per program a log key (`getlean_logs`, `ascension_logs`) and a swap-rules key (`getlean_logs_swaps`, `ascension_logs_swaps`: list of `{from, to, start, end?}` day indexes) (map `"week-day"`→`DayLog` JSON: `c` completed date, `s` sets `{"g.e": [[kg, reps, done], …]}`, `n` note, `f` feel 1–6, `w` per-workout swaps `{"g.e": name}`).
**Photos:** `<app documents>/progress_photos/<yyyy-MM-dd_HHmmss>/<front|side|back>.jpg` (IndexedDB `gym_tracker_photos` on web). Check-in IDs are parsed with a regex: `intl`'s `DateFormat.parse` can't parse `HHmmss`. This caused a real bug, now fixed.
**Backup:** `restoreBackup()` clears the known keys, then writes every pref from the backup. If you add a new pref key, add it to that list in `backup.dart`. The backup `app` id is `gym_tracker_backup`; keep it so old backups restore.

## 6. Adding or editing a program

1. Create `assets/<id>.json` in the same shape as `ascension.json`: `{"title", "weeks": [[{"week","day","name","groups":[{"name","note","exercises":[{"name","notes","wuSets","wuReps","sets","reps","rpe","tempo","rest"}]}]}]]}`. Expand every week (don't use templates), so each week's day has its own log.
2. Register it in `pubspec.yaml` assets and add a `ProgramMeta` to `programs` in `program.dart` (unique `id` and `logsKey`, `blockName` "Wave"/"Phase", `weeksPerBlock`, `focus` text per block, 4 `keyLifts`, `guide` notes).
3. Group naming drives colours and behaviour: `Exercise…/Exercises` → red; `Superset…/Circuit…` → blue; `Prehab…/Core` → yellow, shown as tappable rounds; `Conditioning/Warmup` → green rounds.
4. Rest text is parsed to seconds by `parseRest()` (e.g. "90s", "1 - 2 minutes" → 60, "None…" → no timer).

**Open item:** Ascension phases 3–4 have **no sets/reps** in the source PDF ("To do"). The app shows 3 sets with reps as "Your choice". When the user's coach provides numbers, update `tools/program_data/build_ascension.py` and regenerate `assets/ascension.json`.

## 7. Design system ("plates & chalk")

Dark graphite base with Olympic bumper-plate accents, each with a fixed meaning:
- **Floor** `#181B1F` background, **Mat** `#21262B` surfaces, **Steel** `#2C3238` inputs, **Chalk** `#EDEFEA` text, **Dust** `#98A2AA` secondary text.
- **Red** `#E5383B`: main lifts, program, primary actions, resting. **Blue** `#3A7BEA`: supersets/circuits, free log. **Yellow** `#F4C430`: prehab/core, body weight, trend line. **Green** `#2FB36A`: conditioning, photos, done/"go".
- Type: **Barlow Condensed** for numbers/headings (`numeral()`), **Barlow** for text. Sentence case, short plain-English labels.
- App icon: white condensed "G" on red with a rounded barbell behind it (`tools/icons/current_icon_D1.svg`). The user tried bold, cute, friendly and cartoon sets and chose this one. Options are also on a Claude design canvas.

## 8. Testing approach

- `flutter analyze` must stay clean.
- Widget tests with screenshots were used to check UI (golden files written with `--update-goldens`, then inspected). To render real text, load fonts in the test with `FontLoader` from `assets/fonts/*.ttf`, plus MaterialIcons from the Flutter cache (and Noto Color Emoji for emoji). Test files were deleted after use; recreate as needed.
- The rest timer uses wall-clock time (`DateTime.now()`), so tests need `tester.runAsync(Future.delayed…)` and then `pump(duration)`.
- `wakelock_plus` and notification calls are wrapped so they don't throw in tests.
- The web build was tested end-to-end with Playwright + Chromium's fake camera (`--use-fake-device-for-media-stream`).

## 9. History (most recent first)

2.14.1 Android: ticking a set, leaving the app and returning to it call `KeyboardDone.release()` (unfocus + hide keyboard) to avoid a blank gap left where the keyboard was; not reproduced, untested on device · 2.14.0 iPhone Duo front screen, experimental: below the clock the side column is used. `sideColumn()` (theme.dart) detects it (iOS, portrait, one side inset ≥ 40); `SideSafe(flow: true)` lets content run under it (Program tab, workout list, tab bar with `fill: true`); `SideColumnMask` (in `GymApp.builder`) covers the top `kSideColumnClear` = 260 pt of the column, a guess from a real screenshot since iOS only reports the whole column. The top of Program home (`_homeTopItems`) and the workout's first group stay inset; other tabs and pages stay clear of the column. Revert = drop `flow:` · 2.13.0 iPhone Duo front screen: no more dark strip beside the side camera/status column. `GymApp.builder` no longer pads the sides; instead page content is wrapped in `SideSafe` (theme.dart; tabs in `HomeShell`, pushed page bodies, rest bar contents) and bottom sheets use `useSafeArea: true`, so backgrounds, app bars and the rest bar run edge to edge (the bottom nav bar is in `SideSafe` too, so it ends before the column, by request) while buttons stay clear of the column. New pages: wrap the body in `SideSafe` · 2.12.2 photo self-timer defaults to off (`CapturePage._selfTimer = 0`) · 2.12.1 iPhone keyboard can be closed: "Done" bar above the keyboard on iOS while a text box has focus, and tapping empty space closes the keyboard everywhere (`lib/keyboard_done.dart`, `KeyboardDone` in `GymApp.builder`; adds the bar height to `viewInsets` so pages keep the box visible) · 2.12.0 "+ Add set" opens a set-type menu (work, warm-up, drop, failure; `_AddSetButton.onAddType`, shared `_setTypeItem`); add/remove links smaller (12 px) · 2.11.1 added sets can be taken away: "− Remove set" / "− Remove round" beside the add button, or swipe an added set left; blank added sets are no longer dropped on save (`ProgramStore._hasAddedSets`); smaller add/remove buttons · 2.11.0 "+ Add set" on exercise cards (copies the last set; "+ Add round" on supersets) and set types from the set-number menu (warm-up W, drop D, failure F; `SetLog.type`, optional 4th JSON element); added sets can be removed, program sets can't; the +kg nudge ignores non-work sets · 2.10.2 amount sheet is a StatefulWidget (`_AmountSheet`) so typed grams survive the keyboard opening; "Enter g" focuses the box · 2.10.1 chip icons sit snug against their label (chipTheme labelPadding + avatarBoxConstraints) · 2.10.0 tidier food names (`splitFoodName`: first two parts as the name, rest as a grey detail line; calories on the right; usual portion shown) and portion counts in the amount sheet (pick a portion, then − / + for 2 × small mandarin; saved on `FoodEntry.portion`/`portionAmount`, JSON `pl`/`pa`) · 2.9.0 Australian foods now AUSNUT 2023 + AFCD-only foods (4,127; `assets/foods_au.json` from `tools/afcd/build_foods_au.py`, ids `au:<survey id>`/`afcd:<key>`), with FSANZ portions (`Food.portions`, usual = medium/regular) as buttons; ranking prefers exact main names and "not further defined" · 2.8.0 bundled Australian Food Composition Database (FSANZ AFCD Release 3, 1,588 foods, `assets/afcd.json` built by `tools/afcd/build_afcd.py`; drinks per 100 mL with ml amounts; ids `afcd:<key>`; credited on the add-food screen); search ranks local matches (`matchScore`) · 2.7.2 Search-a-licious hits often lack `nutriments`: the top 12 such hits are filled in by barcode lookup (product reads allow 100/min); brands like `xx:Starbucks` lose the prefix; Australian products detected via `countries` · 2.7.1 food search fixed: Open Food Facts limits search to 10/min, so search runs after a 1.2 s pause or Enter, results are cached, Search-a-licious (search.openfoodfacts.org) first then legacy `/cgi/search.pl` (AU, then world) with a local limiter; clear error + Retry · 2.7.0 Food tab (after Weight): calorie + macro tracking, Open Food Facts search (AU first) and barcode scan (`mobile_scanner`), quick add, custom foods (kJ or kcal), recipes by ingredient weight with servings, daily targets with training-day extra, 7-day chart and maintenance estimate. Code: `lib/food.dart` (model, `FoodStore` in `AppStore.food`, prefs keys `foodLog`/`foods`/`recipes`/`foodTargets`/`foodSetUp`, `OpenFoodFacts`, `genericFoods`), `lib/food_page.dart` (UI). Tabs are now Program 0, Free log 1, Weight 2, Food 3, Photos 4 · 2.6.0 wide screens (unfolded iPhone Duo, foldables, tablets; width ≥ `kWideLayout` 760): two-column Program home (`_HomeBody`) and workout page (notes + Finish on the right); other tabs centred at 640 (`_Readable`); rotation allowed when the screen's short side ≥ 600, re-checked on fold/unfold (`HomeShell._fitOrientation`); side SafeArea in `GymApp.builder` for side camera / Dynamic Island · 2.5.5 thicker bar (`bigger_art.py` T=1.5) · 2.5.4 small gap between the barbell plates · 2.5.3 bigger G and barbell in every icon (`tools/icons/bigger_art.py`; source now `current_icon_D1_big.svg`) · 2.5.2 bigger logo in the Program app bar (40 px) · 2.5.1 hidden pinned bar no longer peeks above the page (ClipRect) · 2.5.0 slim red "back to workout" bar pinned on the Program page once the big card scrolls away (`_PinOnScroll`, `_PinnedWorkout`); hero and bar point at the started-but-unfinished workout (`ProgramStore.inProgress`) before the next one · 2.4.0 session length: timed from the first ticked set to Finish (`DayLog` JSON `st`/`lt`/`du`, set in `ProgramStore.save()`/`setCompleted()`; capped at the last tick if Finish comes 30+ min later), shown in the workout header and on Finish · 2.3.0 add a superset from the swap sheet; supersets and circuits get one tick + one rest per round · 2.2.2 rest bar stays visible on the main tabs after leaving a workout (`MiniRestBar`, `showIdle: false`, in `HomeShell`) · 2.2.1 set values carry forward to later sets · 2.2.0 swap exercises (this workout or rest of program) · 2.1.1 slimmer solid shortcut buttons (yellow = weigh-in due, green = photos due, grey = done) + morning weigh-in tip under them until today's weight is logged · 2.1.0 compact Program home: always-visible shortcuts (today's weigh-in, photo check-in) replace the occasional check-in card; slimmer weekly summary · 2.0.1 weekly summary week strip · 2.0.0 new app ID `app.gymmy.tracker` (personal details removed; one-time reinstall) · 1.4.0 weight pre-fill + progression nudge, weekly summary, weigh-in and photo reminders · 1.3.1 branding (launch screen, logo by program name) and rest bar back on top · 1.3.0 notes + feel rating · 1.2.2 clear rest-started feedback · 1.2.1 icon D1 · 1.2.0 background "Rest over" notification · 1.1.2 clearer rest finish · 1.1.x Ascension + program switcher, icons · 1.0 Get Lean, weight graph, progress photos, timeline, backup, redesign. Earlier fixes: photos never listed (ID parsing), stale-download mix-ups (always verify the APK version).

## 10. Ideas the user may ask for next

- Ascension phase 3–4 sets/reps once known.
- Exporting weight/lift history (CSV); personal-best alerts; plate calculator; monthly backup reminder.
- First iPhone build via Codemagic or a Mac (see IOS_SETUP.md); web version (parked).
- Sync between devices (currently none; backups are the way to move data).

## 11. Repo layout and branches

- `main`: source code (this file lives here).
- `downloads`: the latest `Gymmy.apk` only.
- Owner: `t3nsaiii-ctrl` (public, by the owner's choice).
