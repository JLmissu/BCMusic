import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_controller.dart';
import 'app_theme.dart';
import 'lyrics.dart';
import 'models.dart';
import 'track_actions.dart';
import 'track_widgets.dart';

Rect? _measureMiniPlayerRect(
  BuildContext cardContext,
  NavigatorState navigator,
) {
  final cardBox = cardContext.findRenderObject() as RenderBox?;
  final navBox = navigator.context.findRenderObject() as RenderBox?;
  if (cardBox == null ||
      navBox == null ||
      !cardBox.hasSize ||
      !navBox.hasSize) {
    return null;
  }
  final topLeft = cardBox.localToGlobal(Offset.zero, ancestor: navBox);
  return topLeft & cardBox.size;
}

Rect _clampSourceRect(Rect? rawSource, Size viewport) {
  final fallback = Rect.fromLTWH(
    10,
    math.max(0.0, viewport.height - 146),
    math.max(120.0, viewport.width - 20),
    66,
  );
  final source = rawSource ?? fallback;
  final width = source.width.clamp(80.0, viewport.width).toDouble();
  final height = source.height.clamp(48.0, viewport.height).toDouble();
  final left = source.left
      .clamp(0.0, math.max(0.0, viewport.width - width))
      .toDouble();
  final top = source.top
      .clamp(0.0, math.max(0.0, viewport.height - height))
      .toDouble();
  return Rect.fromLTWH(left, top, width, height);
}

class _SymmetricCurvedBuilder extends StatefulWidget {
  const _SymmetricCurvedBuilder({
    required this.animation,
    required this.curve,
    required this.builder,
    this.child,
  });

  final Animation<double> animation;
  final Curve curve;
  final Widget Function(
    BuildContext context,
    Animation<double> curvedAnimation,
    Widget? child,
  ) builder;
  final Widget? child;

  @override
  State<_SymmetricCurvedBuilder> createState() =>
      _SymmetricCurvedBuilderState();
}

class _SymmetricCurvedBuilderState extends State<_SymmetricCurvedBuilder> {
  late CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    _curved = _createCurved();
  }

  CurvedAnimation _createCurved() => CurvedAnimation(
    parent: widget.animation,
    curve: widget.curve,
    reverseCurve: widget.curve.flipped,
  );

  @override
  void didUpdateWidget(covariant _SymmetricCurvedBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation ||
        widget.curve != oldWidget.curve) {
      _curved.dispose();
      _curved = _createCurved();
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _curved, widget.child);
}

class PlayerControls extends StatelessWidget {
  const PlayerControls({
    super.key,
    required this.controller,
    required this.onAddToPlaylist,
    required this.onDownload,
  });
  final MusicController controller;
  final ValueChanged<OfflineTrack> onAddToPlaylist;
  final ValueChanged<String> onDownload;

