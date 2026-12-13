import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  static const _keyThemeType = 'theme_type';
  static const _keyIsDarkMode = 'is_dark_mode';
  static const _keyNotifications = 'notifications_enabled';
  static const _keyDownloadOffline = 'download_offline_enabled';

  SettingsCubit({required SharedPreferences preferences})
    : _preferences = preferences,
      super(const SettingsState());

  final SharedPreferences _preferences;
  Future<void> _persistQueue = Future.value();

  void loadSettings() {
    final themeName = _preferences.getString(_keyThemeType);
    final themeType = themeName == AppThemeType.modernGreen.toString()
        ? AppThemeType.modernGreen
        : AppThemeType.classicBlue;
    final brightness = _preferences.getBool(_keyIsDarkMode) == true
        ? Brightness.dark
        : Brightness.light;

    emit(
      SettingsState(
        themeType: themeType,
        brightness: brightness,
        notificationsEnabled: _preferences.getBool(_keyNotifications) ?? true,
        downloadOfflineEnabled:
            _preferences.getBool(_keyDownloadOffline) ?? false,
      ),
    );
  }

  Future<void> setTheme(AppThemeType type) {
    if (state.themeType == type) return _persistQueue;
    final next = state.copyWith(themeType: type);
    emit(next);
    return _queueSave(next);
  }

  Future<void> toggleBrightness() {
    final next = state.copyWith(
      brightness: state.brightness == Brightness.light
          ? Brightness.dark
          : Brightness.light,
    );
    emit(next);
    return _queueSave(next);
  }

  Future<void> toggleNotifications() {
    final next = state.copyWith(
      notificationsEnabled: !state.notificationsEnabled,
    );
    emit(next);
    return _queueSave(next);
  }

  Future<void> toggleDownloadOffline() {
    final next = state.copyWith(
      downloadOfflineEnabled: !state.downloadOfflineEnabled,
    );
    emit(next);
    return _queueSave(next);
  }

  Future<void> _queueSave(SettingsState settings) {
    _persistQueue = _persistQueue
        .then((_) async {
          await _preferences.setString(
            _keyThemeType,
            settings.themeType.toString(),
          );
          await _preferences.setBool(
            _keyIsDarkMode,
            settings.brightness == Brightness.dark,
          );
          await _preferences.setBool(
            _keyNotifications,
            settings.notificationsEnabled,
          );
          await _preferences.setBool(
            _keyDownloadOffline,
            settings.downloadOfflineEnabled,
          );
        })
        .catchError((Object error, StackTrace stackTrace) {
          debugPrint('[SettingsCubit] Persistence failed: $error\n$stackTrace');
        });
    return _persistQueue;
  }
}
