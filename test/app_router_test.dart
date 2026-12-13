import 'package:flutter_test/flutter_test.dart';
import 'package:resala/blocs/auth/auth_bloc.dart';
import 'package:resala/router/app_router.dart';
import 'package:resala/router/app_routes.dart';

import 'fakes.dart';

void main() {
  test('unauthenticated users are redirected to welcome', () {
    final location = redirectForAuthState(
      authState: const Unauthenticated(),
      location: AppRoutes.settings,
    );
    expect(location, AppRoutes.welcome);
  });

  test('transient failures do not force a sign-out redirect', () {
    final location = redirectForAuthState(
      authState: const AuthFailure('error'),
      location: AppRoutes.settings,
    );
    expect(location, isNull);
  });

  test('incomplete profiles stay in the registration flow', () {
    final location = redirectForAuthState(
      authState: const ProfileIncomplete(uid: 'uid'),
      location: AppRoutes.dashboard,
    );
    expect(location, AppRoutes.completeProfile);
  });

  test('authenticated users leave auth pages for the dashboard', () {
    final location = redirectForAuthState(
      authState: Authenticated(testUser()),
      location: AppRoutes.welcome,
    );
    expect(location, AppRoutes.dashboard);
  });
}
