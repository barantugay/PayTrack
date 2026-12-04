# PayTrack

**Course:** MTM4681 Mobile Programming

**Project Type:** Android Application Development

Shared subscription and group payment tracker built with Flutter, Riverpod, GoRouter, and Firebase using an MVVM + offline-first architecture.

## Team Members
- Baran Tugay - 25052618
- Gamze Güler - Ç23061079
- Emre Efe - 25052615

## Prerequisites
- Flutter `3.47.6` / Dart `^3.13.5`
- Android Studio / Android SDK (or Android device with USB debugging enabled)
- Windows Developer Mode enabled (`start ms-settings:developers`) for plugin symlinks
- Firebase CLI & FlutterFire CLI (only needed if re-configuring Firebase)

## Setup & Firebase Configuration
1. Clone the repository and install dependencies:
   ```powershell
   git clone https://github.com/barantugay/PayTrack.git
   cd PayTrack
   flutter pub get
   ```
2. Firebase (`paytrack-9b541`, Android package `com.mtm4681.paytrack`) is already linked via `android/app/google-services.json`, `lib/firebase_options.dart`, `.firebaserc`, and `firebase.json`.
   If you connect a different Firebase project:
   ```powershell
   firebase login
   flutterfire configure --platforms=android --android-package-name=com.mtm4681.paytrack
   ```
3. In Firebase Console (`paytrack-9b541`):
   - Enable **Authentication → Sign-in method → Email/Password**.
   - Create **Cloud Firestore Database** (if not already initialized).
4. Deploy Firestore security rules:
   ```powershell
   firebase deploy --only firestore:rules
   ```

## Running the App
Start an Android emulator (or connect an Android device) and run:
```powershell
flutter run
```

## Static Analysis & Tests
Run analyzer and unit/widget tests:
```powershell
flutter analyze
flutter test
```

## Release APK Build
```powershell
flutter build apk --release
```
Output APK path: `build/app/outputs/flutter-apk/app-release.apk`.

## Project Structure & Modules
- `lib/core/` & `lib/shared/` & `lib/features/{catalog,statistics,settings}/`: Material 3 theme (`AppTheme`), GoRouter setup (`appRouter`), currency API service, shared widgets (`PayTrackCard`, `StatusChip`, `PrimaryButton`), Catalog, Statistics, and Settings screens.
- `lib/data/models/`: Shared models (`AppUser`, `Subscription`, `Group`, `PaymentRecord`, `PendingChange`).
- `lib/data/remote/` & `lib/features/{auth,groups}/`: Firebase Auth (`AuthRepository`, `AuthViewModel`, `AuthGate`, Splash, Login/Register), Groups (`GroupRepository`, `GroupViewModel`, Groups List, Create Group, Group Detail), payment share calculation & local reminders, and offline-first sync (`SyncService`, `pending_changes` queue, `updatedAt` conflict resolution, soft delete).
- `lib/data/local/` & `lib/features/subscriptions/`: Local Drift database, DAOs, and Subscriptions management.
- `docs/`: Course design justification, architecture, user flow PDFs, and Figma file.
