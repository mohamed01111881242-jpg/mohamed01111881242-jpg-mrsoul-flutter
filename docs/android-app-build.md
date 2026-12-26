# موعدك فارما — Android app shell

## What this build is

The Android package is a Capacitor 9 wrapper around the existing role-based web portals. It opens the same patient, doctor, pharmacy, courier, and admin entry points and preserves the existing Supabase authentication and authorization checks.

The app is one shared Android installation, not five separately signed apps. Each user must sign in with an account for their assigned role; the web/database role checks remain authoritative.

## Build

The GitHub Actions workflow `.github/workflows/build-android-debug.yml` builds a debug APK on pull requests touching the app shell and can also be started manually. It prepares the web assets from `prototype/`, generates the Android project, builds `app-debug.apk`, and stores it as the artifact `mawedak-pharma-android-debug` for 14 days.

Local build requirements: Node.js 24, Java 21, Android SDK API 36, and the Android build tools. Commands:

```sh
npm install
npm run mobile:sync
npx cap add android
npx cap sync android
cd android
./gradlew assembleDebug
```

## Important limitations

- A debug APK is for controlled testing only. A signed release/AAB and Play Store submission require a separate signing and release process.
- This wrapper does not add background audio, push delivery, or a foreground service. Android notification sound and persistent alert behavior need a separately designed native notification flow and real-device testing.
- The local web bundle does not make the application work offline for patient records, appointments, prescriptions, pharmacy orders, or delivery jobs. Those remain online-only.
- No production Supabase, Auth, Edge Function, Vercel, or patient data is changed by this build workflow.
- Do not use real patient data until the production-readiness gates and legal/clinical reviews pass.