  void _openNowPlaying(BuildContext cardContext) {
    final navigator = Navigator.of(cardContext);
    final sourceRect = _measureMiniPlayerRect(cardContext, navigator);
    final disableAnimations = MediaQuery.disableAnimationsOf(cardContext);
    navigator.push<void>(
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        opaque: true,
        transitionDuration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 280),
        reverseTransitionDuration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => _NowPlaying(
          controller: controller,
          onAddToPlaylist: onAddToPlaylist,
          onDownload: onDownload,
        ),
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context) ||
              animation.status == AnimationStatus.completed) {
            return child;
          }
          final palette = context.palette;
          final light = Theme.of(context).brightness == Brightness.light;
          return _SymmetricCurvedBuilder(
            animation: animation,
            curve: Curves.easeOutCubic,
            child: child,
            builder: (context, curved, innerChild) => AnimatedBuilder(
              animation: curved,
              child: innerChild,
              builder: (context, routeChild) {
                final t = curved.value.clamp(0.0, 1.0);
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final fullRect = Offset.zero & constraints.biggest;
                    final safeSource = _clampSourceRect(
                      sourceRect,
                      constraints.biggest,
                    );
                    final rect = Rect.lerp(safeSource, fullRect, t)!;
                    final radius = 17.0 * (1.0 - t);
                    final contentOpacity = ((t - 0.12) / 0.45).clamp(0.0, 1.0);
                    final miniOpacity = ((0.35 - t) / 0.35).clamp(0.0, 1.0);
                    final containerOpacity = (t / 0.12).clamp(0.0, 1.0);
                    final surfaceColor = Color.lerp(
                      light ? palette.surface : const Color(0xff14151a),
                      const Color(0xff09090b),
                      t,
                    )!;
                    final borderColor = Color.lerp(
                      light ? palette.border : const Color(0x24ffffff),
                      Colors.transparent,
                      t,
                    )!;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        IgnorePointer(
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.48 * t),
                          ),
                        ),
                        Positioned.fromRect(
                          rect: rect,
                          child: Opacity(
                            opacity: containerOpacity,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(radius),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: surfaceColor,
                                  borderRadius: BorderRadius.circular(radius),
                                  border: borderColor.a > 0
                                      ? Border.all(color: borderColor)
                                      : null,
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Opacity(
                                      opacity: contentOpacity,
                                      child: FittedBox(
                                        fit: BoxFit.fitWidth,
                                        alignment: Alignment.topCenter,
                                        child: SizedBox(
                                          width: fullRect.width,
                                          height: fullRect.height,
                                          child: routeChild,
                                        ),
                                      ),
                                    ),
                                    if (miniOpacity > 0)
                                      Opacity(
                                        opacity: miniOpacity,
                                        child: IgnorePointer(
                                          child: ExcludeSemantics(
                                            child: Material(
                                              type: MaterialType.transparency,
                                              child: Align(
                                                alignment: Alignment.topCenter,
                                                child: FittedBox(
                                                  fit: BoxFit.fitWidth,
                                                  alignment:
                                                      Alignment.topCenter,
                                                  child: SizedBox(
                                                    width: safeSource.width,
                                                    child: _buildMiniCardBody(
                                                      context,
                                                      interactive: false,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildMiniCardBody(
    BuildContext context, {
    required bool interactive,
    VoidCallback? onOpen,
  }) {
    final playback = controller.playback;
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final track = controller.currentTrack;
    final sourceItem = controller.currentSourceItem;
    final trackRow = Row(
      children: [
        TrackArtwork(
          path: track?.artworkPath,
          url: playback.offline
              ? null
              : (track?.artworkUrl ?? sourceItem?.artworkUrl),
          size: 42,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track?.title ?? sourceItem?.title ?? 'Đang phát',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                playback.error ??
                    () {
                      final artist = track?.artist ?? sourceItem?.artist ?? '';
                      final status = playback.offline ? 'Đã tải' : 'Trực tuyến';
                      return artist.isEmpty ? status : '$artist · $status';
                    }(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: playback.error == null
                      ? palette.muted
                      : Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Slim monochrome Graphite top progress bar matching web player bar.
        ValueListenableBuilder<PlaybackProgress>(
          valueListenable: controller.playbackProgress,
          builder: (context, progress, _) {
            final durMs = progress.durationMs > 0
                ? progress.durationMs
                : playback.durationMs;
            final posMs = progress.positionMs > 0 || playback.positionMs == 0
                ? progress.positionMs
                : playback.positionMs;
            final fraction = durMs > 0
                ? (posMs / durMs).clamp(0.02, 1.0)
                : 0.05;
            return Container(
              height: 2,
              width: double.infinity,
              color: light ? palette.border : const Color(0x18ffffff),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fraction,
                child: ColoredBox(
                  color: light ? palette.action : Colors.white,
                  child: const SizedBox.expand(),
                ),
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
          child: Row(
            children: [
              Expanded(
                child: interactive
                    ? InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onOpen,
                        child: trackRow,
                      )
                    : trackRow,
              ),
              IconButton(
                tooltip: interactive
                    ? (playback.isPlaying ? 'Tạm dừng' : 'Phát nhạc')
                    : null,
                onPressed: interactive ? controller.togglePlay : null,
                icon: Icon(
                  playback.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 26,
                  color: light ? palette.action : Colors.white,
                ),
              ),
              IconButton(
                tooltip: interactive ? 'Bài tiếp' : null,
                onPressed: interactive && controller.canSkip(1)
                    ? () => controller.skip(1)
                    : null,
                color: light ? palette.action : const Color(0xffd4d4d8),
                icon: const Icon(
                  Icons.skip_next_rounded,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final isLandscape = isLandscapeLayout(MediaQuery.sizeOf(context));

    return Builder(
      builder: (cardContext) => LiquidGlassCard(
        borderRadius: isLandscape ? 0 : 17,
        gradient: (light || palette.customWallpaper)
            ? palette.surfaceGradient
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xe6111217),
                  Color(0xf00b0c10),
                  Color(0xe80e0f14),
                ],
              ),
        borderColor: (light || palette.customWallpaper)
            ? palette.border
            : const Color(0x22ffffff),
        child: isLandscape
            ? _WebPlayerBar(
                controller: controller,
                inNowPlaying: false,
                onToggleNowPlaying: () => _openNowPlaying(cardContext),
                onOpenSleepTimer: () =>
                    _showSleepTimerSheet(cardContext, controller),
              )
            : _buildMiniCardBody(
                cardContext,
                interactive: true,
                onOpen: () => _openNowPlaying(cardContext),
              ),
      ),
    );
  }
}

/// Shared web-style full-width bottom player bar used in both landscape
/// AppShell and landscape Now Playing (matching web `Player.js`).
class _WebPlayerBar extends StatefulWidget {
  const _WebPlayerBar({
    required this.controller,
    required this.inNowPlaying,
    required this.onToggleNowPlaying,
    this.onOpenSleepTimer,
  });

  final MusicController controller;
  final bool inNowPlaying;
  final VoidCallback onToggleNowPlaying;
  final VoidCallback? onOpenSleepTimer;

  @override
  State<_WebPlayerBar> createState() => _WebPlayerBarState();
}

class _WebPlayerBarState extends State<_WebPlayerBar> {
  double? _dragVolume;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final playback = controller.playback;
    final palette = context.palette;
    final darkBar = widget.inNowPlaying ||
        Theme.of(context).brightness == Brightness.dark;
    final fg = darkBar ? Colors.white : palette.text;
    final muted = darkBar ? const Color(0xffa1a1aa) : palette.muted;
    final playBg = darkBar ? Colors.white : palette.action;
    final playFg = darkBar ? const Color(0xff09090b) : palette.onAction;
    final track = controller.currentTrack;
    final sourceItem = controller.currentSourceItem;
    final title = track?.title ?? sourceItem?.title ?? 'Đang phát';
    final artist = track?.artist ?? sourceItem?.artist ?? '';
    final artworkUrl = playback.offline
        ? track?.artworkUrl
        : (track?.artworkUrl ?? sourceItem?.artworkUrl);
    final preferences = controller.snapshot.preferences;
    final volume = (_dragVolume ?? preferences.volume.toDouble()).clamp(0.0, 100.0);
    final viewportWidth = MediaQuery.sizeOf(context).width;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Full-width top interactive scrub bar matching `.player-progress-top`.
        ValueListenableBuilder<PlaybackProgress>(
          valueListenable: controller.playbackProgress,
          builder: (context, progress, _) {
            final durMs = progress.durationMs > 0
                ? progress.durationMs
                : playback.durationMs;
            final posMs = progress.positionMs > 0 || playback.positionMs == 0
                ? progress.positionMs
                : playback.positionMs;
            final fraction = durMs > 0 ? (posMs / durMs).clamp(0.0, 1.0) : 0.0;
            return LayoutBuilder(
              builder: (context, constraints) {
                void seekAt(double dx) {
                  if (durMs <= 0 || constraints.maxWidth <= 0) return;
                  final pct = (dx / constraints.maxWidth).clamp(0.0, 1.0);
                  controller.seek((durMs * pct).round());
                }

                return Semantics(
                  slider: true,
                  label: 'Thanh tiến trình phát nhạc',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => seekAt(d.localPosition.dx),
                    onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
                    child: SizedBox(
                      height: 18,
                      width: double.infinity,
                      child: Align(
                        alignment: Alignment.center,
                        child: Container(
                          height: 3,
                          width: double.infinity,
                          color: darkBar
                              ? const Color(0x22ffffff)
                              : palette.border,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: fraction,
                            child: ColoredBox(
                              color: playBg,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 14, 8),
          child: Row(
            children: [
              // Left: Cover + Title + Artist + Favorite
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    Flexible(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onToggleNowPlaying,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TrackArtwork(
                                  path: track?.artworkPath,
                                  url: artworkUrl,
                                  size: 42,
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: fg,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        playback.error ??
                                            (artist.isEmpty
                                                ? (playback.offline
                                                      ? 'Đã tải'
                                                      : 'BCMusic')
                                                : artist),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: playback.error == null
                                              ? muted
                                              : Theme.of(
                                                  context,
                                                ).colorScheme.error,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (viewportWidth >= 700)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: controller.isLiked(track)
                            ? 'Bỏ thích'
                            : 'Yêu thích',
                        isSelected: controller.isLiked(track),
                        onPressed: track == null || controller.savingFavorite
                            ? null
                            : () async {
                                if (!await controller.toggleLiked(track) &&
                                    context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Chưa cập nhật được bài yêu thích. Hãy thử lại.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: Icon(
                          Icons.favorite_border_rounded,
                          size: 18,
                          color: muted,
                        ),
                        selectedIcon: const Icon(
                          Icons.favorite_rounded,
                          size: 18,
                          color: Color(0xffff4d6d),
                        ),
                      ),
                  ],
                ),
              ),

              // Center: Shuffle, Prev, Circular Play/Pause, Next, Repeat
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: controller.shuffle
                          ? 'Tắt trộn bài'
                          : 'Bật trộn bài',
                      onPressed: controller.toggleShuffle,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        size: 18,
                        color: controller.shuffle ? fg : muted,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Bài trước',
                      onPressed: controller.canSkip(-1)
                          ? () => controller.skip(-1)
                          : null,
                      icon: Icon(
                        Icons.skip_previous_rounded,
                        size: 22,
                        color: fg,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Semantics(
                      button: true,
                      label: playback.isPlaying ? 'Tạm dừng' : 'Phát nhạc',
                      child: Tooltip(
                        message: playback.isPlaying ? 'Tạm dừng' : 'Phát nhạc',
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: controller.togglePlay,
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: playBg,
                                  ),
                                  child: Icon(
                                    playback.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 23,
                                    color: playFg,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Bài tiếp',
                      onPressed: controller.canSkip(1)
                          ? () => controller.skip(1)
                          : null,
                      icon: Icon(
                        Icons.skip_next_rounded,
                        size: 22,
                        color: fg,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: switch (controller.repeatMode) {
                        'one' => 'Lặp lại: 1 bài',
                        'all' => 'Lặp lại: Tất cả',
                        _ => 'Lặp lại: Tắt',
                      },
                      onPressed: controller.cycleRepeatMode,
                      icon: Icon(
                        controller.repeatMode == 'one'
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        size: 18,
                        color: controller.repeatMode != 'off' ? fg : muted,
                      ),
                    ),
                  ],
                ),
              ),

              // Right: Timestamp, Sleep Timer, Volume slider, Expand/Collapse
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (viewportWidth >= 740)
                      Flexible(
                        child: ValueListenableBuilder<PlaybackProgress>(
                          valueListenable: controller.playbackProgress,
                          builder: (context, progress, _) {
                            final durMs = progress.durationMs > 0
                                ? progress.durationMs
                                : playback.durationMs;
                            final posMs =
                                progress.positionMs > 0 ||
                                    playback.positionMs == 0
                                ? progress.positionMs
                                : playback.positionMs;
                            return Text(
                              '${formatTime(posMs)} / ${formatTime(durMs)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    if (viewportWidth >= 840 &&
                        widget.onOpenSleepTimer != null) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Hẹn giờ ngủ',
                        onPressed: widget.onOpenSleepTimer,
                        icon: Icon(
                          controller.sleepTimerActive
                              ? Icons.timer_rounded
                              : Icons.timer_outlined,
                          size: 18,
                          color: controller.sleepTimerActive ? fg : muted,
                        ),
                      ),
                    ],
                    if (viewportWidth >= 960) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.volume_up_rounded, size: 17, color: muted),
                      SizedBox(
                        width: 84,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2.5,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 4.5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                            activeTrackColor: fg,
                            inactiveTrackColor: darkBar
                                ? const Color(0x28ffffff)
                                : palette.border,
                            thumbColor: fg,
                          ),
                          child: Slider(
                            value: volume,
                            max: 100,
                            onChanged: (v) => setState(() => _dragVolume = v),
                            onChangeEnd: (v) async {
                              await controller.updatePreferences({
                                'volume': v.round(),
                              });
                              if (mounted) setState(() => _dragVolume = null);
                            },
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 2),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: widget.inNowPlaying
                          ? 'Đóng trình phát'
                          : 'Mở trình phát',
                      onPressed: widget.onToggleNowPlaying,
                      icon: Icon(
                        widget.inNowPlaying
                            ? Icons.close_rounded
                            : Icons.article_outlined,
                        size: 19,
                        color: widget.inNowPlaying ? fg : muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NowPlaying extends StatefulWidget {
  const _NowPlaying({
    required this.controller,
    required this.onAddToPlaylist,
    required this.onDownload,
  });
  final MusicController controller;
  final ValueChanged<OfflineTrack> onAddToPlaylist;
  final ValueChanged<String> onDownload;
  @override
  State<_NowPlaying> createState() => _NowPlayingState();
}

class _NowPlayingState extends State<_NowPlaying> {
  double? _drag, _volume;
  // 0: Đang phát, 1: Danh sách chờ, 2: Lời bài hát (chuẩn Trio Tabs trong App.tsx)
  int _panel = 0;
  int _panelDirection = 1;
  bool _landscapeInitialized = false;

  void _selectPanel(int next) {
    if (_panel == next) return;
    setState(() {
      _panelDirection = next > _panel ? 1 : -1;
      _panel = next;
    });
  }

  LyricsRepository get _lyricsRepo => widget.controller.lyricsRepository;
  LyricsData? _lyrics;
  bool _loadingLyrics = false;
  String? _loadedLyricsTrackId;
  bool _loadedLyricsDurationKnown = false;
  final ScrollController _lyricsScroll = ScrollController();
  final Map<int, GlobalKey> _lyricLineKeys = {};
  int _lastActiveLyric = -1;
  bool _userScrollingLyrics = false;
  Timer? _userScrollResumeTimer;
  double _dismissDragDy = 0;

  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.refreshFavorites());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_landscapeInitialized) {
      _landscapeInitialized = true;
      if (isLandscapeLayout(MediaQuery.sizeOf(context)) && _panel == 0) {
        _panel = 2;
      }
    }
  }

  void _scrollToLyricIndex(int index) {
    if (index < 0 || !_lyricsScroll.hasClients) return;
    final keyContext = _lyricLineKeys[index]?.currentContext;
    if (keyContext != null && keyContext.mounted) {
      Scrollable.ensureVisible(
        keyContext,
        alignment: 0.35,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    final maxExtent = _lyricsScroll.position.maxScrollExtent;
    final targetOffset = ((index * 56.0) - 110.0).clamp(0.0, maxExtent);
    _lyricsScroll.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _lyricsScroll.dispose();
    _userScrollResumeTimer?.cancel();
    super.dispose();
  }

  void _syncLyrics(
    String? trackId,
    String title,
    String artist,
    int durationMs,
  ) {
    if (trackId == null || trackId.isEmpty) {
      if (_loadedLyricsTrackId != null) {
        setState(() {
          _loadedLyricsTrackId = null;
          _loadedLyricsDurationKnown = false;
          _lyrics = null;
          _loadingLyrics = false;
        });
      }
      return;
    }
    if (_loadedLyricsTrackId == trackId) {
      if (!_loadedLyricsDurationKnown &&
          durationMs > 0 &&
          !_loadingLyrics &&
          _lyrics != null &&
          !_lyrics!.isSynced &&
          !_lyrics!.isInstrumental) {
        _loadedLyricsDurationKnown = true;
        _lyricsRepo
            .getLyrics(
              trackId: trackId,
              rawTitle: title,
              rawArtist: artist,
              durationMs: durationMs,
              forceRefresh: true,
            )
            .then((data) {
              if (mounted &&
                  _loadedLyricsTrackId == trackId &&
                  (data.hasLyrics || data.isInstrumental)) {
                setState(() => _lyrics = data);
              }
            })
            .catchError((_) {});
      }
      return;
    }
    _loadedLyricsTrackId = trackId;
    _loadedLyricsDurationKnown = durationMs > 0;
    _loadingLyrics = true;
    _lyrics = null;
    _lastActiveLyric = -1;
    _lyricLineKeys.clear();
    _lyricsRepo
        .getLyrics(
          trackId: trackId,
          rawTitle: title,
          rawArtist: artist,
          durationMs: durationMs,
        )
        .then((data) {
          if (mounted && _loadedLyricsTrackId == trackId) {
            setState(() {
              _lyrics = data;
              _loadingLyrics = false;
            });
          }
        })
        .catchError((_) {
          if (mounted && _loadedLyricsTrackId == trackId) {
            setState(() {
              _lyrics = LyricsData.empty;
              _loadingLyrics = false;
            });
          }
        });
  }

  Future<void> _openLyricsSearchSheet(
    BuildContext context,
    String trackId,
    String rawTitle,
    String rawArtist,
    int durationMs,
  ) async {
    final initial = resolveLyricsQuery(rawTitle, rawArtist);
    final picked = await showModalBottomSheet<({String title, String artist})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _LyricsSearchSheet(
        initialTitle: initial.title,
        initialArtist: initial.artist,
      ),
    );
    if (!mounted || picked == null) return;
    final isReset = picked.title.isEmpty && picked.artist.isEmpty;
    if (!isReset && (picked.title.isEmpty || picked.artist.isEmpty)) return;
    _userScrollResumeTimer?.cancel();
    setState(() {
      _loadingLyrics = true;
      _lastActiveLyric = -1;
      _userScrollingLyrics = false;
    });
    try {
      final data = await _lyricsRepo.getLyrics(
        trackId: trackId,
        rawTitle: rawTitle,
        rawArtist: rawArtist,
        durationMs: durationMs,
        customTitle: isReset ? null : picked.title,
        customArtist: isReset ? null : picked.artist,
        forceRefresh: true,
      );
      if (mounted && _loadedLyricsTrackId == trackId) {
        setState(() {
          _lyrics = data;
          _loadingLyrics = false;
        });
      }
    } catch (_) {
      if (mounted && _loadedLyricsTrackId == trackId) {
        setState(() {
          _lyrics = LyricsData.empty;
          _loadingLyrics = false;
        });
      }
    }
  }

  static const _tabTitles = ['Đang phát', 'Tiếp theo', 'Lời bài hát'];

  Widget _buildHeader(
    BuildContext context, {
    required OfflineTrack? track,
    required PlaybackQueueItem? sourceItem,
    required bool compact,
  }) => Row(
    children: [
      IconButton(
        tooltip: 'Thu nhỏ trình phát',
        onPressed: () => Navigator.pop(context),
        icon: Container(
          width: compact ? 34 : 38,
          height: compact ? 34 : 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x22ffffff),
            border: Border.all(color: const Color(0x26ffffff)),
          ),
          child: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 24,
            color: Colors.white,
          ),
        ),
      ),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'BCMusic',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: Colors.white,
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 2),
              Text(
                _tabTitles[_panel],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xffa1a1aa),
                ),
              ),
            ],
          ],
        ),
      ),
      IconButton(
        tooltip: 'Tùy chọn bài hát',
        onPressed: () =>
            _showActions(context, track, track?.sourceUrl ?? sourceItem?.url),
        icon: Container(
          width: compact ? 34 : 38,
          height: compact ? 34 : 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x22ffffff),
            border: Border.all(color: const Color(0x26ffffff)),
          ),
          child: const Icon(
            Icons.more_horiz_rounded,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    ],
  );

  /// Frosted tab-only pill rail matching web `.focus-player-tabs`.
  Widget _buildTabBar(bool disableAnimations, {bool compact = false}) {
    final rail = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0x52121318),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x26ffffff)),
      ),
      child: Row(
        children: [
          for (final (idx, label) in _tabTitles.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: _panel == idx,
                label: label,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _selectPanel(idx),
                    child: AnimatedContainer(
                      duration: disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      constraints: BoxConstraints(minHeight: compact ? 32 : 34),
                      alignment: Alignment.center,
                      padding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: compact ? 6 : 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: _panel == idx
                            ? Colors.white
                            : Colors.transparent,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: compact ? 11 : 12,
                          fontWeight: _panel == idx
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _panel == idx
                              ? const Color(0xff09090b)
                              : const Color(0xc8ffffff),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: disableAnimations
          ? rail
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: rail,
            ),
    );
  }

  Widget _buildScrubBar(
    BuildContext context,
    MusicController controller,
    PlaybackState player, {
    bool compact = false,
  }) => ValueListenableBuilder<PlaybackProgress>(
    valueListenable: controller.playbackProgress,
    builder: (context, progress, _) {
      final durMs = progress.durationMs > 0
          ? progress.durationMs
          : player.durationMs;
      final posMs = progress.positionMs > 0 || player.positionMs == 0
          ? progress.positionMs
          : player.positionMs;
      final maxDuration = math.max(1.0, durMs.toDouble());
      final sliderPos = (_drag ?? posMs.toDouble()).clamp(0.0, maxDuration);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: compact ? 3.2 : 4,
              thumbShape: RoundSliderThumbShape(
                enabledThumbRadius: compact ? 4.5 : 5.5,
              ),
              overlayShape: RoundSliderOverlayShape(
                overlayRadius: compact ? 12 : 14,
              ),
              activeTrackColor: Colors.white,
              inactiveTrackColor: const Color(0x2effffff),
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: sliderPos,
              max: maxDuration,
              semanticFormatterCallback: (value) => formatTime(value.toInt()),
              onChanged: durMs > 0
                  ? (value) => setState(() => _drag = value)
                  : null,
              onChangeEnd: (value) {
                controller.seek(value.toInt());
                setState(() => _drag = null);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatTime(sliderPos.toInt()),
                  style: const TextStyle(
                    color: Color(0xffa1a1aa),
                    fontSize: 11.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                if (!compact)
                  Text(
                    player.offline ? 'Đã tải' : 'Trực tuyến',
                    style: const TextStyle(
                      color: Color(0xffa1a1aa),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                Text(
                  '-${formatTime((durMs - sliderPos.toInt()).clamp(0, durMs))}',
                  style: const TextStyle(
                    color: Color(0xffa1a1aa),
                    fontSize: 11.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _buildFavoriteButton(
    BuildContext context,
    MusicController controller,
    OfflineTrack? track,
  ) => IconButton(
    tooltip: controller.isLiked(track) ? 'Bỏ thích' : 'Yêu thích',
    isSelected: controller.isLiked(track),
    onPressed: track == null || controller.savingFavorite
        ? null
        : () async {
            if (!await controller.toggleLiked(track) && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Chưa cập nhật được bài yêu thích. Hãy thử lại.',
                  ),
                ),
              );
            }
          },
    icon: const Icon(
      Icons.favorite_border_rounded,
      color: Color(0xffd4d4d8),
    ),
    selectedIcon: const Icon(
      Icons.favorite_rounded,
      color: Color(0xffff4d6d),
    ),
  );

  Widget _buildVolumeAndSpeedRow(
    BuildContext context,
    MusicController controller,
    AppPreferences preferences,
    double volume,
  ) => Row(
    children: [
      PopupMenuButton<double>(
        tooltip: 'Tốc độ phát',
        initialValue: preferences.speed,
        onSelected: (speed) => controller.updatePreferences({'speed': speed}),
        itemBuilder: (_) => [
          for (final speed in AppPreferences.speeds)
            PopupMenuItem(
              value: speed,
              child: Text(playbackSpeedLabel(speed)),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: const Color(0x18ffffff),
            border: Border.all(color: const Color(0x24ffffff)),
          ),
          child: Text(
            playbackSpeedLabel(preferences.speed),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      const Icon(
        Icons.volume_down_rounded,
        size: 19,
        color: Color(0xffa1a1aa),
      ),
      Expanded(
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
            activeTrackColor: Colors.white,
            inactiveTrackColor: const Color(0x28ffffff),
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: volume.clamp(0, 100),
            max: 100,
            semanticFormatterCallback: (value) =>
                'Âm lượng ${value.round()} phần trăm',
            onChanged: (value) => setState(() => _volume = value),
            onChangeEnd: (value) async {
              await controller.updatePreferences({'volume': value.round()});
              if (mounted) setState(() => _volume = null);
            },
          ),
        ),
      ),
      const Icon(
        Icons.volume_up_rounded,
        size: 19,
        color: Color(0xffa1a1aa),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final player = controller.playback;
      final track =
          player.track ??
          controller.tracks
              .where((item) => item.id == player.trackId)
              .firstOrNull;
      final queue = controller.sourceQueueItems;
      final queueIndex = controller.sourceQueueIndex;
      final sourceItem = queueIndex != null && queueIndex < queue.length
          ? queue[queueIndex]
          : null;
      final preferences = controller.snapshot.preferences;
      final volume = _volume ?? preferences.volume.toDouble();
      final title = track?.title ?? sourceItem?.title ?? 'Đang phát';
      final artist = track?.artist ?? sourceItem?.artist ?? '';
      final artworkUrl = track?.artworkUrl ?? sourceItem?.artworkUrl;
      final currentTrackId =
          track?.id ??
          (sourceItem != null ? 'source_${sourceItem.url.hashCode}' : null);
      final effectiveDurationMs =
          player.durationMs > 0 ? player.durationMs : (track?.durationMs ?? 0);
      _syncLyrics(currentTrackId, title, artist, effectiveDurationMs);

      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      final viewport = MediaQuery.sizeOf(context);
      final isLandscape = isLandscapeLayout(viewport);

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Theme(
          data: bcmusicTheme(),
          child: Scaffold(
            backgroundColor: const Color(0xff09090b),
            body: Stack(
              children: [
                Positioned.fill(
                  child: AppBackdrop(
                    preferences: preferences,
                    artworkPath: track?.artworkPath,
                    artworkUrl: artworkUrl,
                    forPlayer: true,
                  ),
                ),
                SafeArea(
                  child: isLandscape
                      ? _buildLandscapeLayout(
                          context,
                          controller: controller,
                          player: player,
                          track: track,
                          sourceItem: sourceItem,
                          title: title,
                          artist: artist,
                          artworkUrl: artworkUrl,
                          volume: volume,
                          preferences: preferences,
                          disableAnimations: disableAnimations,
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) => SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: math.max(0.0, constraints.maxHeight - 32),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onVerticalDragStart: (_) =>
                                        _dismissDragDy = 0,
                                    onVerticalDragUpdate: (details) {
                                      if (details.delta.dy > 0) {
                                        _dismissDragDy += details.delta.dy;
                                      }
                                    },
                                    onVerticalDragEnd: (details) {
                                      final velocity =
                                          details.primaryVelocity ?? 0;
                                      if (_dismissDragDy >= 72 ||
                                          velocity > 600) {
                                        Navigator.maybePop(context);
                                      }
                                      _dismissDragDy = 0;
                                    },
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Center(
                                          child: Container(
                                            width: 36,
                                            height: 4,
                                            margin: const EdgeInsets.only(
                                              bottom: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0x40ffffff),
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                          ),
                                        ),
                                        _buildHeader(
                                          context,
                                          track: track,
                                          sourceItem: sourceItem,
                                          compact: false,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _buildTabBar(disableAnimations),
                                  const SizedBox(height: 18),
                                  AnimatedSwitcher(
                                    duration: disableAnimations
                                        ? Duration.zero
                                        : const Duration(milliseconds: 220),
                                    switchInCurve: Curves.easeOutCubic,
                                    switchOutCurve: Curves.easeInCubic,
                                    transitionBuilder: (child, animation) {
                                      if (disableAnimations) return child;
                                      final isIncoming =
                                          child.key == ValueKey(_panel);
                                      final beginOffset = isIncoming
                                          ? Offset(0.08 * _panelDirection, 0)
                                          : Offset(-0.08 * _panelDirection, 0);
                                      return FadeTransition(
                                        opacity: animation,
                                        child: SlideTransition(
                                          position: Tween<Offset>(
                                            begin: beginOffset,
                                            end: Offset.zero,
                                          ).animate(animation),
                                          child: child,
                                        ),
                                      );
                                    },
                                    layoutBuilder:
                                        (currentChild, previousChildren) => Stack(
                                          alignment: Alignment.topCenter,
                                          children: [
                                            for (final previous in previousChildren)
                                              IgnorePointer(
                                                child: HeroMode(
                                                  enabled: false,
                                                  child: previous,
                                                ),
                                              ),
                                            ?currentChild,
                                          ],
                                        ),
                                    child: KeyedSubtree(
                                      key: ValueKey(_panel),
                                      child: switch (_panel) {
                                        0 => _buildNowPlayingMainView(
                                          context,
                                          constraints,
                                          controller,
                                          player,
                                          track,
                                          title,
                                          artist,
                                          artworkUrl,
                                          volume,
                                          preferences,
                                        ),
                                        1 => _buildNextQueuePanel(
                                          context,
                                          controller,
                                          player,
                                          track,
                                          title,
                                          artist,
                                          artworkUrl,
                                        ),
                                        _ => _buildLyricsPanel(
                                          context,
                                          constraints,
                                          controller,
                                          player,
                                          track,
                                          title,
                                          artist,
                                          artworkUrl,
                                        ),
                                      },
                                    ),
                                  ),
                                  if (controller.openingSource)
                                    const Padding(
                                      padding: EdgeInsets.only(top: 12),
                                      child: LinearProgressIndicator(
                                        semanticsLabel: 'Đang chuẩn bị phát',
                                      ),
                                    ),
                                  if ((player.error ?? controller.error)
                                      case final error?)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Text(
                                        error,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  /// Compact left-aligned frosted tab pill bar matching web `.focus-player-tabs`:
  /// `Lời bài hát | Tiếp theo | ⋯` plus inline `Tìm theo tên khác` when Lyrics is active.
  Widget _buildLandscapeTabBar(
    bool disableAnimations, {
    bool customWallpaper = false,
    VoidCallback? onSearchLyrics,
  }) {
    const textTabs = [
      (2, 'Lời bài hát'),
      (1, 'Tiếp theo'),
    ];
    final pillFill = customWallpaper
        ? const Color(0x45121318)
        : const Color(0x6b121318);
    final pillBorder = customWallpaper
        ? const Color(0x30ffffff)
        : const Color(0x22ffffff);

    Widget wrapFrost(Widget child) => ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: disableAnimations
          ? child
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: child,
            ),
    );

    final rail = wrapFrost(
      Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: pillFill,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: pillBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final tab in textTabs)
              Semantics(
                button: true,
                selected: _panel == tab.$1,
                label: tab.$2,
                child: GestureDetector(
                  onTap: () => _selectPanel(tab.$1),
                  child: AnimatedContainer(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minHeight: 26),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      color:
                          _panel == tab.$1 ? Colors.white : Colors.transparent,
                    ),
                    child: Text(
                      tab.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: _panel == tab.$1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _panel == tab.$1
                            ? const Color(0xff09090b)
                            : const Color(0xd8ffffff),
                      ),
                    ),
                  ),
                ),
              ),
            Semantics(
              button: true,
              selected: _panel == 0,
              label: 'Tùy chọn bài hát',
              child: Tooltip(
                message: 'Tùy chọn bài hát',
                child: GestureDetector(
                  onTap: () => _selectPanel(0),
                  child: AnimatedContainer(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 26,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      color: _panel == 0 ? Colors.white : Colors.transparent,
                    ),
                    child: Icon(
                      Icons.more_horiz_rounded,
                      size: 15,
                      color: _panel == 0
                          ? const Color(0xff09090b)
                          : const Color(0xd8ffffff),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (onSearchLyrics == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: rail,
        ),
      );
    }

    final searchPill = wrapFrost(
      Material(
        color: pillFill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: pillBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSearchLyrics,
          child: const SizedBox(
            height: 30,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 13,
                    color: Color(0xe8ffffff),
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Tìm theo tên khác',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xe8ffffff),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: rail,
            ),
          ),
        ),
        const SizedBox(width: 12),
        searchPill,
      ],
    );
  }

  /// Two-column landscape layout matching BCMusic web Now Playing + bottom bar.
  Widget _buildLandscapeLayout(
    BuildContext context, {
    required MusicController controller,
    required PlaybackState player,
    required OfflineTrack? track,
    required PlaybackQueueItem? sourceItem,
    required String title,
    required String artist,
    required String? artworkUrl,
    required double volume,
    required AppPreferences preferences,
    required bool disableAnimations,
  }) {
    final sourceLabel = player.offline
        ? 'Offline'
        : (track?.provider == 'soundcloud' ? 'SoundCloud' : 'YouTube');
    final liked = controller.isLiked(track);
    final trackUrl = track?.sourceUrl ?? sourceItem?.url;

    return Column(
      key: const ValueKey('now-playing-landscape'),
      children: [
        // Web-style top bar: [chevron] BCMusic  NOW PLAYING  .....  YouTube
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 24, 4),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Thu nhỏ trình phát',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'BCMusic',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Đang phát',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xffa1a1aa),
                ),
              ),
              const Spacer(),
              Text(
                sourceLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Color(0xffd4d4d8),
                ),
              ),
            ],
          ),
        ),
        if (controller.openingSource)
          const LinearProgressIndicator(
            minHeight: 2,
            semanticsLabel: 'Đang chuẩn bị phát',
          ),

        // Center 2-column stage: symmetrically balanced across phones & tablets
        // with larger square artwork and cover top edge flush with the tab rail.
        Expanded(
          child: LayoutBuilder(
            builder: (context, stageConstraints) {
              final customWallpaper = context.palette.customWallpaper;
              final stageWidth = stageConstraints.maxWidth;
              final stageHeight = stageConstraints.maxHeight;
              final shortLandscape = stageHeight < 290;
              final coverReserve = shortLandscape ? 52.0 : 98.0;
              final coverSize = math
                  .min(
                    380.0,
                    math.min(
                      stageWidth * 0.34,
                      math.max(136.0, stageHeight - coverReserve),
                    ),
                  )
                  .clamp(136.0, 380.0);
              final columnGap = stageWidth < 900 ? 38.0 : 52.0;
              final horizontalPad = (stageWidth * 0.06).clamp(40.0, 96.0);
              final groupWidth = math.min(
                math.max(320.0, stageWidth - horizontalPad * 2),
                1040.0,
              );
              // Shared top inset keeps album art top edge and tab rail top edge strictly flush.
              final topInset = stageHeight > 420
                  ? ((stageHeight - (coverSize + 76)) * 0.32).clamp(12.0, 56.0)
                  : 4.0;
              final bottomInset = shortLandscape ? 4.0 : 8.0;
              final compactText = coverSize < 220;
              const glassShadows = [
                Shadow(color: Color(0x99000000), blurRadius: 8),
              ];

              return Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    topInset,
                    horizontalPad,
                    bottomInset,
                  ),
                  child: SizedBox(
                    width: groupWidth,
                    height: math.max(
                      0.0,
                      stageHeight - topInset - bottomInset,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left: Square cover sized cleanly with bottom-right heart + title/artist below
                        SizedBox(
                          width: coverSize,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    children: [
                                      Container(
                                        width: coverSize,
                                        height: coverSize,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: const Color(0x22ffffff),
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x88000000),
                                              blurRadius: 44,
                                              offset: Offset(0, 18),
                                            ),
                                          ],
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                          child: TrackArtwork(
                                            path: track?.artworkPath,
                                            url: artworkUrl,
                                            size: coverSize,
                                            upgradeHighRes: true,
                                            borderRadius: 0,
                                            showBorder: false,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 4,
                                        bottom: 4,
                                        child: Semantics(
                                          button: true,
                                          label: liked
                                              ? 'Bỏ thích'
                                              : 'Yêu thích',
                                          child: Tooltip(
                                            message: liked
                                                ? 'Bỏ thích'
                                                : 'Yêu thích',
                                            child: Material(
                                              type: MaterialType.transparency,
                                              child: InkWell(
                                                customBorder:
                                                    const CircleBorder(),
                                                onTap:
                                                    track == null ||
                                                        controller
                                                            .savingFavorite
                                                    ? null
                                                    : () async {
                                                        if (!await controller
                                                                .toggleLiked(
                                                                  track,
                                                                ) &&
                                                            context.mounted) {
                                                          ScaffoldMessenger.of(
                                                            context,
                                                          ).showSnackBar(
                                                            const SnackBar(
                                                              content: Text(
                                                                'Chưa cập nhật được bài yêu thích. Hãy thử lại.',
                                                              ),
                                                            ),
                                                          );
                                                        }
                                                      },
                                                child: SizedBox(
                                                  width: 48,
                                                  height: 48,
                                                  child: Center(
                                                    child: Container(
                                                      width: 36,
                                                      height: 36,
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: const Color(
                                                          0xa6090b0f,
                                                        ),
                                                        border: Border.all(
                                                          color: const Color(
                                                            0x28ffffff,
                                                          ),
                                                        ),
                                                      ),
                                                      child: Icon(
                                                        liked
                                                            ? Icons
                                                                  .favorite_rounded
                                                            : Icons
                                                                  .favorite_border_rounded,
                                                        size: 18,
                                                        color: liked
                                                            ? const Color(
                                                                0xffff4d6d,
                                                              )
                                                            : Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(
                                    height: shortLandscape
                                        ? 6
                                        : (compactText ? 10 : 16),
                                  ),
                                  Text(
                                    title,
                                    maxLines: shortLandscape ? 1 : 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: shortLandscape
                                          ? 14.5
                                          : (compactText ? 16 : 21),
                                      height: 1.16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.4,
                                      color: Colors.white,
                                      shadows: customWallpaper
                                          ? glassShadows
                                          : null,
                                    ),
                                  ),
                                  SizedBox(height: compactText ? 2 : 4),
                                  Text(
                                    artist.isEmpty
                                        ? (player.offline
                                              ? 'Đã tải về thiết bị'
                                              : 'BCMusic')
                                        : artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: shortLandscape
                                          ? 11.5
                                          : (compactText ? 12.5 : 13.5),
                                      color: customWallpaper
                                          ? const Color(0xe0ffffff)
                                          : const Color(0xffb4b4bc),
                                      shadows: customWallpaper
                                          ? glassShadows
                                          : null,
                                    ),
                                  ),
                                  if ((player.error ?? controller.error)
                                      case final error?)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        error,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: columnGap),

                        // Right: Tab rail flush with cover top + lyrics / queue / 3-dots panel
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildLandscapeTabBar(
                                disableAnimations,
                                customWallpaper: customWallpaper,
                                onSearchLyrics:
                                    _panel == 2 && _loadedLyricsTrackId != null
                                    ? () => _openLyricsSearchSheet(
                                        context,
                                        _loadedLyricsTrackId!,
                                        title,
                                        artist,
                                        player.durationMs > 0
                                            ? player.durationMs
                                            : (track?.durationMs ?? 0),
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: LayoutBuilder(
                                  builder: (context, rightConstraints) =>
                                      switch (_panel) {
                                        0 => SingleChildScrollView(
                                          child: _buildLandscapeDetailsPanel(
                                            context,
                                            controller,
                                            player,
                                            track,
                                            trackUrl,
                                            volume,
                                            preferences,
                                          ),
                                        ),
                                        1 => SingleChildScrollView(
                                          child: _buildNextQueuePanel(
                                            context,
                                            controller,
                                            player,
                                            track,
                                            title,
                                            artist,
                                            artworkUrl,
                                          ),
                                        ),
                                        _ => _buildLyricsPanel(
                                          context,
                                          rightConstraints,
                                          controller,
                                          player,
                                          track,
                                          title,
                                          artist,
                                          artworkUrl,
                                          fillHeight: true,
                                          webLandscape: true,
                                        ),
                                      },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Full-width docked web player bar at the bottom of Landscape Now Playing
        Material(
          color: context.palette.customWallpaper
              ? const Color(0x660b0c10)
              : const Color(0xeb0b0c10),
          child: _WebPlayerBar(
            controller: controller,
            inNowPlaying: true,
            onToggleNowPlaying: () => Navigator.pop(context),
            onOpenSleepTimer: () => _showSleepTimer(context, controller),
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeDetailsPanel(
    BuildContext context,
    MusicController controller,
    PlaybackState player,
    OfflineTrack? track,
    String? url,
    double volume,
    AppPreferences preferences,
  ) {
    final ready =
        controller.tracks
            .where(
              (item) =>
                  item.isReady &&
                  (item.id == track?.id || item.sourceUrl == url),
            )
            .firstOrNull ??
        (track?.isReady == true ? track : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Track actions card (replaces modal bottom sheet cleanly inside the ⋯ tab)
        Material(
          color: context.palette.customWallpaper
              ? const Color(0x52121318)
              : const Color(0x99121318),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0x20ffffff)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.playlist_add_rounded,
                  color: Colors.white,
                ),
                title: const Text(
                  'Thêm vào playlist',
                  style: TextStyle(fontSize: 13.5, color: Colors.white),
                ),
                enabled: ready != null || url != null,
                onTap: ready == null && url == null
                    ? null
                    : () => _executeTrackAction(
                        context,
                        _PlayerAction.playlist,
                        ready,
                        url,
                      ),
              ),
              const Divider(height: 1, color: Color(0x16ffffff)),
              ListTile(
                leading: const Icon(
                  Icons.download_rounded,
                  color: Colors.white,
                ),
                title: const Text(
                  'Tải xuống',
                  style: TextStyle(fontSize: 13.5, color: Colors.white),
                ),
                subtitle: Text(
                  ready == null
                      ? 'Lưu vào Thư viện BCMusic'
                      : 'Đã có trong Thư viện',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xffa1a1aa),
                  ),
                ),
                enabled: ready == null && url != null,
                onTap: ready != null || url == null
                    ? null
                    : () => _executeTrackAction(
                        context,
                        _PlayerAction.download,
                        ready,
                        url,
                      ),
              ),
              const Divider(height: 1, color: Color(0x16ffffff)),
              ListTile(
                leading: const Icon(
                  Icons.share_outlined,
                  color: Colors.white,
                ),
                title: const Text(
                  'Chia sẻ',
                  style: TextStyle(fontSize: 13.5, color: Colors.white),
                ),
                enabled: url != null,
                onTap: url == null
                    ? null
                    : () => _executeTrackAction(
                        context,
                        _PlayerAction.share,
                        ready,
                        url,
                      ),
              ),
              const Divider(height: 1, color: Color(0x16ffffff)),
              ListTile(
                leading: Icon(
                  controller.sleepTimerActive
                      ? Icons.timer_rounded
                      : Icons.timer_outlined,
                  color: Colors.white,
                ),
                title: const Text(
                  'Hẹn giờ tắt nhạc',
                  style: TextStyle(fontSize: 13.5, color: Colors.white),
                ),
                onTap: () => _showSleepTimer(context, controller),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Playback adjustments card
        LiquidGlassCard(
          borderRadius: 16,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.tune_rounded,
                    size: 16,
                    color: Color(0xffa1a1aa),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Điều khiển phát nhạc',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x18ffffff),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x22ffffff)),
                    ),
                    child: Text(
                      player.offline ? 'Đã tải' : 'Trực tuyến',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xffd4d4d8),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildVolumeAndSpeedRow(context, controller, preferences, volume),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: player.durationMs > 0
                        ? () => controller.seek(
                            math.max(
                              0,
                              controller.playbackProgress.value.positionMs -
                                  10000,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.replay_10_rounded, size: 18),
                    label: const Text('Lùi 10s'),
                  ),
                  OutlinedButton.icon(
                    onPressed: player.durationMs > 0
                        ? () {
                            final dur = math.max(
                              player.durationMs,
                              controller.playbackProgress.value.durationMs,
                            );
                            controller.seek(
                              math.min(
                                dur,
                                controller.playbackProgress.value.positionMs +
                                    10000,
                              ),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.forward_10_rounded, size: 18),
                    label: const Text('Tiến 10s'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNowPlayingMainView(
    BuildContext context,
    BoxConstraints constraints,
    MusicController controller,
    PlaybackState player,
    OfflineTrack? track,
    String title,
    String artist,
    String? artworkUrl,
    double volume,
    AppPreferences preferences,
  ) {
    final coverSize = math.min(
      340.0,
      math.min(constraints.maxWidth * 0.86, constraints.maxHeight * 0.43),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x28ffffff)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x73000000),
                  blurRadius: 48,
                  offset: Offset(0, 18),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: TrackArtwork(
                path: track?.artworkPath,
                url: artworkUrl,
                size: coverSize,
                upgradeHighRes: true,
                borderRadius: 0,
                showBorder: false,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Track title, artist, and favorite toggle
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 23,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    artist.isEmpty
                        ? (player.offline ? 'Đã tải về thiết bị' : 'BCMusic')
                        : artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xffa1a1aa),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildFavoriteButton(context, controller, track),
          ],
        ),
        const SizedBox(height: 16),

        _buildScrubBar(context, controller, player),
        const SizedBox(height: 18),

        // Primary playback controls (crisp monochrome white Play button)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Bài trước',
              onPressed: controller.canSkip(-1)
                  ? () => controller.skip(-1)
                  : null,
              icon: const Icon(
                Icons.skip_previous_rounded,
                size: 30,
                color: Colors.white,
              ),
            ),
            IconButton(
              tooltip: 'Lùi 10 giây',
              onPressed: player.durationMs > 0
                  ? () => controller.seek(
                      math.max(
                        0,
                        controller.playbackProgress.value.positionMs - 10000,
                      ),
                    )
                  : null,
              icon: const Icon(
                Icons.replay_10_rounded,
                size: 27,
                color: Color(0xffd4d4d8),
              ),
            ),
            Semantics(
              button: true,
              label: player.isPlaying ? 'Tạm dừng' : 'Phát tiếp',
              child: Tooltip(
                message: player.isPlaying ? 'Tạm dừng' : 'Phát tiếp',
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 6,
                  shadowColor: const Color(0x66000000),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: controller.togglePlay,
                    child: SizedBox(
                      width: 66,
                      height: 66,
                      child: Icon(
                        player.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 36,
                        color: const Color(0xff09090b),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tiến 10 giây',
              onPressed: player.durationMs > 0
                  ? () {
                      final dur = math.max(
                        player.durationMs,
                        controller.playbackProgress.value.durationMs,
                      );
                      controller.seek(
                        math.min(
                          dur,
                          controller.playbackProgress.value.positionMs + 10000,
                        ),
                      );
                    }
                  : null,
              icon: const Icon(
                Icons.forward_10_rounded,
                size: 27,
                color: Color(0xffd4d4d8),
              ),
            ),
            IconButton(
              tooltip: 'Bài tiếp',
              onPressed: controller.canSkip(1)
                  ? () => controller.skip(1)
                  : null,
              icon: const Icon(
                Icons.skip_next_rounded,
                size: 30,
                color: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Distilled utility row (no redundant tab shortcuts; volume lives in ⋯ sheet)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: controller.shuffle ? 'Tắt trộn bài' : 'Bật trộn bài',
              onPressed: controller.toggleShuffle,
              icon: Icon(
                Icons.shuffle_rounded,
                size: 21,
                color: controller.shuffle
                    ? Colors.white
                    : const Color(0x88ffffff),
              ),
            ),
            IconButton(
              tooltip: switch (controller.repeatMode) {
                'one' => 'Lặp lại: 1 bài',
                'all' => 'Lặp lại: Tất cả',
                _ => 'Lặp lại: Tắt',
              },
              onPressed: controller.cycleRepeatMode,
              icon: Icon(
                controller.repeatMode == 'one'
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                size: 21,
                color: controller.repeatMode != 'off'
                    ? Colors.white
                    : const Color(0x88ffffff),
              ),
            ),
            PopupMenuButton<double>(
              tooltip: 'Tốc độ phát',
              initialValue: preferences.speed,
              onSelected: (speed) =>
                  controller.updatePreferences({'speed': speed}),
              itemBuilder: (_) => [
                for (final speed in AppPreferences.speeds)
                  PopupMenuItem(
                    value: speed,
                    child: Text(playbackSpeedLabel(speed)),
                  ),
              ],
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: const Color(0x18ffffff),
                      border: Border.all(color: const Color(0x26ffffff)),
                    ),
                    child: Text(
                      playbackSpeedLabel(preferences.speed),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Hẹn giờ ngủ',
              onPressed: () => _showSleepTimer(context, controller),
              icon: Icon(
                controller.sleepTimerActive
                    ? Icons.timer_rounded
                    : Icons.timer_outlined,
                size: 21,
                color: controller.sleepTimerActive
                    ? Colors.white
                    : const Color(0x88ffffff),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNextQueuePanel(
    BuildContext context,
    MusicController controller,
    PlaybackState player,
    OfflineTrack? track,
    String title,
    String artist,
    String? artworkUrl,
  ) {
    final allItems = controller.currentQueueItems;
    final currentIdx = controller.currentQueueIndex ?? -1;
    final upcomingItems = (currentIdx >= 0 && currentIdx < allItems.length)
        ? allItems.skip(currentIdx + 1).toList()
        : allItems;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LiquidGlassCard(
          borderRadius: 16,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              TrackArtwork(
                path: track?.artworkPath,
                url: artworkUrl,
                size: 52,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ĐANG PHÁT',
                      style: TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w700,
                        color: Color(0xffa1a1aa),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      artist.isEmpty ? 'BCMusic' : artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xffa1a1aa),
                      ),
                    ),
                  ],
                ),
              ),
              EqualizerBars(active: player.isPlaying),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Tiếp theo · ${upcomingItems.length}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () => _showQueue(context),
              icon: const Icon(Icons.playlist_play_rounded, size: 17),
              label: const Text('Xem tất cả', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (upcomingItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                const Icon(
                  Icons.queue_music_rounded,
                  size: 44,
                  color: Color(0xff71717a),
                ),
                const SizedBox(height: 12),
                Text(
                  allItems.isNotEmpty
                      ? 'Đã đến cuối hàng đợi.'
                      : 'Khoảng lặng cho riêng bạn',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xffd4d4d8),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  controller.repeatMode == 'all' && allItems.isNotEmpty
                      ? 'Hàng đợi sẽ tự động lặp lại từ đầu.'
                      : 'Thêm những bài bạn yêu vào danh sách chờ.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xff71717a),
                  ),
                ),
              ],
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: upcomingItems.length,
            // ignore: deprecated_member_use
            onReorder: (oldIdx, newIdx) {
              controller.reorderUpcomingQueue(oldIdx, newIdx);
            },
            itemBuilder: (context, index) {
              final item = upcomingItems[index];
              final actualQueueIndex =
                  (currentIdx >= 0 ? currentIdx + 1 : 0) + index;
              return Padding(
                key: ValueKey('queue_${item.url}_$index'),
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: const Color(0x12ffffff),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0x1affffff)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(8, 2, 4, 2),
                    leading: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ReorderableDragStartListener(
                          index: index,
                          child: const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              size: 19,
                              color: Color(0xff71717a),
                            ),
                          ),
                        ),
                        TrackArtwork(url: item.artworkUrl, size: 42),
                      ],
                    ),
                    title: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    subtitle: Text(
                      item.artist.isEmpty ? 'BCMusic' : item.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xffa1a1aa),
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Xóa khỏi hàng đợi',
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Color(0xffa1a1aa),
                      ),
                      onPressed: () {
                        controller.removeQueueItem(actualQueueIndex);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                'Đã xóa “${item.title}” khỏi hàng đợi.',
                              ),
                              action: SnackBarAction(
                                label: 'Hoàn tác',
                                onPressed: () => controller.enqueueSong(item),
                              ),
                            ),
                          );
                      },
                    ),
                    onTap: () => controller.skipToQueueIndex(actualQueueIndex),
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 12),
        const Text(
          'Kéo biểu tượng bên trái để sắp xếp thứ tự phát',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Color(0xff71717a)),
        ),
      ],
    );
  }

  Widget _buildLyricsPanel(
    BuildContext context,
    BoxConstraints constraints,
    MusicController controller,
    PlaybackState player,
    OfflineTrack? track,
    String title,
    String artist,
    String? artworkUrl, {
    bool fillHeight = false,
    bool webLandscape = false,
  }) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final panelHeight = math.max(
      260.0,
      math.min(460.0, constraints.maxHeight * 0.58),
    );

    Widget wrapLyricsBody(Widget child) => fillHeight
        ? Expanded(child: child)
        : ConstrainedBox(
            constraints: BoxConstraints(maxHeight: panelHeight),
            child: child,
          );

    final customWallpaper = context.palette.customWallpaper;
    const lyricsShadows = [
      Shadow(color: Color(0xa6000000), blurRadius: 10),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!webLandscape)
          Container(
            padding: const EdgeInsets.only(bottom: 14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0x1affffff))),
            ),
            child: Row(
              children: [
                TrackArtwork(
                  path: track?.artworkPath,
                  url: artworkUrl,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        artist.isEmpty ? 'BCMusic' : artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xffa1a1aa),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_loadedLyricsTrackId != null)
                  IconButton(
                    tooltip: 'Tìm theo tên khác',
                    onPressed: () => _openLyricsSearchSheet(
                      context,
                      _loadedLyricsTrackId!,
                      title,
                      artist,
                      player.durationMs > 0
                          ? player.durationMs
                          : (track?.durationMs ?? 0),
                    ),
                    icon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                IconButton(
                  tooltip: player.isPlaying ? 'Tạm dừng' : 'Phát nhạc',
                  onPressed: controller.togglePlay,
                  icon: Icon(
                    player.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        if (_loadingLyrics)
          wrapLyricsBody(
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(strokeWidth: 2.5),
                  SizedBox(height: 12),
                  Text(
                    'Đang đồng bộ lời bài hát...',
                    style: TextStyle(color: Color(0xffd4d4d8)),
                  ),
                ],
              ),
            ),
          )
        else if (_lyrics == null ||
            (!_lyrics!.hasLyrics && !_lyrics!.isInstrumental))
          wrapLyricsBody(
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Chưa có lời bài hát cho bài này.',
                      style: TextStyle(color: Color(0xffa1a1aa), fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            _loadedLyricsTrackId = null;
                            setState(() {});
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Thử tìm lại'),
                        ),
                        if (_loadedLyricsTrackId != null)
                          TextButton.icon(
                            onPressed: () => _openLyricsSearchSheet(
                              context,
                              _loadedLyricsTrackId!,
                              title,
                              artist,
                              player.durationMs > 0
                                  ? player.durationMs
                                  : (track?.durationMs ?? 0),
                            ),
                            icon: const Icon(Icons.search_rounded, size: 16),
                            label: const Text('Tìm theo tên khác'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (_lyrics!.isInstrumental)
          wrapLyricsBody(
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.music_note_rounded,
                    size: 40,
                    color: Colors.white,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Bản nhạc không lời (Instrumental)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (_lyrics!.isSynced)
          wrapLyricsBody(
            ValueListenableBuilder<PlaybackProgress>(
              valueListenable: controller.playbackProgress,
              builder: (context, progress, _) {
                final lyrics = _lyrics!;
                final posMs = progress.positionMs > 0 || player.positionMs == 0
                    ? progress.positionMs
                    : player.positionMs;
                final activeIdx = activeLyricIndex(lyrics.lines, posMs);
                if (activeIdx != _lastActiveLyric) {
                  _lastActiveLyric = activeIdx;
                  if (activeIdx >= 0 &&
                      !_userScrollingLyrics &&
                      _lyricsScroll.hasClients) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted &&
                          _lyricsScroll.hasClients &&
                          !_userScrollingLyrics) {
                        _scrollToLyricIndex(activeIdx);
                      }
                    });
                  }
                }

                return NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollStartNotification &&
                        notification.dragDetails != null) {
                      _userScrollingLyrics = true;
                      _userScrollResumeTimer?.cancel();
                    } else if (notification is ScrollEndNotification &&
                        _userScrollingLyrics) {
                      _userScrollResumeTimer?.cancel();
                      _userScrollResumeTimer = Timer(
                        const Duration(seconds: 4),
                        () {
                          if (!mounted) return;
                          setState(() => _userScrollingLyrics = false);
                          _scrollToLyricIndex(_lastActiveLyric);
                        },
                      );
                    }
                    return false;
                  },
                  child: ListView.builder(
                    controller: _lyricsScroll,
                    padding: EdgeInsets.symmetric(
                      vertical: webLandscape && constraints.maxHeight < 260
                          ? 4
                          : 12,
                    ),
                    itemCount: lyrics.lines.length,
                    itemBuilder: (context, index) {
                      final line = lyrics.lines[index];
                      final isCurrent = index == activeIdx;
                      final compactWebLyrics =
                          webLandscape && constraints.maxHeight < 260;
                      final lineKey = _lyricLineKeys.putIfAbsent(
                        index,
                        GlobalKey.new,
                      );
                      final lyricText = AnimatedDefaultTextStyle(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        style: TextStyle(
                          fontFamily: 'BeVietnamPro',
                          fontSize: compactWebLyrics
                              ? (isCurrent ? 20 : 16)
                              : webLandscape
                              ? (isCurrent ? 25 : 19.5)
                              : (isCurrent ? 22 : 17.5),
                          fontWeight: isCurrent
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: isCurrent
                              ? Colors.white
                              : (customWallpaper
                                    ? const Color(0xb3ffffff)
                                    : const Color(0x73ffffff)),
                          height: compactWebLyrics ? 1.32 : 1.45,
                          shadows: customWallpaper ? lyricsShadows : null,
                        ),
                        child: Text(line.text.isEmpty ? '♪' : line.text),
                      );
                      return KeyedSubtree(
                        key: lineKey,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            _userScrollResumeTimer?.cancel();
                            if (_userScrollingLyrics) {
                              setState(() => _userScrollingLyrics = false);
                            }
                            _lastActiveLyric = index;
                            controller.seek(line.timeMs);
                            _scrollToLyricIndex(index);
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: compactWebLyrics ? 6 : 10,
                              horizontal: 6,
                            ),
                            child: lyricText,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          )
        else
          wrapLyricsBody(
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: SelectableText(
                _lyrics!.plainLyrics,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.65,
                  color: Color(0xe6ffffff),
                ),
              ),
            ),
          ),
        if (!webLandscape) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              EqualizerBars(active: player.isPlaying, size: 15),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Chạm vào lời để tua đến đoạn nhạc',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: Color(0xffa1a1aa)),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _showSleepTimer(BuildContext context, MusicController controller) =>
      _showSleepTimerSheet(context, controller);

  Future<void> _executeTrackAction(
    BuildContext context,
    _PlayerAction action,
    OfflineTrack? ready,
    String? url,
  ) async {
    switch (action) {
      case _PlayerAction.playlist:
        if (ready != null) {
          widget.onAddToPlaylist(ready);
          return;
        }
        final download = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Thêm vào playlist'),
            content: const Text(
              'Bạn cần tải bài xuống trước khi thêm vào playlist offline.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Để sau'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tải xuống'),
              ),
            ],
          ),
        );
        if (!context.mounted || download != true || url == null) return;
        Navigator.pop(context);
        widget.onDownload(url);
      case _PlayerAction.download:
        if (url == null) return;
        Navigator.pop(context);
        widget.onDownload(url);
      case _PlayerAction.share:
        if (url != null) await shareSong(context, widget.controller, url);
      case _PlayerAction.timer:
        _showSleepTimer(context, widget.controller);
    }
  }

  Future<void> _showActions(
    BuildContext context,
    OfflineTrack? track,
    String? url,
  ) async {
    final ready =
        widget.controller.tracks
            .where(
              (item) =>
                  item.isReady &&
                  (item.id == track?.id || item.sourceUrl == url),
            )
            .firstOrNull ??
        (track?.isReady == true ? track : null);
    final action = await showModalBottomSheet<_PlayerAction>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: const Text('Thêm vào playlist'),
              onTap: ready == null && url == null
                  ? null
                  : () => Navigator.pop(sheetContext, _PlayerAction.playlist),
            ),
            ListTile(
              leading: const Icon(Icons.download_rounded),
              title: const Text('Tải xuống'),
              subtitle: Text(
                ready == null
                    ? 'Lưu vào Thư viện BCMusic'
                    : 'Đã có trong Thư viện',
              ),
              onTap: ready != null || url == null
                  ? null
                  : () => Navigator.pop(sheetContext, _PlayerAction.download),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Chia sẻ'),
              onTap: url == null
                  ? null
                  : () => Navigator.pop(sheetContext, _PlayerAction.share),
            ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: const Text('Hẹn giờ tắt nhạc'),
              onTap: () => Navigator.pop(sheetContext, _PlayerAction.timer),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: StatefulBuilder(
                builder: (sliderContext, setSheetState) {
                  final currentVol =
                      (_volume ??
                              widget.controller.snapshot.preferences.volume
                                  .toDouble())
                          .clamp(0.0, 100.0);
                  return Row(
                    children: [
                      const Icon(
                        Icons.volume_down_rounded,
                        size: 20,
                        color: Color(0xffa1a1aa),
                      ),
                      Expanded(
                        child: Slider(
                          value: currentVol,
                          max: 100,
                          activeColor: Colors.white,
                          inactiveColor: const Color(0x28ffffff),
                          semanticFormatterCallback: (value) =>
                              'Âm lượng ${value.round()} phần trăm',
                          onChanged: (value) =>
                              setSheetState(() => _volume = value),
                          onChangeEnd: (value) async {
                            await widget.controller.updatePreferences({
                              'volume': value.round(),
                            });
                            if (mounted) {
                              setState(() => _volume = null);
                            }
                          },
                        ),
                      ),
                      const Icon(
                        Icons.volume_up_rounded,
                        size: 20,
                        color: Color(0xffa1a1aa),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    await _executeTrackAction(context, action, ready, url);
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: .72,
        minChildSize: .48,
        maxChildSize: .94,
        expand: false,
        builder: (context, scrollController) {
          final controller = widget.controller;
          final sourceQueue = controller.sourceQueueItems;
          final offlineQueue = sourceQueue.isEmpty
              ? controller.tracks.where((item) => item.isReady).toList()
              : const <OfflineTrack>[];
          final count = sourceQueue.isNotEmpty
              ? sourceQueue.length
              : offlineQueue.length;
          return Material(
            color: context.palette.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hàng đợi ($count bài)',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Đóng hàng đợi',
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: count,
                    itemBuilder: (context, index) {
                      if (sourceQueue.isNotEmpty) {
                        final item = sourceQueue[index];
                        final selected = controller.sourceQueueIndex == index;
                        return ListTile(
                          selected: selected,
                          leading: TrackArtwork(url: item.artworkUrl, size: 46),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            item.artist.isEmpty ? 'YouTube' : item.artist,
                            maxLines: 1,
                          ),
                          trailing: selected
                              ? const EqualizerBars(active: true)
                              : null,
                          onTap: () async {
                            Navigator.pop(sheetContext);
                            await controller.playSource(
                              item.url,
                              queue: sourceQueue.map((entry) => entry.url),
                              queueItems: sourceQueue,
                            );
                          },
                        );
                      }
                      final item = offlineQueue[index];
                      final selected = controller.playback.trackId == item.id;
                      return ListTile(
                        selected: selected,
                        leading: TrackArtwork(path: item.artworkPath, size: 46),
                        title: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(item.artist, maxLines: 1),
                        trailing: selected
                            ? const EqualizerBars(active: true)
                            : null,
                        onTap: () async {
                          final ids = offlineQueue
                              .map((entry) => entry.id)
                              .toList();
                          Navigator.pop(sheetContext);
                          await controller.play(item, queueIds: ids);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

enum _PlayerAction { playlist, download, share, timer }

void _showSleepTimerSheet(BuildContext context, MusicController controller) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) => ListenableBuilder(
      listenable: Listenable.merge([controller, controller.playbackProgress]),
      builder: (context, _) {
        final active = controller.sleepTimerActive;
        final remaining = controller.sleepTimerRemaining;
        final atEnd = controller.sleepAtEndOfTrack;
        final palette = context.palette;
        String statusText = 'Chọn thời gian, để giai điệu ru bạn vào giấc ngủ.';
        if (active) {
          if (atEnd) {
            statusText = 'Nhạc sẽ dừng sau khi hết bài đang phát.';
          } else if (remaining != null) {
            final min = remaining.inMinutes;
            final sec = remaining.inSeconds % 60;
            statusText =
                'Nhạc sẽ dừng sau: ${min > 0 ? '$min phút ' : ''}$sec giây';
          }
        }
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ngủ ngon cùng âm nhạc',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 13,
                    color: active ? palette.action : palette.muted,
                  ),
                ),
                const SizedBox(height: 14),
                for (final minutes in [5, 15, 30, 45, 60])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule_rounded),
                    title: Text('$minutes phút'),
                    trailing:
                        !atEnd &&
                            controller.sleepTimerMinutes == minutes &&
                            active
                        ? Icon(Icons.check_rounded, color: palette.action)
                        : null,
                    onTap: () {
                      controller.setSleepTimer(minutes);
                      Navigator.pop(sheetContext);
                    },
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.skip_next_rounded),
                  title: const Text('Khi hết bài hiện tại'),
                  trailing: atEnd && active
                      ? Icon(Icons.check_rounded, color: palette.action)
                      : null,
                  onTap: () {
                    controller.setSleepTimer(null, atEndOfTrack: true);
                    Navigator.pop(sheetContext);
                  },
                ),
                if (active)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.close_rounded),
                    title: const Text('Tắt hẹn giờ'),
                    onTap: () {
                      controller.cancelSleepTimer();
                      Navigator.pop(sheetContext);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _LyricsSearchSheet extends StatefulWidget {
  const _LyricsSearchSheet({
    required this.initialTitle,
    required this.initialArtist,
  });

  final String initialTitle, initialArtist;

  @override
  State<_LyricsSearchSheet> createState() => _LyricsSearchSheetState();
}

class _LyricsSearchSheetState extends State<_LyricsSearchSheet> {
  late final TextEditingController _titleCtrl = TextEditingController(
    text: widget.initialTitle,
  );
  late final TextEditingController _artistCtrl = TextEditingController(
    text: widget.initialArtist,
  );

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      16,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Tìm lời theo tên khác',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(labelText: 'Tên bài hát'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _artistCtrl,
          decoration: const InputDecoration(labelText: 'Nghệ sĩ'),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context, (title: '', artist: '')),
              child: const Text('Đặt lại'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                (title: _titleCtrl.text.trim(), artist: _artistCtrl.text.trim()),
              ),
              child: const Text('Tìm lời'),
            ),
          ],
        ),
      ],
    ),
  );
}
