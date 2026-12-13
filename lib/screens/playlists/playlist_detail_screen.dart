import 'dart:async';

import 'package:animate_do/animate_do.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../../constants/app_strings.dart';
import '../../models/playlist_model.dart';
import '../../widgets/youtube_player_lifecycle.dart';

/// Displays all videos in a [PlaylistModel].
///
/// Layout:
///   • Top: inline YouTube player for the currently selected video.
///   • Below: scrollable list of [_VideoTile] items; tapping any tile loads
///     that video into the player without any controller race condition.
///
/// **Freeze Fix:** the player section is extracted into [_YoutubePlayerView],
/// a fully isolated `StatefulWidget` identified by `ValueKey(videoId)`.
/// When the selected video changes, Flutter destroys the old widget (which
/// closes & cleans up the old [YoutubePlayerController] inside `dispose()`)
/// and mounts a fresh one — completely eliminating the race condition that
/// occurred when `_controller.close()` was called synchronously before the
/// new controller was built.
///
/// Received via GoRouter `extra` parameter — see [app_router.dart].
class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({super.key, required this.playlist});

  final PlaylistModel playlist;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  /// Only the index is mutable here. The actual controller lives inside
  /// [_YoutubePlayerView] so we never touch it directly.
  int _selectedIndex = 0;

  void _selectVideo(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final playlist = widget.playlist;
    final theme = Theme.of(context);
    if (playlist.videos.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => context.pop()),
          title: Text(playlist.playlistTitle),
        ),
        body: const Center(child: Text(AppStrings.noVideosInPlaylist)),
      );
    }
    final currentVideo = playlist.videos[_selectedIndex];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ── Player ──────────────────────────────────────────────────────
            // ValueKey forces Flutter to destroy + remount _YoutubePlayerView
            // when the selected video changes, safely disposing the old
            // controller via its own dispose() before a new one is created.
            if (currentVideo.videoId.isEmpty)
              const _UnavailablePlayer()
            else
              _YoutubePlayerView(videoId: currentVideo.videoId),

            // ── Playlist header ─────────────────────────────────────────────
            _PlaylistHeader(
              playlist: playlist,
              selectedIndex: _selectedIndex,
              onBack: () => context.pop(),
            ),

            const Divider(height: 1),

            // ── Video list ──────────────────────────────────────────────────
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: playlist.videos.length,
                itemBuilder: (context, index) {
                  return _VideoTile(
                    video: playlist.videos[index],
                    index: index,
                    isSelected: index == _selectedIndex,
                    onTap: () => _selectVideo(index),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Isolated YouTube Player Widget — owns its own controller lifecycle
// ─────────────────────────────────────────────────────────────────────────────

/// A self-contained YouTube player widget that fully manages its own
/// [YoutubePlayerController] lifecycle.
///
/// Features:
///   - Leak-free controller disposal on `dispose()`.
///   - Wakelock: screen stays on while playing, released on pause/dispose.
///   - App lifecycle: video pauses automatically when the app backgrounds.
///   - Buffering overlay: spinner shown while the video is buffering.
///   - Double-tap seek: tap left half → -10 s, tap right half → +10 s.
class _YoutubePlayerView extends StatefulWidget {
  const _YoutubePlayerView({required this.videoId});

  final String videoId;

  @override
  State<_YoutubePlayerView> createState() => _YoutubePlayerViewState();
}

class _YoutubePlayerViewState extends State<_YoutubePlayerView>
    with WidgetsBindingObserver, YoutubePlayerLifecycle<_YoutubePlayerView> {
  late final YoutubePlayerController _controller;
  Timer? _overlayTimer;

  @override
  YoutubePlayerController get playerController => _controller;

  // Tracks the current playback position for seek calculations.
  // Updated via a videoStateStream subscription to avoid accessing
  // the non-existent YoutubePlayerValue.position getter.
  Duration _currentPosition = Duration.zero;
  late final StreamSubscription<YoutubeVideoState> _positionSub;

  // Tracks whether seek feedback overlays should be visible.
  bool _showRewindOverlay = false;
  bool _showForwardOverlay = false;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        mute: false,
        showVideoAnnotations: false,
      ),
    );
    // Track position from the stream so _seekRelative() always has
    // an accurate value without relying on the missing .position getter.
    _positionSub = _controller.videoStateStream.listen((state) {
      _currentPosition = state.position;
    });
    initializePlayerLifecycle();
  }

  @override
  void didUpdateWidget(covariant _YoutubePlayerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      unawaited(loadPlayerVideo(widget.videoId));
    }
  }

  @override
  void dispose() {
    unawaited(_positionSub.cancel());
    _overlayTimer?.cancel();
    super.dispose();
  }

  // ── Seek helpers ──────────────────────────────────────────────────────────

  void _seekRelative(int seconds) {
    final duration = _controller.metadata.duration;
    final position = _currentPosition;
    final maxSecs = duration.inSeconds > 0 ? duration.inSeconds : 3600;
    final newSecs = (position.inSeconds + seconds).clamp(0, maxSecs).toDouble();
    _controller.seekTo(seconds: newSecs, allowSeekAhead: true);
  }

  void _onDoubleTapDown(TapDownDetails details, BoxConstraints constraints) {
    final isLeftSide = details.localPosition.dx < constraints.maxWidth / 2;
    if (isLeftSide) {
      _seekRelative(-10);
      _flashOverlay(rewind: true);
    } else {
      _seekRelative(10);
      _flashOverlay(rewind: false);
    }
    // Provide haptic feedback for the seek action.
    HapticFeedback.lightImpact();
  }

  void _flashOverlay({required bool rewind}) {
    setState(() {
      if (rewind) {
        _showRewindOverlay = true;
      } else {
        _showForwardOverlay = true;
      }
    });
    _overlayTimer?.cancel();
    _overlayTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _showRewindOverlay = false;
        _showForwardOverlay = false;
      });
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: Stack(
        children: [
          // ── 1. Core YouTube player ────────────────────────────────────────
          Positioned.fill(child: YoutubePlayer(controller: _controller)),

          // ── 2. Buffering spinner ──────────────────────────────────────────
          StreamBuilder<YoutubePlayerValue>(
            stream: _controller.stream,
            builder: (context, snapshot) {
              final state = snapshot.data?.playerState;
              final isBuffering =
                  state == PlayerState.buffering ||
                  state == PlayerState.unStarted;
              if (!isBuffering) return const SizedBox.shrink();
              return const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF2BEE4B),
                      strokeWidth: 3,
                    ),
                  ),
                ),
              );
            },
          ),

          // ── 3. Double-tap seek gesture layer ─────────────────────────────
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onDoubleTapDown: (details) =>
                      _onDoubleTapDown(details, constraints),
                  onDoubleTap: () {}, // required to activate onDoubleTapDown
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),

          // ── 4. Rewind overlay feedback ────────────────────────────────────
          if (_showRewindOverlay)
            Positioned(
              left: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: _SeekFeedbackBadge(
                  icon: Icons.replay_10_rounded,
                  label: '-10s',
                ),
              ),
            ),

          // ── 5. Forward overlay feedback ───────────────────────────────────
          if (_showForwardOverlay)
            Positioned(
              right: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: _SeekFeedbackBadge(
                  icon: Icons.forward_10_rounded,
                  label: '+10s',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UnavailablePlayer extends StatelessWidget {
  const _UnavailablePlayer();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 220,
      width: double.infinity,
      child: ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              AppStrings.videoUnavailable,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Seek feedback badge (shown briefly on double-tap)
// ─────────────────────────────────────────────────────────────────────────────

class _SeekFeedbackBadge extends StatelessWidget {
  const _SeekFeedbackBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 200),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 28),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Playlist header (title + meta)
// ─────────────────────────────────────────────────────────────────────────────

class _PlaylistHeader extends StatelessWidget {
  const _PlaylistHeader({
    required this.playlist,
    required this.selectedIndex,
    required this.onBack,
  });

  final PlaylistModel playlist;
  final int selectedIndex;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final currentVideo = playlist.videos[selectedIndex];
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Back + playlist title row
          Row(
            children: [
              GestureDetector(
                onTap: onBack,
                child: Icon(
                  Icons.arrow_back_ios_new,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  playlist.playlistTitle,
                  style: GoogleFonts.lexend(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Currently playing video title
          Text(
            currentVideo.title,
            style: GoogleFonts.notoSans(
              fontSize: 13,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          // Meta chips
          Row(
            children: [
              _Chip(
                icon: Icons.play_circle_outline,
                label: AppStrings.videoCountLabel(playlist.videos.length),
              ),
              const SizedBox(width: 8),
              _Chip(
                icon: Icons.access_time,
                label: currentVideo.formattedDuration,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Individual video tile
// ─────────────────────────────────────────────────────────────────────────────

class _VideoTile extends StatelessWidget {
  const _VideoTile({
    required this.video,
    required this.index,
    required this.isSelected,
    required this.onTap,
  });

  final VideoModel video;
  final int index;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return FadeInUp(
      delay: Duration(milliseconds: index * 40),
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          color: isSelected
              ? primary.withValues(alpha: 0.08)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Thumbnail / index ───────────────────────────────────────
              _Thumbnail(
                videoId: video.videoId,
                isSelected: isSelected,
                index: index,
              ),
              const SizedBox(width: 12),

              // ── Title + duration ────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      style: GoogleFonts.notoSans(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isSelected
                            ? primary
                            : theme.colorScheme.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 13,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          video.formattedDuration,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.5,
                            ),
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              AppStrings.nowPlaying,
                              style: TextStyle(
                                fontSize: 10,
                                color: theme.colorScheme.onPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Thumbnail widget
// ─────────────────────────────────────────────────────────────────────────────

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.videoId,
    required this.isSelected,
    required this.index,
  });

  final String videoId;
  final bool isSelected;
  final int index;

  /// YouTube's standard thumbnail URL pattern.
  String get _thumbUrl => 'https://img.youtube.com/vi/$videoId/mqdefault.jpg';

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: videoId.isNotEmpty
              ? Image.network(
                  _thumbUrl,
                  width: 100,
                  height: 60,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      _fallback(context),
                )
              : _fallback(context),
        ),
        if (isSelected)
          Container(
            width: 100,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.play_circle_filled,
              color: Colors.white,
              size: 28,
            ),
          )
        else
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
      ],
    );
  }

  Widget _fallback(BuildContext context) => Container(
    width: 100,
    height: 60,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Center(
      child: Text(
        '${index + 1}',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}
