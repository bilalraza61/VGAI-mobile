# VGAI-mobile

Flutter companion app for **[VisionGuard AI](https://github.com/bilalraza61/Vision-Guard-Ai)**, a real-time surveillance system that detects fire, weapons and falls in camera feeds.

The app connects to the same FastAPI backend and Supabase accounts as the web dashboard.

## Features

- **Sign in** with your dashboard account (Supabase). New accounts wait for an admin to approve them.
- **Home:** active-alert banner, camera and incident counts, recent incidents, CPU, memory and service health. It updates live from the backend's `/stream/global` feed.
- **Incidents:** filter by status, severity, type and period, with infinite scroll.
- **Incident detail:** snapshot (zoomable), video clip, details, and a notes timeline.
  - Officers, managers and admins can **acknowledge** and **resolve** incidents, and add follow-up notes once an incident is resolved.
  - Viewers can only read.
- **Cameras:** online/offline status, and a live MJPEG view with the AI detection boxes drawn on top.
  - Admins and managers can start and stop processing.
- **Analytics:** detection totals, open incidents by severity, detections by type, a confidence trend for the last 15 detections, and the same performance table as the dashboard (latency, FPS, memory, false-positive rate against the targets in Settings). It updates live.
- **User management (admins only):** approve new sign-ups, change roles, deactivate accounts. Supabase enforces who can do this (`migrations/003_secure_profiles.sql` in the FYP repo); admins can't change their own role or status from the phone.
- **Push notifications** (Firebase Cloud Messaging) arrive even when the app is closed. Tapping one opens the incident.
- **In-app banners** show new incidents while the app is open.
- **Server address** can be changed in Settings, since the PC's Wi-Fi IP changes between networks.
- **Appearance:** Dark (the default), Light, or Auto to follow the phone's dark mode. Camera views stay dark in every mode.

## Setup (local Wi-Fi demo)

### 1. Run the backend
In the Vision-Guard-Ai repo:
1. Finish the setup in its `SECURITY_CHANGES.md`: run the Supabase migration and set `VG_SUPABASE_URL` / `VG_SUPABASE_ANON_KEY` in `.env`. The API now rejects requests without a login.
2. Run `docker-compose up -d --build`.

Port 8000 must be reachable from your phone:
- The phone and the PC must be on the **same Wi-Fi**.
- Find the PC's IPv4 address with `ipconfig`, for example `192.168.1.10`.
- If the phone can't connect, allow inbound TCP 8000 in Windows Firewall.
- Test it by opening `http://<PC-IP>:8000/health` in the phone's browser. It should show `healthy`. Other URLs answer 401 until you sign in, which is expected.

### 2. Configure the app
```bash
cp env.example.json env.json
```
Fill in `env.json`. This file is git-ignored.

| Key | Where to find it |
|---|---|
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Same values as the dashboard's `VITE_SUPABASE_URL` / `VITE_SUPABASE_ANON_KEY` |
| `API_URL` | `http://<PC-IP>:8000` (can also be changed later in the app) |
| `FIREBASE_*` | See step 3. Leave empty to run without push. |

### 3. Firebase push (optional)
1. Create a project at [console.firebase.google.com](https://console.firebase.google.com).
2. **Add an Android app** with package name `com.visionguard.vgai_mobile`.
3. Open the `google-services.json` that Firebase gives you and copy these values into `env.json`:

   | `env.json` key | `google-services.json` value |
   |---|---|
   | `FIREBASE_API_KEY` | `client[0].api_key[0].current_key` |
   | `FIREBASE_APP_ID` | `client[0].client_info.mobilesdk_app_id` |
   | `FIREBASE_MESSAGING_SENDER_ID` | `project_info.project_number` |
   | `FIREBASE_PROJECT_ID` | `project_info.project_id` |

   You don't need to add `google-services.json` to the project.
4. In Firebase, go to **Project settings → Service accounts → Generate new private key**. Save the file as `firebase-service-account.json` in the **root of the Vision-Guard-Ai repo**. It's git-ignored there.
5. Rebuild the alert worker: `docker-compose up -d --build alert-worker`. Its log should say `FCM push enabled (registered devices only)`.
6. Rebuild the app, sign in and allow notifications. **Settings → Notifications** should say "On".

How it stays private: after an approved user signs in, the phone registers its own push token with the backend (`POST /api/v1/push/devices`). The backend sends alerts only to registered tokens: there is no shared topic, so the Firebase values inside the app are not enough to receive alerts. Signing out removes the token from the backend and deletes it at Firebase. Phones that don't open the app for 7 days stop getting alerts until they do, and a disabled account's phones are removed the next time it calls the API.

On Android, alerts use a high-importance "Incident alerts" channel so they pop up with sound. Lock-screen content follows the phone's privacy setting.

### 4. Run
```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```
In VS Code, the included launch configuration already passes this flag.

To install on your own phone and still reach the laptop over Wi-Fi, build a profile APK: release builds only accept `https://` server addresses.
```bash
flutter build apk --profile --dart-define-from-file=env.json
```

### 6. Google Play
Signing, the release build, store listing text and the Play Console checklist are in [docs/play-store.md](docs/play-store.md).

### 5. iPhone (optional)
The iPhone app is built on a Codemagic cloud Mac (`codemagic.yaml`), so no Mac is needed. Two ways to install it:
- **Free, on your own iPhone:** unsigned build + Sideloadly with a normal Apple ID. Re-install every 7 days. See [docs/ios-sideload.md](docs/ios-sideload.md).
- **TestFlight, no cable, shareable:** needs the Apple Developer Program ($99/year). See [docs/ios-testflight.md](docs/ios-testflight.md).

## Security

- **Every backend request is authenticated.** The app sends the user's Supabase access token: on REST calls, the live stream, and backend-served images and clips. The backend verifies the token and the user's role on every route.
- **Approval is enforced server-side.** Accounts that aren't approved get 403 from the API, not just a "waiting" screen in the app.
- **The login session is encrypted.** It's stored with `flutter_secure_storage` (Android Keystore / iOS Keychain), not plain preferences.
- **No Android backups or device transfer** (`allowBackup="false"` plus `data_extraction_rules.xml` for Android 12+), so tokens can't be copied off the phone.
- **Role-limited registration.** Registering from the app always creates an inactive viewer. An admin sets the role in the dashboard.
- **Secrets stay out of git.** `env.json` is git-ignored, and the Firebase service-account key lives only on the backend machine.
- **HTTPS only in release builds.** The Play Store build refuses `http://` server addresses and never sends the sign-in token in plain text (`lib/core/server_address.dart`, `usesCleartextTraffic="false"`). Debug and profile builds accept `http://` so you can test against a laptop on the same Wi-Fi.
- **Signed with your own upload key.** Release builds need `android/key.properties` (git-ignored) and never fall back to the public debug key.
- **Users can delete their account** in the app (Settings → Delete account), after entering their password again.

## Backend changes this app relies on

These are in the Vision-Guard-Ai repo:
- `alerts/push.py` plus a hook in `alerts/worker.py`: sends each alert-worthy incident to the registered phones.
- `backend/app/api/push.py` and the `push_devices` table: phones register and remove their push tokens.
- `alerts/requirements.txt`: adds `firebase-admin`.
- `docker-compose.yml`: adds `VG_FCM_CREDENTIALS` to the alert worker.
- `backend/app/api/events.py`: adds a `mobile` action source, so notes read "Ali via Mobile App".
- `backend/app/auth/`, the route changes and `migrations/003_secure_profiles.sql`: authentication and the role fixes described in that repo's `SECURITY_CHANGES.md`.

## Project structure

```
lib/
├── main.dart                 # init Supabase, Firebase, Riverpod
├── app.dart                  # router, auth redirects, bottom navigation, in-app banners
├── core/
│   ├── env.dart              # --dart-define-from-file config
│   ├── api_client.dart       # FastAPI REST client (dio)
│   ├── server_address.dart   # server address rules (HTTPS only in release)
│   ├── network.dart          # 15 s limit on Supabase calls, offline detection
│   ├── sse_client.dart       # /stream/global live feed with reconnects
│   ├── providers.dart        # Riverpod providers
│   ├── auth_controller.dart  # Supabase session + profiles row, offline retries
│   ├── push_service.dart     # per-phone push registration and notification taps
│   ├── appearance.dart       # Dark / Light / Auto setting
│   └── ui.dart               # theme, colour palettes, formatting, small widgets
├── models/models.dart
├── widgets/                  # incident tile, MJPEG viewer, connection banner
└── features/                 # auth, home, incidents, cameras, analytics, users, settings
```

## Known limitations

- **Signing in needs the internet.** Accounts live in Supabase, so signing in and the account check at start-up need internet even when the VisionGuard server is on the same Wi-Fi. Without it the app says so within 15 seconds, then keeps trying by itself.
- **Live view** plays HTTP MJPEG feeds only, such as the IP Webcam app. RTSP and video-file cameras show a message instead.
- **iPhone** builds are set up (Codemagic + TestFlight) but not yet tested on a device. iOS push is coded and switched on in the TestFlight build, but needs the Apple Developer Program, an APNs key and `FIREBASE_IOS_APP_ID` (see [docs/ios-testflight.md](docs/ios-testflight.md)). Free Sideloadly installs can't receive push. Android is the tested target.

## License

MIT, see [LICENSE](LICENSE). The Barlow fonts in `assets/fonts` are under the SIL Open Font License ([Barlow-OFL.txt](assets/fonts/Barlow-OFL.txt)).
