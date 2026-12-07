import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'models.dart';
import 'platform_io.dart';

const _youtubeThumbHosts = {
  'i.ytimg.com',
  'i1.ytimg.com',
  'i2.ytimg.com',
  'i3.ytimg.com',
  'i4.ytimg.com',
  'img.youtube.com',
};

final _letterboxedYouTubePath = RegExp(
  r'/(?:hqdefault|sddefault|default)\.(?:jpg|webp)$',
  caseSensitive: false,
);

final _upgradeableYouTubePath = RegExp(
  r'^(/vi/[A-Za-z0-9_-]{11}/)(?:hqdefault|mqdefault|sddefault|default)\.(jpg|webp)$',
  caseSensitive: false,
);

bool isLetterboxedYouTubeThumbnail(String? url) {
  if (url == null || !url.startsWith('https://')) return false;
  final uri = Uri.tryParse(url);
  if (uri == null || !_youtubeThumbHosts.contains(uri.host)) return false;
  return _letterboxedYouTubePath.hasMatch(uri.path);
}

final _lowResSoundCloudSize = RegExp(
  r'-(?:large|small|badge|tiny|mini|t67x67|t120x120|t200x200|t300x300)\.',
  caseSensitive: false,
);

List<String> highResYouTubeCandidates(String? url) {
  if (url == null || url.trim().isEmpty) return const [];
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      (uri.hasPort && uri.port != 443) ||
      !_youtubeThumbHosts.contains(uri.host)) {
    return [url];
  }
  final match = _upgradeableYouTubePath.firstMatch(uri.path);
  if (match == null) return [url];
  final prefix = match.group(1)!;
  final ext = match.group(2)!;
  final origin = '${uri.scheme}://${uri.host}';
  final ordered = <String>[
    '$origin${prefix}maxresdefault.$ext',
    '$origin${prefix}sddefault.$ext',
    url,
  ];
  return ordered.toSet().toList(growable: false);
}

class TrackArtwork extends StatefulWidget {
  const TrackArtwork({
    super.key,
    this.path,
    this.url,
    this.size = 56,
    this.upgradeHighRes = false,
    this.borderRadius,
    this.showBorder = true,
  });
  final String? path, url;
  final double size;
  final bool upgradeHighRes;
  final double? borderRadius;
  final bool showBorder;

  @override
  State<TrackArtwork> createState() => _TrackArtworkState();
}

class _TrackArtworkState extends State<TrackArtwork> {
  int _candidateIndex = 0;

