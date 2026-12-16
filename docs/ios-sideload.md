# Installing VisionGuard on your own iPhone for free (Sideloadly)

No Mac and no paid Apple Developer account needed. Codemagic builds the app on
a cloud Mac (free plan); Sideloadly on Windows signs it with your normal Apple
ID and installs it on your iPhone.

**Limits of the free route:** the app stops opening after **7 days** until you
re-install it (2 minutes, below). A free Apple ID can have up to 3 such apps at
once. Push notifications don't work; everything else does.

## 1. Build the app on Codemagic (once per update)

1. Sign up at **codemagic.io** with GitHub. When GitHub asks which repositories
   to share, choose **Only select repositories → VGAI-mobile**.
2. Add the VGAI-mobile app in Codemagic. It finds `codemagic.yaml` itself.
3. Open the app → **Environment variables** and add:
   - Name **ENV_JSON**, group **vgai_app_config**, tick **Secret**.
   - Value: paste the full contents of your local `env.json`.
4. **Start new build** → choose **iPhone (unsigned, for Sideloadly)**.
5. After about 10–20 minutes, open the finished build → **Artifacts** and download
   **VisionGuard-unsigned.ipa**.

## 2. Set up the laptop (once)

1. Install **iTunes** and **iCloud** from **apple.com** (the downloads from
   Apple's site, not the Microsoft Store versions). Sideloadly needs them to talk
   to the iPhone.
2. Install **Sideloadly** from its official site, **sideloadly.io** only.

Tip: Sideloadly signs in to Apple with the Apple ID you give it. For extra safety
you can create a second, free Apple ID just for this instead of your main one.

## 3. Install on the iPhone

1. Connect the iPhone with a USB-C cable, unlock it and tap **Trust** on the iPhone.
2. In Sideloadly, drag in **VisionGuard-unsigned.ipa**, enter the Apple ID, and
   click **Start**. Enter the Apple ID password, and the verification code if asked.
3. On the iPhone:
   - **Settings → Privacy & Security → Developer Mode → On**, then restart when asked.
   - **Settings → General → VPN & Device Management** → tap your Apple ID → **Trust**.
4. Open **VisionGuard**. When asked, **Allow** Local Network access, otherwise
   it can't reach the server.

## 4. Using it

- The iPhone must be on the **same Wi-Fi** as the laptop running VisionGuard.
- If the laptop's IP changes, update it in **Settings → Server address**.

## Every 7 days: refresh

Connect the iPhone and click **Start** in Sideloadly again with the same .ipa.
Your login and settings stay. To refresh without the cable, open iTunes once with
the iPhone connected and tick **Sync with this iPhone over Wi-Fi**; after that
Sideloadly can see the iPhone over Wi-Fi.
