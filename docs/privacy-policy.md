# VisionGuard AI privacy policy

_Last updated: 24 December 2026_

This policy explains what the VisionGuard AI mobile app ("the app") collects, why, and how you can delete it. The app is the mobile companion to a VisionGuard AI security system. It shows incidents that your organization's cameras detect (fire, weapons and falls) and sends alerts about them.

## What the app collects

| Data | Why |
|---|---|
| **Account details:** your name, email address and password | To sign you in, and to show who acknowledged or resolved an incident. Your password goes only to our sign-in provider, which stores it in hashed form. The app doesn't store it, and nobody can read it. |
| **Role and approval status** | To decide what you can see and do. New accounts can't see anything until an administrator approves them. |
| **Push notification token** for your phone | To send incident alerts to your phone. It is removed when you sign out, turn alerts off or delete your account. |
| **Your notes and actions on incidents** | When you acknowledge or resolve an incident or add a note, your name, the time and the text are saved with the incident. |

The app does **not** collect your location, contacts, files, microphone audio or advertising ID. It doesn't use analytics or tracking tools and shows no ads.

**Camera images and video.** Snapshots, clips and live views come from your organization's cameras and its VisionGuard server. The app shows them and may keep images in a temporary cache on your phone. It doesn't upload anything from your phone's camera or gallery.

## Where the data is stored

- **Supabase** stores sign-in details and account profiles.
- **Your organization's VisionGuard server** stores incidents, notes, actions and push tokens.
- **Google Firebase Cloud Messaging** receives the push token and delivers alerts to your phone.

These services process data only to run the app. We don't sell personal data or share it for advertising.

## How it is protected

- The app connects to the VisionGuard server only over HTTPS, so data is encrypted in transit.
- Your sign-in session is kept in your phone's secure storage (Android Keystore or iOS Keychain). It isn't included in phone backups or transfers.
- The server checks your sign-in and role on every request.

## How long it is kept

- **Account details:** until you delete your account or an administrator removes it.
- **Push token:** until you sign out, turn alerts off or delete your account.
- **Incident records**, including your notes and actions: your organization keeps these as security records under its own retention policy. They remain after your account is deleted.

## Deleting your account

In the app, go to **Settings → Delete account** and enter your password. Your account is deleted right away. You can also ask us to delete it without the app: see [Delete your VisionGuard AI account](delete-account.md).

## Children

The app is meant for adults who work in security. It isn't directed at children.

## Changes

If this policy changes, we'll update this page and the date at the top.

## Contact

Questions about this policy or your data: **[support email]**