  @override
  void didUpdateWidget(covariant TrackArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.upgradeHighRes != widget.upgradeHighRes) {
      _candidateIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: light
              ? [palette.raised, palette.selection]
              : const [Color(0xff23242b), Color(0xff14151a)],
        ),
      ),
      child: Icon(
        Icons.music_note_rounded,
        color: palette.muted,
        size: size * .44,
      ),
    );

    final useUpgrade = widget.upgradeHighRes || size >= 140;
    final rawCandidates = useUpgrade
        ? highResYouTubeCandidates(widget.url)
        : (widget.url != null && widget.url!.isNotEmpty
              ? [widget.url!]
              : const <String>[]);
    final candidates = <String>{
      for (final item in rawCandidates)
        if (useUpgrade && _lowResSoundCloudSize.hasMatch(item))
          item.replaceFirst(_lowResSoundCloudSize, '-t500x500.'),
      ...rawCandidates,
    }.toList(growable: false);
    final activeUrl = candidates.isEmpty
        ? null
        : candidates[_candidateIndex.clamp(0, candidates.length - 1)];

    final uri = Uri.tryParse(activeUrl ?? '');
    final hasArtworkUrl =
        uri != null &&
        uri.scheme == 'https' &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443) &&
        (_youtubeThumbHosts.contains(uri.host) ||
            uri.host.endsWith('.sndcdn.com'));

    final dpr = MediaQuery.devicePixelRatioOf(context);
    // For 16:9 covers cropped with BoxFit.cover into a square, decode width
    // needs ~2.2x the square edge so the vertical axis stays >= 1:1 native px.
    final decodeWidth = widget.upgradeHighRes
        ? (size * dpr * 2.2).round().clamp(640, 1440)
        : (size * dpr).round().clamp(48, size >= 140 ? 1024 : 512);
    final quality = widget.upgradeHighRes
        ? FilterQuality.high
        : (size >= 140 ? FilterQuality.medium : FilterQuality.low);

    final localImage = localArtwork(
      widget.path,
      size: size,
      cacheWidth: decodeWidth,
      gaplessPlayback: true,
      filterQuality: quality,
      isAntiAlias: widget.upgradeHighRes,
      errorBuilder: (_, _, _) => placeholder,
    );
    final fallbackVisual = localImage ?? placeholder;
    Widget? image = localImage;
    // On Now Playing (upgradeHighRes), prefer high-res remote artwork over
    // tiny cached offline thumbnails, showing local art while loading/offline.
    if (hasArtworkUrl && (image == null || widget.upgradeHighRes)) {
      final netImg = Image.network(
        uri.toString(),
        width: size,
        height: size,
        cacheWidth: decodeWidth,
        gaplessPlayback: true,
        fit: BoxFit.cover,
        filterQuality: quality,
        isAntiAlias: widget.upgradeHighRes,
        frameBuilder: localImage == null
            ? null
            : (_, child, frame, wasSynchronouslyLoaded) =>
                  wasSynchronouslyLoaded || frame != null ? child : localImage,
        errorBuilder: (_, _, _) {
          if (_candidateIndex + 1 < candidates.length) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() => _candidateIndex += 1);
              }
            });
          }
          return fallbackVisual;
        },
      );
      image = isLetterboxedYouTubeThumbnail(activeUrl)
          ? Transform.scale(scale: 1.36, child: netImg)
          : netImg;
    }

    final radius = widget.borderRadius ?? (size > 80 ? 18.0 : 10.0);
    final innerRadius = (radius - (widget.showBorder ? 1.0 : 0.0)).clamp(
      0.0,
      double.infinity,
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: widget.showBorder ? Border.all(color: palette.border) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(innerRadius),
        child: image ?? placeholder,
      ),
    );
  }
}

class PreviewCard extends StatelessWidget {
  const PreviewCard({
    super.key,
    required this.track,
    required this.busy,
    required this.onDownload,
    required this.onClose,
  });
  final OfflineTrack track;
  final bool busy;
  final VoidCallback onDownload, onClose;

  @override
  Widget build(BuildContext context) => LiquidGlassCard(
    borderRadius: 18,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TrackArtwork(url: track.artworkUrl, size: 58),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.provider == 'youtube' ? 'YOUTUBE' : 'SOUNDCLOUD',
                    style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                      color: context.palette.muted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    track.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  if (track.artist.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.palette.muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Đóng thông tin bài',
              onPressed: busy ? null : onClose,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Thời lượng ${formatTime(track.durationMs)}',
          style: TextStyle(fontSize: 11.5, color: context.palette.muted),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: playButtonStyle(context),
          onPressed: busy ? null : onDownload,
          icon: busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded, size: 18),
          label: Text(busy ? 'Đang thêm vào hàng tải…' : 'Tải để nghe offline'),
        ),
      ],
    ),
  );
}

class PlaylistPreviewCard extends StatelessWidget {
  const PlaylistPreviewCard({
    super.key,
    required this.playlist,
    required this.busy,
    required this.onDownload,
    required this.onClose,
  });

