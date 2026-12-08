# SmartFit Wellness

SmartFit Wellness is a single cross-platform Flutter mobile application (Android & iOS) for a dietitian/wellness coach and clients, backed by Firebase Authentication and Cloud Firestore (project `smartfit-1`, default `(default)` database).

## Architecture

- **Shared Sign-In (`lib/widgets/welcome_login_screen.dart`)**: Single sign-in flow with country/language selection, email/password authentication, and Google Sign-In.
- **Role-Based Routing (`lib/app.dart`)**: Evaluates the authenticated user's verified email against the admin whitelist / `/admins/{uid}` document and opens one of two isolated interfaces:
  - **Admin UI (`lib/widgets/admin_app_shell.dart`)**: WhatsApp-style messenger for the coach with contacts, chats, groups, starred messages, reminders, block list, wallpapers, disappearing messages, and settings.
  - **Standard User UI (`lib/widgets/standard_user_shell.dart`)**: Client wellness tracker with daily reminder-reply tracking and adherence stats, a **Reports** page (e.g., BCA, lunch, walking, hydration) where submitted reports post directly into the coach chat, and a 1-on-1 chat with the coach.

## Project Structure

- `flutter_app/` — Flutter application source (`lib/`), Android (`android/`), iOS (`ios/`), and `pubspec.yaml`
- `firebase.json` & `.firebaserc` — Firebase CLI config targeting the default Firestore database (set your project ID in `.firebaserc`)
- `firestore.rules` — Hardened Cloud Firestore security rules
- `security_spec.md` — Security rules specification and audit checklist

## Prerequisites

- Flutter SDK (`>=3.3.0 <4.0.0` Dart SDK)
- Xcode & CocoaPods (for iOS builds)
- Android Studio / Android SDK (for Android builds)
- Firebase native configs placed in:
  - `flutter_app/android/app/google-services.json`
  - `flutter_app/ios/Runner/GoogleService-Info.plist`

## Running the App

1. Navigate to the Flutter project directory:

   ```bash
   cd flutter_app
   ```

2. Generate/refresh native Gradle & iOS wrapper files if running on a fresh checkout:

   ```bash
   flutter create --org com.smartfit --project-name smartfit_wellness .
   ```

3. Install Flutter dependencies:

   ```bash
   flutter pub get
   ```

4. On iOS, install CocoaPods dependencies:

   ```bash
   cd ios && pod install && cd ..
   ```

5. Run on a connected Android/iOS device or emulator:

   ```bash
   flutter run
   ```

## Security Rules Deployment

Deploy Firestore security rules to project `smartfit-1` (`(default)` database):

```bash
firebase deploy --only firestore:rules
```
