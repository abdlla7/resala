import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../blocs/auth/auth_bloc.dart';
import '../blocs/playlists/playlists_cubit.dart';
import '../models/playlist_model.dart';
import '../repositories/playlists_repository.dart';
import '../screens/auth/complete_profile_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/learning/learning_path_screen.dart';
import '../screens/learning/lesson_screen.dart';
import '../screens/learning/quiz_screen.dart';
import '../screens/playlists/playlist_detail_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/welcome_screen.dart';
import 'app_routes.dart';

String? redirectForAuthState({
  required AuthState authState,
  required String location,
}) {
  final isOnAuthPage = location == AppRoutes.welcome;
  final isOnProfilePage = location == AppRoutes.completeProfile;

  if (authState is AuthInitial || authState is AuthLoading) return null;
  if (authState is Unauthenticated) {
    return isOnAuthPage ? null : AppRoutes.welcome;
  }
  if (authState is AuthFailure) return null;
  if (authState is ProfileIncomplete ||
      authState is SiblingChoiceNeeded ||
      authState is NewStudentFormReady) {
    return isOnProfilePage ? null : AppRoutes.completeProfile;
  }
  if (authState is Authenticated && (isOnAuthPage || isOnProfilePage)) {
    return AppRoutes.dashboard;
  }
  return null;
}

GoRouter createRouter(
  AuthBloc authBloc, {
  PlaylistsRepository? playlistsRepository,
}) {
  final repository = playlistsRepository ?? LocalPlaylistsRepository();

  return GoRouter(
    initialLocation: AppRoutes.welcome,
    refreshListenable: _BlocListenerNotifier(stream: authBloc.stream),
    redirect: (context, routerState) => redirectForAuthState(
      authState: authBloc.state,
      location: routerState.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.completeProfile,
        builder: (context, state) => const CompleteProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.dashboard,
        builder: (context, state) => BlocProvider(
          create: (_) => PlaylistsCubit(repository: repository),
          child: const DashboardScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.playlistDetail,
        redirect: (context, state) =>
            state.extra is PlaylistModel ? null : AppRoutes.dashboard,
        builder: (context, state) =>
            PlaylistDetailScreen(playlist: state.extra! as PlaylistModel),
      ),
      GoRoute(
        path: AppRoutes.learningPath,
        builder: (context, state) => const LearningPathScreen(),
      ),
      GoRoute(
        path: AppRoutes.quiz,
        builder: (context, state) => const QuizScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.lesson,
        builder: (context, state) => const LessonScreen(),
      ),
    ],
  );
}

class _BlocListenerNotifier extends ChangeNotifier {
  _BlocListenerNotifier({required Stream<AuthState> stream}) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