  final PlaylistPreview playlist;
  final bool busy;
  final VoidCallback onDownload, onClose;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    final palette = context.palette;
    return LiquidGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      gradient: light
          ? palette.surfaceGradient
          : const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0x409c5633), Color(0xee15161c)],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TrackArtwork(url: playlist.artworkUrl, size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Playlist SoundCloud',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: light
                            ? const Color(0xff9c5633)
                            : const Color(0xffdca27d),
                      ),
                    ),
                  const SizedBox(height: 5),
                  Text(
                    playlist.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  if (playlist.uploader.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      playlist.uploader,
                      style: TextStyle(
                        color: context.palette.muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Đóng thông tin playlist',
              onPressed: busy ? null : onClose,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Danh sách gồm ${playlist.tracks.length} bài hát',
          style: TextStyle(fontSize: 11.5, color: context.palette.muted),
        ),
        const SizedBox(height: 12),
          FilledButton.icon(
            style: playButtonStyle(context),
            onPressed: busy ? null : onDownload,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded, size: 18),
            label: Text(
              busy ? 'Đang thêm vào hàng tải…' : 'Tải vào Playlist offline',
            ),
          ),
        ],
      ),
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.busy,
    required this.selected,
    required this.onPlay,
    required this.onRetry,
    required this.onRemove,
    this.onAddToPlaylist,
  });
  final OfflineTrack track;
  final bool busy, selected;
  final VoidCallback onPlay, onRetry, onRemove;
  final VoidCallback? onAddToPlaylist;

  String get _status => switch (track.status) {
    'completed' => '${formatTime(track.durationMs)} · Đã tải',
    'downloading' =>
      track.progress == null
          ? 'Đang tải…'
          : 'Đang tải ${(track.progress! * 100).toInt()}%',
    'queued' => 'Đang chờ mạng / lượt tải',
    'restarting' => 'Đang chuẩn bị tải lại…',
    'stopped' => 'Đã tạm dừng',
    'removing' => 'Đang xóa…',
    _ => track.error ?? 'Tải chưa hoàn tất. Có thể thử lại.',
  };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? (light ? palette.selection : const Color(0x1fffffff))
            : (light ? palette.surface : const Color(0xa814151a)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected
                ? (light ? palette.action.withValues(alpha: 0.35) : const Color(0x38ffffff))
                : palette.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: track.isReady ? onPlay : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        TrackArtwork(
                          path: track.artworkPath,
                          url: track.artworkUrl,
                          size: 46,
                        ),
                        if (selected)
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Center(
                              child: EqualizerBars(active: true, size: 16),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                              color: selected ? palette.action : palette.text,
                            ),
                          ),
                          if (track.artist.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.muted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                track.isReady
                                    ? Icons.check_rounded
                                    : (track.provider == 'youtube'
                                          ? Icons.smart_display_rounded
                                          : Icons.cloud_outlined),
                                size: 12,
                                color: track.status == 'failed'
                                    ? Theme.of(context).colorScheme.error
                                    : palette.muted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _status,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: track.status == 'failed'
                                        ? Theme.of(context).colorScheme.error
                                        : palette.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (busy)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else if (track.isReady)
                      IconButton(
                        tooltip: 'Phát ${track.title}',
                        onPressed: onPlay,
                        icon: Icon(
                          selected
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_arrow_rounded,
                          color: selected ? palette.action : palette.text,
                        ),
                      )
                    else if (!track.isActive && track.status != 'removing')
                      IconButton(
                        tooltip: 'Thử tải lại ${track.title}',
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    PopupMenuButton<String>(
                      tooltip: 'Tùy chọn ${track.title}',
                      enabled: !busy,
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        color: palette.muted,
                      ),
                      onSelected: (action) {
                        if (action == 'playlist') {
                          onAddToPlaylist?.call();
                        } else {
                          onRemove();
                        }
                      },
                      itemBuilder: (_) => [
                        if (onAddToPlaylist != null)
                          const PopupMenuItem(
                            value: 'playlist',
                            child: Text('Thêm vào playlist'),
                          ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text(
                            track.isReady ? 'Xóa bản tải' : 'Hủy / xóa bản tải',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (track.status == 'downloading') ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: track.progress,
                      minHeight: 3,
                      backgroundColor: palette.border,
                      color: palette.action,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
