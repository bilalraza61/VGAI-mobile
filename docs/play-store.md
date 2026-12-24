# Publishing on Google Play

The app is set up for Google Play: release builds are signed with your own upload key, target Android 16 (API 36), and only talk to the server over HTTPS. This page covers what's left to do and how to build each release.

## What's already done

- **Upload key.** Release builds are signed with `D:\2024\VGAI-app\signing\visionguard-upload.jks`. `android/key.properties` holds its password. Both files are outside git and readable only by your Windows account. Without them, a release build stops with an error. It never falls back to the public debug key.
- **HTTPS only in release builds.** The Play app refuses `http://` server addresses and never sends the sign-in token in plain text. Debug and profile builds still accept `http://` for testing on Wi-Fi.
- **No backups or phone-to-phone transfer** of app data (Android 12+ included), so the sign-in session never leaves the phone.
- **Release code is shrunk and obfuscated** (R8 for Android code, `--obfuscate` for Dart), and the app's own debug messages are switched off.
- **Account deletion** in the app: Settings → Delete account, and on the "Waiting for approval" screen. Google Play requires this because people can sign up in the app.
- **Store graphics:** [play-store/icon-512.png](play-store/icon-512.png) and [play-store/feature-graphic.png](play-store/feature-graphic.png).

## Back up the upload key now

Copy **both** of these files to a safe place that isn't this laptop, such as an encrypted USB drive or a password manager:

- `D:\2024\VGAI-app\signing\visionguard-upload.jks`
- `D:\2024\VGAI-app\VGAI-mobile\android\key.properties` (it has the password)

Never commit them, email them or upload them anywhere public. If you lose them, Google can reset the upload key, but that takes days. Turn on **Play App Signing** when you create the app (it's the default), so Google keeps the key that users' phones actually trust.

## Before the first upload

1. **Put the server on HTTPS with a public address.** Play users can't reach a laptop on your Wi-Fi, and the release app refuses `http://`. Options: a Cloudflare Tunnel or ngrok to the backend on port 8000, or a small cloud server with Caddy. Put the address in `API_URL` in `env.json` before building, for example `https://vision.example.com`. Users can also change it in Settings.
2. **Turn on account deletion in Supabase.** ✅ Done on 24 December 2026: [supabase/delete_own_account.sql](supabase/delete_own_account.sql) was run in Supabase → SQL Editor. Run it again only if you move to a new Supabase project. Still to do: test it once. Create a test account in the app, delete it from the "Waiting for approval" screen, then check in Supabase → Authentication → Users that it's gone.
3. **Fill in the contact email** in [privacy-policy.md](privacy-policy.md) and [delete-account.md](delete-account.md). Replace `[support email]` with an address you're happy to show publicly. When someone emails to ask for deletion, delete them in Supabase → Authentication → Users.
4. **Merge to `main`**, so these public links work in Play Console (the repo is public):
   - Privacy policy: `https://github.com/bilalraza61/VGAI-mobile/blob/main/docs/privacy-policy.md`
   - Account deletion: `https://github.com/bilalraza61/VGAI-mobile/blob/main/docs/delete-account.md`

## Build the release

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols --dart-define-from-file=env.json
```

Upload `build/app/outputs/bundle/release/app-release.aab`. For each release:

- Raise `version:` in `pubspec.yaml` first, for example `1.0.0+1` → `1.0.1+2`. Play rejects a build number it has already seen.
- Keep a copy of `build/app/outputs/symbols` for that version. It turns obfuscated Dart error traces back into readable ones (`flutter symbolize`).

### Testing on your own phone

```bash
flutter build apk --profile --dart-define-from-file=env.json
```

Profile builds still accept the laptop's `http://` address. A phone that has the Play version installed must uninstall it first, because the two builds are signed with different keys. Uninstalling signs you out.

## Play Console checklist

**Account.** A personal developer account made after November 2023 must run a **closed test with at least 12 testers for 14 days in a row** before it can publish to everyone. Start with the **Internal testing** track: it's available in minutes, for up to 100 testers.

**Main store listing**

- App name: `VisionGuard AI`
- Short description: `Fire, weapon and fall alerts from your VisionGuard AI security cameras.`
- Full description:

  > VisionGuard AI turns your security cameras into an alert system. When the VisionGuard server detects fire, a weapon or a fall, the people on duty get an alert on their phone with the snapshot, the camera and the time.
  >
  > With the app you can:
  > • Get push alerts for new incidents, even when the app is closed
  > • Open each incident's snapshot and video clip, then acknowledge or resolve it with a note
  > • Watch live camera views and see which cameras are running
  > • Follow incident trends and detection confidence in Analytics
  > • Approve new team members and set their roles (administrators)
  >
  > VisionGuard AI is the mobile companion to a VisionGuard AI server. You need an account approved by your organization's administrator and your server's address.

- App icon: `play-store/icon-512.png`. Feature graphic: `play-store/feature-graphic.png`.
- Phone screenshots: at least 2, taken on the phone. Use test cameras, not footage of real people.
- Category: Business. Contact email: required.

**App content**

- **Privacy policy:** the link from step 4.
- **App access:** "All or some functionality is restricted". Give reviewers an approved test account (email and password) and say the server address is already filled in. The server must be online during review.
- **Ads:** no ads.
- **Content rating:** answer honestly. Camera snapshots can show weapons, fire and people falling.
- **Target audience:** 18 and over.
- **Data safety:**
  - Collects data: yes. Shares data: no (Supabase and Firebase only process it for the app).
  - Encrypted in transit: yes. Users can request deletion: yes, and give the account-deletion link from step 4.
  - **Name, Email address, User IDs:** collected, required, for App functionality and Account management.
  - **Other user-generated content** (incident notes) and **Other actions** (acknowledge and resolve): collected, optional, for App functionality.
  - **Device or other IDs** (push token): collected, optional (alerts can be turned off), for App functionality.
  - Not collected: location, photos or videos from the phone, contacts, audio, files, crash logs, analytics.
- **Permissions:** only normal ones (internet, notifications, vibration, push messages and their wake lock). There are no foreground service, exact alarm, full-screen alert, location or media permissions to declare.

## Optional hardening

- **Restrict the Firebase API key.** In Google Cloud Console → APIs & Services → Credentials, limit the Android key to package `com.visionguard.vgai_mobile` and add the SHA-1 fingerprints of the Play app signing key (Play Console → Test and release → App integrity) and of your upload key.
- **Supabase Auth settings:** require confirmed emails, and set the minimum password length to 8 to match the app.
