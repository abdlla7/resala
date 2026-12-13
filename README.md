# Resala — أكاديمية التميز

[![Flutter CI](https://github.com/abdlla7/resala/actions/workflows/flutter.yml/badge.svg)](https://github.com/abdlla7/resala/actions/workflows/flutter.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.10.4-0175C2?logo=dart&logoColor=white)
![State Management](https://img.shields.io/badge/State-BLoC%20%2F%20Cubit-blueviolet)
![Backend](https://img.shields.io/badge/Backend-Firebase-FFCA28?logo=firebase&logoColor=black)

An Arabic-first RTL educational mobile application built with **Flutter**, **BLoC/Cubit**, **GoRouter**, and **Firebase** for delivering grade-filtered video courses and managing code-based student subscriptions.

<p align="center">
  <img src="presentation/resala-hero-16x9.png" alt="Resala App Showcase" width="100%" />
</p>

---

## Key Features

- **Google Sign-In & Onboarding Flow:** Multi-step student verification (`AuthBloc`) supporting phone lookup, sibling disambiguation via `linked_uids`, and profile completion.
- **Transactional Code Redemption:** Atomic `FirebaseFirestore.runTransaction` in `FirestoreService.redeemCode` prevents double redemption and extends active subscriptions or activates new ones.
- **Auth-Aware Declarative Routing:** `GoRouter` wired to `AuthBloc.stream` via `refreshListenable` automatically guards protected routes (`/dashboard`, `/playlist-detail`, `/lesson`, `/quiz`, `/settings`).
- **Grade-Filtered Course Playlists & Inline Player:** Loads playlists per academic grade (with legacy key normalization) and plays lessons inline via `youtube_player_flutter`.
- **Theme Persistence & RTL Localization:** Hardcoded Arabic (`Locale('ar')`, `TextDirection.rtl`) with persisted light/dark/theme preferences via `SettingsCubit` + `SharedPreferences`.
- **Production Error Boundaries & Crashlytics:** Top-level `FlutterError.onError`, `PlatformDispatcher.instance.onError`, custom `ErrorWidget.builder`, and `FirebaseCrashlytics` reporting in release builds.

---

## Screen Journey

<p align="center">
  <img src="presentation/resala-all-screens.png" alt="Resala Full Screen Flow" width="100%" />
</p>

---

## Architecture & Project Structure

The app separates UI screens from business logic and data access through repository interfaces (`AuthRepository`, `UserRepository`, `SubscriptionRepository`, `PlaylistsRepository`) injected into BLoCs/Cubits for testability.

```text
lib/
├── blocs/
│   ├── auth/            # AuthBloc (Google Sign-In, sibling check, profile gate)
│   ├── courses/         # CoursesCubit
│   ├── playlists/       # PlaylistsCubit (grade-filtered playlists)
│   ├── settings/        # SettingsCubit (persisted theme preferences)
│   └── subscription/    # SubscriptionCubit (status check & code redemption)
├── constants/           # AppStrings
├── core/utils/          # ErrorHandler
├── models/              # PlaylistModel, VideoModel, CourseModel, UserEntity, StudentEntity
├── repositories/        # Abstract repository contracts & local JSON implementation
├── router/              # AppRoutes & auth-guarded GoRouter configuration
├── screens/             # Auth, Dashboard, Learning Path, Lesson, Quiz, Playlists, Settings
├── services/            # FirebaseAuthRepository & FirestoreService
├── theme/               # AppTheme
└── widgets/             # Reusable UI components & RedeemCodeSheet

test/
├── app_router_test.dart
├── auth_bloc_test.dart
├── fakes.dart
├── playlist_model_test.dart
├── playlists_repository_test.dart
├── settings_cubit_test.dart
└── subscription_cubit_test.dart
```

---

## Firestore Collections

- `/users/{uid}` — Student profile metadata, `academic_grade`, `is_profile_complete`, and subscription expiry (`subscription_active`, `subscription_start_date`, `subscription_end_date`).
- `/students/{docId}` — Pre-registered student records matched by phone number and linked to Firebase Auth UIDs (`linked_uids`).
- `/codes/{CODE}` — Subscription scratch codes with `duration_days`, `is_redeemed`, `redeemed_by`, and `redeemed_at`.

> **Note:** Playlist content is currently served from `LocalPlaylistsRepository` (`assets/data/playlists.json`) behind the `PlaylistsRepository` interface, allowing drop-in replacement with a Firestore-backed repository without modifying UI widgets.

---

## Getting Started

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Configure Firebase:**
   Place your `android/app/google-services.json` (and `ios/Runner/GoogleService-Info.plist` if targeting iOS), or run `flutterfire configure`.
3. **Run static analysis & tests:**
   ```bash
   flutter analyze
   flutter test
   ```
4. **Run the app:**
   ```bash
   flutter run
   ```
