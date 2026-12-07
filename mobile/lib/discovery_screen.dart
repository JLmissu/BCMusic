import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_controller.dart' show YouTubeForYouSection;
import 'app_theme.dart';
import 'discovery.dart';
import 'library_sort.dart' show foldForSort;
import 'models.dart';
import 'track_actions.dart';
import 'track_widgets.dart' show TrackArtwork, isLetterboxedYouTubeThumbnail;

typedef DiscoveryTrackAction = void Function(
  TrackAction action,
  DiscoverySong song,
);

typedef DiscoverySelection = void Function(
  DiscoverySong song,
  List<DiscoverySong> queue,
);

typedef RecentTrackSelection = void Function(
  OfflineTrack track,
  List<OfflineTrack> recent,
);

String greetingForHour(int hour, {String? userName}) {
  final period = switch (hour) {
    >= 5 && < 12 => 'Chào buổi sáng',
    >= 12 && < 18 => 'Chào buổi chiều',
    _ => 'Chào buổi tối',
  };
  final name = userName?.trim() ?? '';
  return name.isEmpty ? period : '$period, $name';
}

class DiscoveryScreen extends StatelessWidget {
  const DiscoveryScreen({
    super.key,
    required this.controller,
    required this.onSong,
    required this.onPlay,
    required this.onTrackAction,
    required this.onDownload,
    required this.onLibrary,
    this.spectrum,
    this.discArtwork,
    this.isPlaying = false,
    this.online = true,
    this.motion = true,
    this.youtubeConnected = false,
    this.youtubeForYouSections = const [],
    this.onLoadYouTubeForYou,
    this.onRefreshYouTubeForYou,
    this.userName,
    this.recentTracks = const [],
    this.activeTrackId,
    this.onPlayRecent,
  });
  final DiscoveryController controller;
  final DiscoveryTrackAction onTrackAction;
  final ValueChanged<String> onDownload;
  final DiscoverySelection onSong, onPlay;
  final VoidCallback onLibrary;
  final Stream<List<double>>? spectrum;
  final Widget? discArtwork;
  final bool online, motion, isPlaying;
  final bool youtubeConnected;
  final List<YouTubeForYouSection> youtubeForYouSections;
  final Future<void> Function()? onLoadYouTubeForYou;
  final Future<void> Function()? onRefreshYouTubeForYou;
  final String? userName;
  final List<OfflineTrack> recentTracks;
  final String? activeTrackId;
  final RecentTrackSelection? onPlayRecent;

