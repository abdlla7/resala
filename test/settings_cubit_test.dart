import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resala/blocs/settings/settings_cubit.dart';
import 'package:resala/blocs/settings/settings_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads persisted settings', () async {
    SharedPreferences.setMockInitialValues({
      'theme_type': AppThemeType.modernGreen.toString(),
      'is_dark_mode': true,
      'notifications_enabled': false,
      'download_offline_enabled': true,
    });
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences: preferences);

    cubit.loadSettings();

    expect(cubit.state.themeType, AppThemeType.modernGreen);
    expect(cubit.state.brightness, Brightness.dark);
    expect(cubit.state.notificationsEnabled, isFalse);
    expect(cubit.state.downloadOfflineEnabled, isTrue);
    await cubit.close();
  });

  test('rapid changes persist in emission order', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences: preferences)..loadSettings();

    await Future.wait([
      cubit.toggleBrightness(),
      cubit.toggleBrightness(),
      cubit.toggleBrightness(),
      cubit.setTheme(AppThemeType.modernGreen),
      cubit.toggleNotifications(),
      cubit.toggleDownloadOffline(),
    ]);

    expect(preferences.getBool('is_dark_mode'), isTrue);
    expect(
      preferences.getString('theme_type'),
      AppThemeType.modernGreen.toString(),
    );
    expect(preferences.getBool('notifications_enabled'), isFalse);
    expect(preferences.getBool('download_offline_enabled'), isTrue);
    await cubit.close();
  });
}
