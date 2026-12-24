# Installing VisionGuard on iPhone (TestFlight, no cable)

iPhone apps must be built on a Mac and signed by Apple. This repo builds the
app on a Codemagic cloud Mac and uploads it to TestFlight, so you can install
it on any iPhone from a link, without a cable or a Mac of your own.

## What you need

- **Apple Developer Program** membership ($99/year), on developer.apple.com.
- A free **Codemagic** account (codemagic.io), signed in with GitHub.

## One-time setup

### 1. Create the app in App Store Connect

1. In App Store Connect, go to **Apps → + → New App**.
2. Platform **iOS**, name **VisionGuard**, bundle ID **com.visionguard.vgaiMobile**
   (register it first under Certificates, Identifiers & Profiles → Identifiers
   if it isn't offered).
3. Open the app → **App Information** and copy the numeric **Apple ID**.
   Put it in `codemagic.yaml` as `APP_STORE_APPLE_ID`.

### 2. Create an API key for Codemagic

1. App Store Connect → **Users and Access → Integrations → App Store Connect API**.
2. Create a key with the **App Manager** role (not Admin). Download the `.p8` file;
   Apple lets you download it only once. Note the **Key ID** and **Issuer ID**.
3. In Codemagic: **Team settings → Integrations → Developer Portal → Manage keys**.
   Add the key and name it exactly **VisionGuard App Store Connect**.

You can revoke this key in App Store Connect at any time.

### 3. Connect the repository

1. In Codemagic, add the application from GitHub.
2. When GitHub asks which repositories Codemagic may access, choose
   **Only select repositories → VGAI-mobile**. Don't grant access to all repositories.
3. Codemagic finds `codemagic.yaml` automatically.

### 4. Add the app config (encrypted)

1. Codemagic → the app → **Environment variables**.
2. Add a variable named **ENV_JSON** in a group named **vgai_app_config**, and
   tick **Secret**. Paste the full contents of your local `env.json`.

Only the phone app's config goes here: the Supabase URL, the Supabase **anon** key
(made to be shipped inside apps; Row Level Security protects the data), and `API_URL`.
Never put backend secrets here: no database password, Cloudinary secret,
`VG_INTERNAL_TOKEN` or Supabase service-role key.

### 5. Code signing

Codemagic → the app → **Code signing identities**: let it fetch or generate an
**iOS Distribution** certificate and an **App Store** provisioning profile for
`com.visionguard.vgaiMobile`, using the API key from step 2.

## Building and installing

1. Codemagic → **Start new build** → workflow **iPhone → TestFlight**.
2. After about 15–25 minutes the build appears in App Store Connect → TestFlight.
   The first build may wait for a short Apple beta review before external testers
   can install it. Internal testers (people on your App Store Connect team) can
   install it straight away.
3. Add testers in TestFlight. Each one installs Apple's **TestFlight** app and
   accepts the invite. VisionGuard then installs over the air.

TestFlight builds expire after 90 days; start a new build to refresh.

## Using the app on iPhone

- The iPhone must be on the **same Wi-Fi** as the laptop running VisionGuard.
- On first launch iPhone asks to allow **Local Network** access. Tap **Allow**,
  otherwise the app cannot reach the server or cameras.
- Change the server address any time in **Settings → Server address**.

## Push notifications on iPhone (optional)

The code is ready; the TestFlight workflow turns on the push entitlements
(`ios/Runner/RunnerPush.entitlements`) by itself. Push stays off on iPhone until you:

1. In the Apple Developer portal → **Identifiers** → `com.visionguard.vgaiMobile`,
   turn on **Push Notifications** and **Time Sensitive Notifications**, then save.
   (Time Sensitive lets critical alerts show through Focus modes.)
2. Apple Developer → **Keys** → **+** → tick **Apple Push Notifications service (APNs)**
   → download the `.p8` file (you can only download it once) and note the **Key ID**
   and your **Team ID**.
3. Firebase → Project settings → **General** → **Add app** → iOS, bundle ID
   `com.visionguard.vgaiMobile`. Copy its **App ID** into `env.json` as
   `FIREBASE_IOS_APP_ID` (you don't need `GoogleService-Info.plist`).
4. Firebase → Project settings → **Cloud Messaging** → Apple app configuration →
   upload the `.p8` APNs key with its Key ID and Team ID.
5. Update `ENV_JSON` in Codemagic with the new `env.json` and run the TestFlight build.

After install, open the app, sign in and tap **Allow** for notifications.
Settings → Notifications should say "On".

All other features work without push.
