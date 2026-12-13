import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

mixin YoutubePlayerLifecycle<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  YoutubePlayerController get playerController;

  StreamSubscription<YoutubePlayerValue>? _playerSubscription;
  AppLifecycleState? _appLifecycleState;
  bool _wakelockRequested = false;
  bool _playerDisposed = false;

  void initializePlayerLifecycle() {
    WidgetsBinding.instance.addObserver(this);
    _playerSubscription = playerController.stream.listen(
      (value) => _syncWakelock(value.playerState),
    );
    _syncWakelock(playerController.value.playerState);
  }

  Future<void> pausePlayer() async {
    await playerController.pauseVideo();
    await _setWakelock(false);
  }

  Future<void> loadPlayerVideo(String videoId) async {
    try {
      await playerController.loadVideoById(videoId: videoId);
    } catch (error, stackTrace) {
      debugPrint(
        '[YoutubePlayerLifecycle] Video load failed: $error\n$stackTrace',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appLifecycleState = state;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(playerController.pauseVideo());
    }
    _syncWakelock(playerController.value.playerState);
  }

  void _syncWakelock(PlayerState playerState) {
    final isForeground =
        _appLifecycleState != AppLifecycleState.inactive &&
        _appLifecycleState != AppLifecycleState.paused;
    final shouldEnable =
        !_playerDisposed && isForeground && playerState == PlayerState.playing;
    unawaited(_setWakelock(shouldEnable));
  }

  Future<void> _setWakelock(bool enabled) async {
    if (_wakelockRequested == enabled) return;
    _wakelockRequested = enabled;
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[YoutubePlayerLifecycle] Wakelock failed: $error\n$stackTrace',
      );
    }
  }

  @override
  void dispose() {
    _playerDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_playerSubscription?.cancel());
    unawaited(_setWakelock(false));
    unawaited(_closePlayer());
    super.dispose();
  }

  Future<void> _closePlayer() async {
    try {
      await playerController.close();
    } catch (error, stackTrace) {
      debugPrint('[YoutubePlayerLifecycle] Close failed: $error\n$stackTrace');
    }
    try {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    } catch (error, stackTrace) {
      debugPrint(
        '[YoutubePlayerLifecycle] Orientation reset failed: $error\n$stackTrace',
      );
    }
  }
}
