# SmartFit Wellness — Firebase Mobile Setup Guide

Project ID: `smartfit-1`  
Firestore Database: `(default)`  
Package / Bundle ID: `com.smartfit.wellness`

`lib/firebase_options.dart` is configured for Firebase project **`smartfit-1`** with the Android `appId` already populated. Complete the remaining steps below for iOS, Web (optional), Google Sign-In, and admin emails.

---

## 1. Android App (`com.smartfit.wellness`)

1. The Android app is registered in Firebase project **`smartfit-1`** (`appId`: `1:970532333307:android:95996992c425257f9d325e`).
2. Ensure **`google-services.json`** from Firebase Console is placed at:
   ```text
   flutter_app/android/app/google-services.json
   ```
3. For **Google Sign-In**, add your signing certificate fingerprints in Firebase Console:
   - Run in `flutter_app/android`:
     ```bash
     ./gradlew signingReport
     ```
     (or run `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android` for debug builds).
   - Add **SHA-1** and **SHA-256** fingerprints in Firebase Console → Project Settings → Android App, re-download `google-services.json`, and paste the `client_type: 3` OAuth client ID into `kGoogleOAuthClientId` in `lib/firebase_options.dart`.

---

## 2. Register iOS App (`com.smartfit.wellness`)

1. In Firebase Console (**`smartfit-1`**), click **Add app -> iOS**.
2. Enter Apple bundle ID: `com.smartfit.wellness`.
3. Download **`GoogleService-Info.plist`** and place it at:
   ```text
   flutter_app/ios/Runner/GoogleService-Info.plist
   ```
   (Add it to the `Runner` target in Xcode if prompted.)
4. Replace `PASTE_IOS_APP_ID_HERE` in `lib/firebase_options.dart` with your new iOS `appId` (or pass `--dart-define=FIREBASE_IOS_APP_ID=...`).
5. For Google Sign-In on iOS, ensure the `REVERSED_CLIENT_ID` URL scheme from `GoogleService-Info.plist` is added under `CFBundleURLTypes` in `flutter_app/ios/Runner/Info.plist`.

---

## 3. Web App (Optional)

1. Only needed if running in a browser: register a Web app in Firebase Console (**`smartfit-1`**) and replace `PASTE_WEB_APP_ID_HERE` in `lib/firebase_options.dart`.

---

## 4. Enable Cloud Firestore (`(default)`) & Authentication Providers

1. In Firebase Console (**`smartfit-1`**) → **Firestore Database**, ensure the **`(default)`** database is enabled.
2. In Firebase Console → **Authentication → Sign-in method**, enable:
   - **Email/Password**: Enable Email/Password so users and coaches can sign in with verified email credentials.
   - **Google**: Enable Google Sign-In and set a project support email.
   - **Apple** (for iOS / Apple button support): Enable Apple Sign-In and configure your Apple Developer Services ID / Team ID & Key if distributing on iOS.

---

## 5. Admin Email & Firestore Rules Deployment

1. Verified admin access is configured for `roshanrathod2404@gmail.com` in sync across both:
   - `flutter_app/lib/services/store.dart` (`kAdminWhitelistEmails`)
   - `firestore.rules` (`isBootstrappedAdminToken()`)
2. Deploy rules to the `(default)` database from the repo root using `firebase.json` and `.firebaserc` (`smartfit-1`):
   ```bash
   firebase deploy --only firestore:rules
   ```