  static const _defaultYouTubeSections = [
    YouTubeForYouSection(
      id: 'liked',
      eyebrow: 'YÊU THÍCH CỦA BẠN',
      title: 'Nhạc bạn đã thích',
      section: FeedSection(loading: true),
    ),
    YouTubeForYouSection(
      id: 'taste',
      eyebrow: 'DỰA TRÊN GU NGHE',
      title: 'Hợp gu nghe gần đây',
      section: FeedSection(loading: true),
    ),
    YouTubeForYouSection(
      id: 'subscribed',
      eyebrow: 'KÊNH BẠN ĐĂNG KÝ',
      title: 'Từ nghệ sĩ bạn theo dõi',
      section: FeedSection(loading: true),
    ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final showForYou = youtubeConnected && controller.forYouSelected;
      final forYouSections = youtubeForYouSections.isNotEmpty
          ? youtubeForYouSections
          : _defaultYouTubeSections;
      final heroSongs = showForYou
          ? (forYouSections
                  .where((entry) => entry.section.songs.isNotEmpty)
                  .firstOrNull
                  ?.section
                  .songs ??
              const <DiscoverySong>[])
          : controller.sections.first.songs;

      return RefreshIndicator(
      onRefresh: () => showForYou
          ? (onRefreshYouTubeForYou?.call() ?? Future.value())
          : controller.selectGenre(controller.genreIndex),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverList.list(
              children: [
                ListeningHero(
                  motion: motion,
                  discArtwork: discArtwork,
                  isPlaying: isPlaying,
                  spectrum: spectrum,
                  userName: userName,
                  recentTracks: recentTracks,
                  fallbackSongs: heroSongs,
                  activeTrackId: activeTrackId,
                  onPlayRecent: onPlayRecent,
                  onPlaySong: onPlay,
                  onPlay: recentTracks.isNotEmpty && onPlayRecent != null
                      ? () => onPlayRecent!(recentTracks.first, recentTracks)
                      : (heroSongs.isEmpty
                            ? null
                            : () => onPlay(heroSongs.first, heroSongs)),
                ),
                const SizedBox(height: 16),
                if (!online) ...[
                  TextButton.icon(
                    onPressed: onLibrary,
                    icon: const Icon(Icons.offline_pin_rounded),
                    label: const Text('Đang offline · Mở các bài đã tải'),
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: musicGenres.length + (youtubeConnected ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final isForYouChip = youtubeConnected && index == 0;
                      final genreIdx = youtubeConnected ? index - 1 : index;
                      final selected = isForYouChip
                          ? showForYou
                          : (!showForYou && controller.genreIndex == genreIdx);
                      final label = isForYouChip
                          ? 'Dành cho bạn'
                          : musicGenres[genreIdx].label;
                      final palette = context.palette;
                      final disableAnimations =
                          MediaQuery.disableAnimationsOf(context);
                      final starDuration = disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 180);
                      final theme = Theme.of(context);
                      final light = theme.brightness == Brightness.light;
                      final chipBg = palette.customWallpaper
                          ? (light
                                ? const Color(0x4dffffff)
                                : const Color(0x38121318))
                          : palette.raised;
                      final chipSelected = palette.customWallpaper
                          ? (light
                                ? const Color(0x99ffffff)
                                : const Color(0x38ffffff))
                          : palette.selection;
                      final chip = ChoiceChip(
                        showCheckmark: false,
                        backgroundColor: chipBg,
                        selectedColor: chipSelected,
                        surfaceTintColor: Colors.transparent,
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(end: selected ? 1.0 : 0.0),
                              duration: starDuration,
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                if (value <= 0.001) {
                                  return const SizedBox.shrink();
                                }
                                return ClipRect(
                                  child: Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    widthFactor: value,
                                    heightFactor: 1.0,
                                    child: Opacity(
                                      opacity: value.clamp(0.0, 1.0),
                                      child: Transform.scale(
                                        scale: 0.72 + 0.28 * value,
                                        child: child,
                                      ),
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                key: const ValueKey('genre-star'),
                                padding: const EdgeInsets.only(right: 5),
                                child: SizedBox(
                                  width: 11,
                                  height: 11,
                                  child: CustomPaint(
                                    painter: _SparkleStarPainter(
                                      palette.action,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Text(label),
                          ],
                        ),
                        labelStyle: TextStyle(
                          color: selected ? palette.action : palette.text,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        selected: selected,
                        onSelected: (_) {
                          if (isForYouChip) {
                            controller.selectForYou();
                            unawaited(
                              onLoadYouTubeForYou?.call() ?? Future.value(),
                            );
                          } else {
                            controller.selectGenre(genreIdx);
                          }
                        },
                      );
                      if (!palette.customWallpaper) return chip;
                      final transparentChip = Theme(
                        data: theme.copyWith(
                          canvasColor: Colors.transparent,
                          colorScheme: theme.colorScheme.copyWith(
                            surface: Colors.transparent,
                          ),
                        ),
                        child: chip,
                      );
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: disableAnimations
                            ? transparentChip
                            : BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: 14,
                                  sigmaY: 14,
                                ),
                                child: transparentChip,
                              ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 22),
                if (showForYou)
                  for (final entry in forYouSections) ...[
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FeedCarousel(
                      section: entry.section,
                      ranked: false,
                      onSong: onSong,
                      onPlay: onPlay,
                      onRetry: () =>
                          onRefreshYouTubeForYou?.call() ?? Future.value(),
                    ),
                    const SizedBox(height: 24),
                  ]
                else
                  for (var index = 0; index < 3; index++) ...[
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            [
                              'Top thịnh hành',
                              'Xem nhiều nhất',
                              'Mới nhất',
                            ][index],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: context.palette.border),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            musicGenres[controller.genreIndex].label,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.palette.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (index == 0)
                      FeedCarousel(
                        section: controller.sections[index],
                        ranked: true,
                        onSong: onSong,
                        onPlay: onPlay,
                        onRetry: () =>
                            controller.selectGenre(controller.genreIndex),
                      )
                    else
                      FeedRows(
                        key: ValueKey((controller.genreIndex, index)),
                        section: controller.sections[index],
                        ranked: index == 1,
                        onTrackAction: onTrackAction,
                        onDownload: onDownload,
                        onPlay: onPlay,
                        onRetry: () =>
                            controller.selectGenre(controller.genreIndex),
                      ),
                    const SizedBox(height: 24),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
    },
  );
}

class ListeningHero extends StatelessWidget {
  const ListeningHero({
    super.key,
    required this.motion,
    this.onPlay,
    this.spectrum,
    this.discArtwork,
    this.isPlaying = false,
    this.userName,
    this.recentTracks = const [],
    this.fallbackSongs = const [],
    this.activeTrackId,
    this.onPlayRecent,
    this.onPlaySong,
    this.now,
  });

  static const double discSize = 44;
  final bool motion, isPlaying;
  final VoidCallback? onPlay;
  final Stream<List<double>>? spectrum;
  final Widget? discArtwork;
  final String? userName;
  final List<OfflineTrack> recentTracks;
  final List<DiscoverySong> fallbackSongs;
  final String? activeTrackId;
  final RecentTrackSelection? onPlayRecent;
  final DiscoverySelection? onPlaySong;
  final DateTime? now;

  List<OfflineTrack> _uniqueRecent() {
    final seen = <String>{};
    final items = <OfflineTrack>[];
    for (final track in recentTracks) {
      final key = track.sourceUrl.isNotEmpty ? track.sourceUrl : track.id;
      if (key.isEmpty || !seen.add(key)) continue;
      items.add(track);
      if (items.length == 6) break;
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final greeting = greetingForHour(
      (now ?? DateTime.now()).hour,
      userName: userName,
    );
    final recent = _uniqueRecent();
    final hasRecent = recent.isNotEmpty;
    final fallback = hasRecent
        ? const <DiscoverySong>[]
        : fallbackSongs.take(6).toList(growable: false);
    final sectionLabel = hasRecent ? 'Nghe lại' : 'Gợi ý nghe nhanh';

    Widget buildQuickTile({
      required String title,
      required String artist,
      required Widget artwork,
      required bool active,
      required VoidCallback? onTap,
    }) => Semantics(
      button: true,
      label: title,
      child: Material(
        color: palette.tileSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: active
                ? palette.action.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox(width: 48, height: 48, child: artwork),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                      if (artist.isNotEmpty)
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: palette.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (active) ...[
                  const SizedBox(width: 6),
                  EqualizerBars(
                    active: isPlaying,
                    size: 12,
                    color: palette.action,
                  ),
                ],
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );

    return LiquidGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      gradient: (light || palette.customWallpaper)
          ? palette.surfaceGradient
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xc81a1b22),
                Color(0xd8121318),
                Color(0xe016171d),
              ],
            ),
      borderColor: (light || palette.customWallpaper)
          ? palette.border
          : const Color(0x24ffffff),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (discArtwork != null) ...[
                RepaintBoundary(
                  child: SizedBox(
                    width: discSize,
                    height: discSize,
                    child: _RotatingCover(
                      active: isPlaying && motion,
                      child: ClipOval(child: discArtwork!),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sectionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (motion && spectrum != null) ...[
                const SizedBox(width: 8),
                RepaintBoundary(
                  child: StreamBuilder<List<double>>(
                    stream: spectrum,
                    builder: (context, snapshot) {
                      final active =
                          snapshot.hasData &&
                          snapshot.data!.any((v) => v > 0.05);
                      return EqualizerBars(
                        active: active,
                        size: 14,
                        color: palette.action,
                      );
                    },
                  ),
                ),
              ],
              if (onPlay != null) ...[
                const SizedBox(width: 10),
                FilledButton.icon(
                  style: playButtonStyle(context).copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                  ),
                  onPressed: onPlay,
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: Text(
                    hasRecent ? 'Nghe tiếp' : 'Phát ngay',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ],
          ),
          if (hasRecent || fallback.isNotEmpty) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 560 ? 3 : 2;
                const gap = 8.0;
                final tileWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                final tiles = hasRecent
                    ? [
                        for (final track in recent)
                          SizedBox(
                            width: tileWidth,
                            child: buildQuickTile(
                              title: track.title,
                              artist: track.artist,
                              active:
                                  activeTrackId != null &&
                                  activeTrackId == track.id,
                              artwork: TrackArtwork(
                                path: track.artworkPath,
                                url: track.artworkUrl,
                                size: 48,
                                borderRadius: 0,
                                showBorder: false,
                              ),
                              onTap: onPlayRecent == null
                                  ? null
                                  : () => onPlayRecent!(track, recent),
                            ),
                          ),
                      ]
                    : [
                        for (final song in fallback)
                          SizedBox(
                            width: tileWidth,
                            child: buildQuickTile(
                              title: song.title,
                              artist: song.artist,
                              active: false,
                              artwork: TrackArtwork(
                                url: song.thumbnail,
                                size: 48,
                                borderRadius: 0,
                                showBorder: false,
                              ),
                              onTap: onPlaySong == null
                                  ? null
                                  : () => onPlaySong!(song, fallbackSongs),
                            ),
                          ),
                      ];
                return Wrap(spacing: gap, runSpacing: gap, children: tiles);
              },
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              'Bài hát bạn nghe gần đây sẽ hiện tại đây để mở lại nhanh.',
              style: TextStyle(fontSize: 12, color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _RotatingCover extends StatefulWidget {
  const _RotatingCover({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_RotatingCover> createState() => _RotatingCoverState();
}

class _RotatingCoverState extends State<_RotatingCover>
    with SingleTickerProviderStateMixin {
  late final _turns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  void _sync() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context)) {
      if (!_turns.isAnimating) _turns.repeat();
    } else {
      _turns.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _RotatingCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _sync();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _turns, child: widget.child);

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }
}

class FeedCarousel extends StatelessWidget {
  const FeedCarousel({
    super.key,
    required this.section,
    required this.onSong,
    required this.onPlay,
    required this.onRetry,
    this.ranked = false,
  });
  final FeedSection section;
  final DiscoverySelection onSong, onPlay;
  final VoidCallback onRetry;
  final bool ranked;

  @override
  Widget build(BuildContext context) {
    if (section.loading) {
      return const SizedBox(
        height: 170,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (section.error != null) {
      return DataMessage(message: section.error!, onRetry: onRetry);
    }
    if (section.songs.isEmpty) {
      return const DataMessage(
        message: 'Chưa có bài phù hợp trong thể loại này.',
      );
    }
    final height = 164 + 24 + MediaQuery.textScalerOf(context).scale(52);
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: section.songs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final song = section.songs[index];
          return SizedBox(
            width: 164,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    InkWell(
                      onTap: () => onPlay(song, section.songs),
                      onLongPress: () => onSong(song, section.songs),
                      borderRadius: BorderRadius.circular(14),
                      child: SongImage(song: song, size: 164),
                    ),
                    if (ranked)
                      Positioned(
                        top: 9,
                        left: 9,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xdd0c1017),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0x38ffffff)),
                          ),
                          child: Text(
                            '${index + 1}'.padLeft(2, '0'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              fontFeatures: [FontFeature.tabularFigures()],
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Semantics(
                        button: true,
                        label: 'Phát ${song.title}',
                        child: Tooltip(
                          message: 'Phát ${song.title}',
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => onPlay(song, section.songs),
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Center(
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xd809090b),
                                      border: Border.all(
                                        color: const Color(0x55ffffff),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 20,
                                      color: Colors.white,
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
                const SizedBox(height: 10),
                Text(
                  song.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: context.palette.muted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class FeedRows extends StatefulWidget {
  const FeedRows({
    super.key,
    required this.section,
    this.onTrackAction,
    this.onDownload,
    required this.onPlay,
    required this.onRetry,
    this.ranked = false,
  });
  final FeedSection section;
  final DiscoverySelection onPlay;
  final DiscoveryTrackAction? onTrackAction;
  final ValueChanged<String>? onDownload;
  final VoidCallback onRetry;
  final bool ranked;

  @override
  State<FeedRows> createState() => _FeedRowsState();
}

class _FeedRowsState extends State<FeedRows> {
  static const _initialVisible = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final section = widget.section;
    if (section.loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (section.error != null) {
      return DataMessage(message: section.error!, onRetry: widget.onRetry);
    }
    if (section.songs.isEmpty) {
      return const DataMessage(
        message: 'Chưa có bài phù hợp trong thể loại này.',
      );
    }
    final songs = section.songs.take(10).toList(growable: false);
    final visibleCount = _expanded
        ? songs.length
        : math.min(_initialVisible, songs.length);
    final remaining = songs.length - _initialVisible;
    final download = widget.onDownload;
    final handle = widget.onTrackAction;
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < visibleCount; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: palette.tileSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: palette.border),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onPlay(songs[index], songs),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      if (widget.ranked)
                        SizedBox(
                          width: 26,
                          child: Text(
                            '${index + 1}'.padLeft(2, '0'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: palette.muted,
                            ),
                          ),
                        ),
                      SongImage(song: songs[index], size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              songs[index].title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              songs[index].artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (handle != null)
                        TrackMenu(
                          title: songs[index].title,
                          artist: songs[index].artist,
                          artworkUrl: songs[index].thumbnail,
                          onSelected: (action) => handle(action, songs[index]),
                          onDownload: download == null
                              ? null
                              : () => download(songs[index].sourceUrl),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (remaining > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(
                _expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 18,
              ),
              label: Text(_expanded ? 'Thu gọn' : 'Xem thêm $remaining bài'),
            ),
          ),
      ],
    );
  }
}

class SongImage extends StatelessWidget {
  const SongImage({super.key, required this.song, this.size = 60});
  final DiscoverySong song;
  final double size;
  @override
  Widget build(BuildContext context) {
    final letterboxed = isLetterboxedYouTubeThumbnail(song.thumbnail);
    final Widget image = Image.network(
      song.thumbnail,
      width: size,
      height: size,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        color: context.palette.raised,
        child: Icon(Icons.music_note_rounded, color: context.palette.action),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: letterboxed
            ? Transform.scale(scale: 1.36, child: image)
            : image,
      ),
    );
  }
}

class DataMessage extends StatelessWidget {
  const DataMessage({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      border: Border.all(color: context.palette.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: TextStyle(color: context.palette.muted, height: 1.5),
        ),
        if (onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
      ],
    ),
  );
}

String _foldSearchText(String text) => foldForSort(
  text
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim(),
);

/// Returns up to 5 tracks from [tracks] matching [query] case- and
/// Vietnamese-diacritic-insensitively across title and artist, completed first.
List<OfflineTrack> matchLocalTracks(String query, List<OfflineTrack> tracks) {
  final needle = _foldSearchText(query);
  if (needle.isEmpty || tracks.isEmpty) return const [];
  final ready = <OfflineTrack>[];
  final other = <OfflineTrack>[];
  for (final track in tracks) {
    final haystack =
        '${_foldSearchText(track.title)} ${_foldSearchText(track.artist)}';
    if (!haystack.contains(needle)) continue;
    if (track.isReady) {
      ready.add(track);
      if (ready.length >= 5) break;
    } else if (other.length < 5) {
      other.add(track);
    }
  }
  return [...ready, ...other].take(5).toList(growable: false);
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.controller,
    required this.onSong,
    required this.onPlay,
    required this.onTrackAction,
    required this.history,
    required this.onRecordSearch,
    this.localTracks = const [],
    this.onPlayLocal,
  });
  final DiscoveryController controller;
  final DiscoveryTrackAction onTrackAction;
  final DiscoverySelection onSong, onPlay;
  final List<String> history;
  final ValueChanged<String> onRecordSearch;
  final List<OfflineTrack> localTracks;
  final void Function(OfflineTrack track)? onPlayLocal;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _filterOptions = [
    ('all', 'Tất cả'),
    ('official', 'Bản gốc'),
    ('remix', 'Remix / Lofi'),
    ('instrumental', 'Không lời'),
  ];

  static const _orderOptions = [
    ('relevance', 'Phù hợp nhất'),
    ('viewCount', 'Nhiều lượt xem'),
    ('date', 'Mới nhất'),
  ];

  final _input = TextEditingController();
  Timer? _debounce;
  int _request = 0;
  List<String> _suggestions = const [];
  DiscoveryController get controller => widget.controller;

  void _type(String value) {
    final request = ++_request;
    _debounce?.cancel();
    setState(() => _suggestions = const []);
    final query = value.trim();
    final repository = controller.repository;
    if (query.length < 2 ||
        query.length > 120 ||
        repository is! SearchSuggestions) {
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () async {
      try {
        final suggestions = await (repository as SearchSuggestions).suggestions(
          query,
        );
        if (mounted && request == _request) {
          setState(() => _suggestions = suggestions);
        }
      } on Exception {
        // Giữ nguyên lịch sử khi mạng chậm
      }
    });
  }

  void _submit(String value) {
    final query = value.trim();
    _request++;
    _debounce?.cancel();
    _input.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    setState(() => _suggestions = const []);
    if (query.isNotEmpty) widget.onRecordSearch(query);
    FocusScope.of(context).unfocus();
    controller.search(query);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  Widget _buildChipRow(
    BuildContext context, {
    required List<(String, String)> options,
    required String selectedKey,
    required ValueChanged<String> onSelected,
  }) {
    final palette = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _buildSearchChip(
              palette: palette,
              label: options[i].$2,
              selected: options[i].$1 == selectedKey,
              onSelected: () => onSelected(options[i].$1),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchChip({
    required AppPalette palette,
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) => ChoiceChip(
    showCheckmark: false,
    backgroundColor: palette.raised,
    selectedColor: palette.selection,
    side: BorderSide(
      color: selected
          ? palette.action.withValues(alpha: 0.45)
          : palette.border,
    ),
    label: Text(label),
    labelStyle: TextStyle(
      fontSize: 12,
      color: selected ? palette.action : palette.text,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
    ),
    selected: selected,
    onSelected: (_) => onSelected(),
  );

  Widget _buildLocalMatchTile(BuildContext context, OfflineTrack track) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: palette.tileSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.border),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: TrackArtwork(
            path: track.artworkPath,
            url: track.artworkUrl,
            size: 48,
          ),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: track.artist.isEmpty
              ? null
              : Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: palette.muted),
                ),
          trailing: Icon(
            track.isReady
                ? Icons.play_arrow_rounded
                : Icons.library_music_rounded,
            color: palette.text,
            size: 20,
          ),
          onTap: track.isReady && widget.onPlayLocal != null
              ? () {
                  FocusScope.of(context).unfocus();
                  widget.onPlayLocal!(track);
                }
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final query = _input.text.trim();
    final normalized = query.toLowerCase();
    final showSuggestions = query.isEmpty || query != controller.query;
    final localMatches = showSuggestions && query.isNotEmpty
        ? matchLocalTracks(query, widget.localTracks)
        : const <OfflineTrack>[];
    final history = widget.history
        .where((term) => term.toLowerCase().contains(normalized))
        .take(6);
    final matchingTitles = {
      for (final section in controller.sections)
        for (final song in section.songs)
          if (song.title.toLowerCase().contains(normalized)) song.title,
    };
    final suggestions = query.isEmpty
        ? musicGenres.take(5).map((genre) => genre.label)
        : (_suggestions.isEmpty ? matchingTitles : _suggestions)
              .where(
                (term) => !history.any(
                  (previous) => previous.toLowerCase() == term.toLowerCase(),
                ),
              )
              .take(6);

    const moods = [
      (
        'Chill một chút',
        'Lofi',
        [Color(0xff27272d), Color(0xff141519)],
        Icons.headphones_rounded,
      ),
      (
        'Năng lượng mới',
        'TikTok Remix',
        [Color(0xff312c2a), Color(0xff171516)],
        Icons.music_note_rounded,
      ),
      (
        'Nhẹ nhàng thôi',
        'Acoustic',
        [Color(0xff232e2b), Color(0xff141918)],
        Icons.cloud_outlined,
      ),
      (
        'Nhạc Việt yêu thích',
        'Rap Việt',
        [Color(0xff2c282b), Color(0xff161518)],
        Icons.favorite_border_rounded,
      ),
    ];

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          sliver: SliverList.list(
            children: [
              const Text(
                'Tìm kiếm',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tìm bài hát, nghệ sĩ hoặc thể loại bạn muốn nghe.',
                style: TextStyle(color: context.palette.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _input,
                textInputAction: TextInputAction.search,
                maxLength: 200,
                onChanged: _type,
                onSubmitted: _submit,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Tìm bài hát, nghệ sĩ, thể loại…',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: context.palette.muted,
                  ),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xóa từ khóa',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => _submit(''),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              if (showSuggestions) ...[
                if (history.isNotEmpty) ...[
                  const Text(
                    'Lịch sử tìm kiếm',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final term in history)
                        ActionChip(
                          avatar: const Icon(Icons.schedule_rounded, size: 15),
                          label: Text(term),
                          onPressed: () => _submit(term),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                ],
                if (query.isEmpty) ...[
                  const Text(
                    'Khám phá theo cảm xúc',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 560 ? 4 : 2;
                      return GridView.count(
                        crossAxisCount: cols,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: cols == 4 ? 1.3 : 1.25,
                        children: [
                          for (final mood in moods)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: mood.$3,
                                  ),
                                  border: Border.all(
                                    color: const Color(0x24ffffff),
                                  ),
                                ),
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => _submit(mood.$2),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Stack(
                                        children: [
                                          Positioned(
                                            right: -6,
                                            bottom: -6,
                                            child: Icon(
                                              mood.$4,
                                              size: 56,
                                              color: Colors.white.withValues(
                                                alpha: 0.14,
                                              ),
                                            ),
                                          ),
                                          Positioned.fill(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.topLeft,
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    mood.$1,
                                                    style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      height: 1.25,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                        mood.$2,
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          color: Color(
                                                            0xd8ffffff,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      const Icon(
                                                        Icons
                                                            .arrow_forward_rounded,
                                                        size: 14,
                                                        color: Color(
                                                          0xd8ffffff,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ] else ...[
                  if (localMatches.isNotEmpty) ...[
                    const Text(
                      'Trong thư viện của bạn',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final track in localMatches)
                      _buildLocalMatchTile(context, track),
                    if (suggestions.isNotEmpty) const SizedBox(height: 12),
                  ],
                  if (suggestions.isNotEmpty) ...[
                    const Text(
                      'Gợi ý tìm kiếm',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    for (final term in suggestions)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.search_rounded),
                        title: Text(
                          term,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _submit(term),
                      ),
                  ],
                ],
              ] else ...[
                _buildChipRow(
                  context,
                  options: _filterOptions,
                  selectedKey: controller.searchFilter,
                  onSelected: controller.setSearchFilter,
                ),
                const SizedBox(height: 8),
                _buildChipRow(
                  context,
                  options: _orderOptions,
                  selectedKey: controller.searchOrder,
                  onSelected: controller.setSearchOrder,
                ),
                const SizedBox(height: 16),
                if (controller.searching)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (controller.searchError != null)
                  DataMessage(
                    message: controller.searchError!,
                    onRetry: () => controller.search(controller.query),
                  )
                else if (controller.searchResults.isEmpty) ...[
                  DataMessage(
                    message: controller.query.isEmpty
                        ? 'Nhập từ khóa rồi nhấn tìm kiếm trên bàn phím.'
                        : controller.searchFilter != 'all'
                        ? 'Không có kết quả phù hợp với bộ lọc này.'
                        : 'Chưa tìm thấy giai điệu này. Thử một từ khóa khác.',
                  ),
                  if (controller.searchFilter != 'all') ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: () => controller.setSearchFilter('all'),
                        child: const Text('Hiển thị tất cả'),
                      ),
                    ),
                  ],
                ] else ...[
                  Text(
                    'Kết quả cho “${controller.query}”',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final song in controller.searchResults)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: context.palette.tileSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: context.palette.border),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          leading: SongImage(song: song, size: 48),
                          title: Text(
                            song.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${song.artist} · ${formatTime(song.durationMs)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.palette.muted,
                            ),
                          ),
                          onTap: () => widget.onPlay(
                            song,
                            controller.searchResults,
                          ),
                          onLongPress: () => widget.onSong(
                            song,
                            controller.searchResults,
                          ),
                          trailing: TrackMenu(
                            title: song.title,
                            artist: song.artist,
                            artworkUrl: song.thumbnail,
                            onSelected: (action) =>
                                widget.onTrackAction(action, song),
                          ),
                        ),
                      ),
                    ),
                  if (controller.hasMoreSearchResults) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: OutlinedButton(
                        onPressed: controller.loadingMoreSearch
                            ? null
                            : controller.loadMoreSearch,
                        child: controller.loadingMoreSearch
                            ? const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Flexible(child: Text('Tải thêm kết quả')),
                                ],
                              )
                            : const Text('Tải thêm kết quả'),
                      ),
                    ),
                  ],
                ],
              ],
            ],
          ),
        ),
      ],
    );
    },
  );
}

class _SparkleStarPainter extends CustomPainter {
  const _SparkleStarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final path = Path()
      ..moveTo(cx, 0)
      ..quadraticBezierTo(cx, cy, w, cy)
      ..quadraticBezierTo(cx, cy, cx, h)
      ..quadraticBezierTo(cx, cy, 0, cy)
      ..quadraticBezierTo(cx, cy, cx, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkleStarPainter oldDelegate) =>
      oldDelegate.color != color;
}
