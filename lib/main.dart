import 'dart:async';
import 'dart:ui';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'blocs/auth/auth_bloc.dart';
import 'blocs/settings/settings_cubit.dart';
import 'blocs/settings/settings_state.dart';
import 'blocs/subscription/subscription_cubit.dart';
import 'constants/app_strings.dart';
import 'firebase_options.dart';
import 'router/app_router.dart';
import 'services/firebase_auth_repository.dart';
import 'services/firestore_service.dart';
import 'core/utils/error_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Firebase initialisation with error boundary ───────────────────────────
  // If Firebase fails to initialise (e.g. missing google-services.json,
  // network issue on first launch) we render a retryable error screen instead
  // of silently crashing or hanging on a white screen.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, st) {
    debugPrint('[main] Firebase.initializeApp failed: $e\n$st');
    runApp(const _FirebaseErrorApp());
    return;
  }

  // ── Global Error Catching & Crashlytics ──────────────────────────────────
  // Flutter framework errors (widget build exceptions, etc.)
  FlutterError.onError = (details) {
    // Log to Crashlytics in release mode
    if (!kDebugMode) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    }
    // Route the error to ErrorWidget.builder
    FlutterError.presentError(details);
  };

  // Replace the Red Screen of Death with a user-friendly UI
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return _GlobalErrorWidget(details: details);
  };

  // Errors on the root isolate that Flutter doesn't catch itself.
  PlatformDispatcher.instance.onError = (error, stack) {
    if (!kDebugMode) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    }
    return true;
  };

  final preferences = await SharedPreferences.getInstance();
  final settingsCubit = SettingsCubit(preferences: preferences)..loadSettings();
  final firestoreService = FirestoreService();
  final authBloc = AuthBloc(
    authRepository: FirebaseAuthRepository(),
    userRepository: firestoreService,
  )..add(const CheckAuthStatusRequested());
  final subscriptionCubit = SubscriptionCubit(repository: firestoreService);

  // Build the router — holds a reference to authBloc for the redirect guard.
  final router = createRouter(authBloc);

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider<SettingsCubit>.value(value: settingsCubit),
        // AuthBloc is global so any screen can read the current UserEntity.
        BlocProvider<AuthBloc>.value(value: authBloc),
        // SubscriptionCubit is global so lock guards work on any screen.
        BlocProvider<SubscriptionCubit>.value(value: subscriptionCubit),
      ],
      child: _AppLifecycle(
        authBloc: authBloc,
        subscriptionCubit: subscriptionCubit,
        settingsCubit: settingsCubit,
        router: router,
        child: ResalaApp(router: router),
      ),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Lifecycle owner for global BLoC subscriptions AND resource cleanup
// ─────────────────────────────────────────────────────────────────────────────

/// Owns the cross-cubit [StreamSubscription] that bridges [AuthBloc] state
/// changes to [SubscriptionCubit] actions, **and** is the authoritative
/// lifetime owner for all three manually-instantiated blocs/cubits.
///
/// Because [BlocProvider.value] does NOT close a bloc on dispose (the caller
/// is responsible for its lifetime), we close [AuthBloc], [SubscriptionCubit]
/// and [SettingsCubit] explicitly in [_AppLifecycleState.dispose], preventing
/// the resource leak that would occur if they were held only in [main].
class _AppLifecycle extends StatefulWidget {
  const _AppLifecycle({
    required this.authBloc,
    required this.subscriptionCubit,
    required this.settingsCubit,
    required this.router,
    required this.child,
  });

  final AuthBloc authBloc;
  final SubscriptionCubit subscriptionCubit;
  final SettingsCubit settingsCubit;
  final GoRouter router;
  final Widget child;

  @override
  State<_AppLifecycle> createState() => _AppLifecycleState();
}

class _AppLifecycleState extends State<_AppLifecycle> {
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    // When auth resolves to Authenticated, immediately evaluate subscription.
    // This subscription is cancelled in dispose(), preventing memory leaks.
    _authSubscription = widget.authBloc.stream.listen((state) {
      if (state is Authenticated) {
        widget.subscriptionCubit.checkSubscriptionStatus(state.user);
      } else if (state is Unauthenticated) {
        widget.subscriptionCubit.reset();
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    widget.router.dispose();
    // Close all manually-instantiated blocs/cubits that were provided via
    // BlocProvider.value (which does NOT auto-close them).
    widget.authBloc.close();
    widget.subscriptionCubit.close();
    widget.settingsCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ─────────────────────────────────────────────────────────────────────────────
// Main application widget
// ─────────────────────────────────────────────────────────────────────────────

class ResalaApp extends StatelessWidget {
  const ResalaApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, settings) {
        return MaterialApp.router(
          title: 'أكاديمية التميز',
          debugShowCheckedModeBanner: false,

          theme: settings.currentThemeData,

          // Hardcoded Arabic locale & RTL layout.
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],

          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            // child is Widget? per the API contract; guard with a fallback so
            // we never crash if the router omits it in an edge-case.
            child: child ?? const SizedBox.shrink(),
          ),

          routerConfig: router,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Firebase initialisation error boundary
// ─────────────────────────────────────────────────────────────────────────────

/// Shown when [Firebase.initializeApp] throws, giving the user a clear
/// message and a retry button instead of a blank / crashed screen.
class _FirebaseErrorApp extends StatelessWidget {
  const _FirebaseErrorApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _FirebaseErrorScreen(),
    );
  }
}

class _FirebaseErrorScreen extends StatelessWidget {
  const _FirebaseErrorScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 72,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 24),
              Text(
                AppStrings.errorOccurred,
                style: GoogleFonts.lexend(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                AppStrings.networkError,
                style: const TextStyle(fontSize: 15),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              FilledButton.icon(
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
                onPressed: () {
                  // Restart the app by re-invoking main.
                  // On mobile this is the lightest restart without killing
                  // the process; the user can also force-restart manually.
                  main();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Global Error UI (Replaces Red Screen of Death)
// -----------------------------------------------------------------------------

class _GlobalErrorWidget extends StatelessWidget {
  const _GlobalErrorWidget({required this.details});
  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1E1E1E),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.amber,
                  size: 64,
                ),
                const SizedBox(height: 16),
                const Text(
                  AppStrings.unexpectedErrorTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    ErrorHandler.showErrorDialog(
                      context,
                      error: details.exceptionAsString(),
                      stackTrace: details.stack,
                      customTitle: AppStrings.errorDetailsTitle,
                    );
                  },
                  icon: const Icon(
                    Icons.bug_report_rounded,
                    color: Colors.black87,
                  ),
                  label: const Text(
                    AppStrings.viewErrorDetails,
                    style: TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
