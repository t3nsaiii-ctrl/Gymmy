# Gymmy on iPhone: setup guide

The iPhone version uses the same Flutter code as Android. The iOS project is ready, but it **has never been built yet**: Apple only allows iOS builds on a Mac, so expect a few small fixes the first time.

## What's already done

- App name **Gymmy**, bundle ID **`app.gymmy.tracker`**, app icon and launch screen.
- Camera permission text (for progress photos); minimum iOS version 15.
- Notification setup in `ios/Runner/AppDelegate.swift` (rest over, morning weigh-in, photo check-in).
- `ITSAppUsesNonExemptEncryption = false` in `Info.plist`, so TestFlight doesn't ask about encryption each upload.
- The backup share sheet is anchored correctly for iPad.
- Plugins come in through Swift Package Manager (no CocoaPods needed).
- `codemagic.yaml` for building in the cloud.

## Moving your data from Android

On Android: **Photos → cloud icon → Save backup**, and save the `.zip` to Google Drive.
On iPhone: open the `.zip` in Files, then in Gymmy go to **Photos → cloud icon → Restore from backup**.

## Option A: you have a Mac (free)

1. Install **Xcode** from the Mac App Store and **Flutter 3.50.1** (`flutter doctor` should show no iOS errors).
2. `git clone https://github.com/t3nsaiii-ctrl/Gymmy && cd Gymmy && flutter pub get`
3. `open ios/Runner.xcworkspace`, select **Runner → Signing & Capabilities**, tick *Automatically manage signing*, and pick your Apple ID as the Team. If `app.gymmy.tracker` is taken, change the bundle ID in Xcode only.
4. On the iPhone: **Settings → Privacy & Security → Developer Mode → On** (it restarts).
5. Plug in the iPhone and run `flutter run --release`.
6. The first time, trust the developer on the phone: **Settings → General → VPN & Device Management**.

With a free Apple ID, the app stops opening after **7 days**. Run step 5 again to refresh it; your data is kept.

## Option B: no Mac, using Codemagic + TestFlight

You need the **Apple Developer Program** (paid yearly; about A$149 at last check). Installs then last a year and updates arrive through the TestFlight app.

1. **Apple:** enrol in the Developer Program. In [App Store Connect](https://appstoreconnect.apple.com) → *Apps* → **+ New App**: iOS, name "Gymmy", bundle ID `app.gymmy.tracker` (register it under *Certificates, Identifiers & Profiles → Identifiers* if it isn't listed), any SKU.
2. **API key:** App Store Connect → *Users and Access → Integrations → App Store Connect API* → create a key with **App Manager** access. Download the `.p8` file (one chance only) and note the Issuer ID and Key ID.
3. **Codemagic:** sign up at codemagic.io with GitHub and add the **Gymmy** repo. In *Team settings → Integrations → Developer Portal*, add the API key and name it exactly **`Gymmy ASC key`** (or change the name in `codemagic.yaml`).
4. **Free check first:** start the **iOS compile check (unsigned)** workflow. If it fails, send the log to Claude or Gemini to fix.
5. **Real build:** start **iOS TestFlight**. Codemagic creates the signing certificate, builds, and uploads to TestFlight.
6. **On the iPhone:** install **TestFlight** from the App Store and sign in with the same Apple ID. Gymmy appears once Apple finishes processing (usually 10–30 minutes). Add yourself under *App Store Connect → TestFlight → Internal Testing* if it doesn't show.

To update later, push to GitHub and run **iOS TestFlight** again.

## Option C: no Apple account

Use the web version in Safari (see HANDOVER.md §3). Rest, weigh-in and photo notifications don't work there.

## iPhone Duo (foldable)

Folded, Gymmy works like on any iPhone (upright only). Unfolded, it can rotate, and on the wide screen the Program page and workouts switch to two columns (the workout's notes and Finish button stay in view on the right). Content is kept clear of the side Dynamic Island / status column, while backgrounds and bars run underneath it so there's no dark strip. On the Program tab and in workouts, content below the clock also uses the full width (experimental: iOS doesn't say where the clock ends, so the cut-off is a guess). None of this has been tried on a real iPhone Duo yet; send a screenshot if anything looks off.

## Known iPhone differences

- **Background timing:** the in-app rest countdown pauses while Gymmy is in the background. The "Rest over" notification is scheduled with iOS, so it still arrives on time.
- **Notification limit:** iOS keeps at most 64 scheduled notifications. Gymmy uses at most 9.
- **Exact alarms:** Android-only settings (exact alarms, boot receiver) don't apply on iOS and are ignored.
