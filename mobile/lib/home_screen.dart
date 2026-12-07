import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_controller.dart';
import 'app_theme.dart';
import 'library_sort.dart';
import 'models.dart';
import 'track_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    this.soundCloud = false,
    required this.onAddToPlaylist,
    this.onPlaylist,
  });
  final MusicController controller;
  final bool soundCloud;
  final ValueChanged<OfflineTrack> onAddToPlaylist;
  final VoidCallback? onPlaylist;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _LibraryFilter { all, downloaded, listened, pending }

class _HomeScreenState extends State<HomeScreen> {
  _LibraryFilter _filter = _LibraryFilter.all;
  LibrarySort _sort = LibrarySort.recent;
  final _searchController = TextEditingController();
  String _search = '';
  MusicController get controller => widget.controller;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addTrack() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => LinkInputSheet(soundCloud: widget.soundCloud),
    );
    if (text != null && mounted) {
      await controller.inspect(text, soundCloudOnly: widget.soundCloud);
    }
  }

  Future<void> _remove(OfflineTrack track) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(track.isReady ? 'Xóa bản tải?' : 'Hủy bản tải?'),
        content: Text(
          '“${track.title}” sẽ được gỡ khỏi thư viện trên điện thoại này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ lại'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (remove == true) await controller.remove(track);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final tracks = controller.tracks
          .where(
            (track) => !widget.soundCloud || track.provider == 'soundcloud',
          )
          .toList();
      final completed = tracks.where((track) => track.isReady).length;
      final totalMb =
          tracks.fold<int>(0, (total, track) => total + track.bytes) /
          (1024 * 1024);
      final showingHistory = _filter == _LibraryFilter.listened;
      final filtered =
          (showingHistory ? controller.snapshot.listeningHistory : tracks)
              .where(
                (track) => '${track.title} ${track.artist}'
                    .toLowerCase()
                    .contains(_search),
              )
              .where(
                (track) => switch (_filter) {
                  _LibraryFilter.downloaded => track.isReady,
                  _LibraryFilter.pending => !track.isReady,
                  _ => true,
                },
              )
              .toList();
      final visible = showingHistory
          ? filtered
          : sortLibraryTracks(filtered, _sort);

      final palette = context.palette;
      final light = Theme.of(context).brightness == Brightness.light;
      final hasPending = tracks.isNotEmpty && completed < tracks.length;
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            sliver: SliverList.list(
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            widget.soundCloud
                                ? 'SoundCloud'
                                : 'Thư viện offline',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 24,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                            ),
                          ),
                        ),
                        if (widget.soundCloud) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.cloud_outlined,
                            size: 24,
                            color: Color(0xffdca27d),
                          ),
                        ],
                      ],
                    ),
                    FilledButton.icon(
                      style: playButtonStyle(context),
                      onPressed: _addTrack,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        widget.soundCloud ? 'Nhập link' : 'Thêm bài',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Compact storage / SoundCloud summary
                LiquidGlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  gradient: (light || palette.customWallpaper)
                      ? (widget.soundCloud && !light
                            ? const LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [Color(0x309c5633), Color(0x5214151a)],
                              )
                            : palette.surfaceGradient)
                      : LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: widget.soundCloud
                              ? const [Color(0x389c5633), Color(0xb314151a)]
                              : const [Color(0xc81c1d23), Color(0xd8121318)],
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: widget.soundCloud
                                  ? const Color(0x26bb7b4b)
                                  : palette.selection,
                              border: Border.all(color: palette.border),
                            ),
                            child: Icon(
                              widget.soundCloud
                                  ? Icons.cloud_rounded
                                  : Icons.download_done_rounded,
                              size: 20,
                              color: widget.soundCloud
                                  ? const Color(0xffdca27d)
                                  : palette.text,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$completed bài đã tải · ${totalMb.toStringAsFixed(1)} MB',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.soundCloud
                                      ? 'Nhập bài hoặc playlist SoundCloud để nghe offline'
                                      : 'Sẵn sàng phát cả khi không có mạng',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (hasPending) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (completed / tracks.length).clamp(0.0, 1.0),
                            minHeight: 3,
                            backgroundColor: palette.border,
                            color: palette.action,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (controller.resolving) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 10),
                  const Text('Đang lấy thông tin bài…'),
                  const SizedBox(height: 16),
                ],
                if (controller.preview case final track?
                    when !widget.soundCloud ||
                        track.provider == 'soundcloud') ...[
                  PreviewCard(
                    track: track,
                    busy: controller.downloading,
                    onDownload: controller.downloadPreview,
                    onClose: controller.dismissPreview,
                  ),
                  const SizedBox(height: 18),
                ],
                if (controller.playlistPreview case final playlist?
                    when !widget.soundCloud ||
                        playlist.provider == 'soundcloud') ...[
                  PlaylistPreviewCard(
                    playlist: playlist,
                    busy: controller.downloading,
                    onDownload: () async {
                      await controller.downloadPlaylistPreview();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Đã thêm “${playlist.name}” vào Playlist offline và bắt đầu tải ${playlist.tracks.length} bài.',
                            ),
                          ),
                        );
                      }
                    },
                    onClose: controller.dismissPreview,
                  ),
                  const SizedBox(height: 18),
                ],
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final (filter, label) in [
                        (_LibraryFilter.all, 'Tất cả'),
                        (_LibraryFilter.downloaded, 'Đã tải'),
                        if (!widget.soundCloud)
                          (_LibraryFilter.listened, 'Đã nghe'),
                        (_LibraryFilter.pending, 'Đang tải / lỗi'),
                      ])
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(label),
                          labelStyle: TextStyle(
                            color: _filter == filter
                                ? context.palette.action
                                : context.palette.muted,
                            fontWeight: _filter == filter
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                      if (!showingHistory &&
                          tracks.any((track) => track.isReady))
                        ActionChip(
                          avatar: const Icon(Icons.shuffle_rounded, size: 16),
                          label: const Text('Phát ngẫu nhiên'),
                          onPressed: () {
                            final playable = tracks
                                .where((track) => track.isReady)
                                .toList()
                              ..shuffle();
                            controller.play(
                              playable.first,
                              queueIds: [
                                for (final track in playable) track.id,
                              ],
                            );
                          },
                        ),
                      if (widget.onPlaylist case final onPlaylist?)
                        ActionChip(
                          label: const Text('Playlist'),
                          onPressed: onPlaylist,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (tracks.isNotEmpty || showingHistory) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (text) => setState(
                            () => _search = text.toLowerCase().trim(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm trong thư viện…',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _search.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Xóa tìm kiếm',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _search = '');
                                    },
                                  ),
                          ),
                        ),
                      ),
                      if (!showingHistory)
                        PopupMenuButton<LibrarySort>(
                          tooltip: 'Sắp xếp',
                          icon: const Icon(Icons.sort_rounded),
                          initialValue: _sort,
                          onSelected: (sort) => setState(() => _sort = sort),
                          itemBuilder: (context) => [
                            for (final sort in LibrarySort.values)
                              PopupMenuItem<LibrarySort>(
                                value: sort,
                                child: Text(sort.label),
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
          if (controller.loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (showingHistory && visible.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(30, 24, 30, 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 44,
                      color: palette.muted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _search.isEmpty
                          ? 'Chưa có lịch sử nghe'
                          : 'Không tìm thấy bài đã nghe phù hợp',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _search.isEmpty
                          ? 'Các bài bạn phát trên thiết bị này sẽ tự động lưu ở đây.'
                          : 'Thử từ khóa khác hoặc xóa bộ lọc tìm kiếm.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.muted, height: 1.5),
                    ),
                  ],
                ),
              ),
            )
          else if (visible.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(30, 24, 30, 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.music_note_rounded,
                      size: 48,
                      color: palette.muted,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tracks.isEmpty
                          ? 'Chưa có bài đã tải'
                          : 'Không có bài phù hợp',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tracks.isEmpty
                          ? (widget.soundCloud
                                ? 'Dán hoặc chia sẻ link bài từ SoundCloud.'
                                : 'Chia sẻ hoặc dán link YouTube / SoundCloud để nghe mọi lúc.')
                          : 'Thử đổi bộ lọc hoặc từ khóa tìm kiếm.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.muted,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.builder(
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final track = visible[index];
                if (showingHistory) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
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
                          size: 46,
                        ),
                        title: Text(
                          track.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: palette.muted),
                        ),
                        trailing: Icon(
                          Icons.play_arrow_rounded,
                          color: palette.text,
                        ),
                        onTap: () => controller.playSource(track.sourceUrl),
                      ),
                    ),
                  );
                }
                return TrackTile(
                  track: track,
                  busy: controller.isPending(track.id),
                  selected: controller.playback.trackId == track.id,
                  onPlay: () => controller.play(track),
                  onRetry: () => controller.retry(track),
                  onRemove: () => _remove(track),
                  onAddToPlaylist: track.isReady
                      ? () => widget.onAddToPlaylist(track)
                      : null,
                );
              },
            ),
          ),
        ],
      );
    },
  );
}

class LinkInputSheet extends StatefulWidget {
  const LinkInputSheet({super.key, this.soundCloud = false});
  final bool soundCloud;
  @override
  State<LinkInputSheet> createState() => _LinkInputSheetState();
}

class _LinkInputSheetState extends State<LinkInputSheet> {
  final _input = TextEditingController();
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.soundCloud ? 'Từ SoundCloud, đến bạn.' : 'Thêm vào thư viện',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            widget.soundCloud
                ? 'Dán link một bài hoặc playlist SoundCloud.'
                : 'Dán link một bài hoặc chia sẻ từ YouTube / SoundCloud sang BCMusic.',
            style: TextStyle(color: context.palette.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _input,
            autofocus: true,
            maxLines: 3,
            maxLength: 8192,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: widget.soundCloud
                  ? 'Link bài hát hoặc playlist'
                  : 'Link bài hát',
              counterText: '',
              suffixIcon: IconButton(
                tooltip: 'Dán liên kết',
                onPressed: () async {
                  final clipboard = await Clipboard.getData(
                    Clipboard.kTextPlain,
                  );
                  if (mounted && clipboard?.text != null) {
                    _input.text = clipboard!.text!;
                  }
                },
                icon: const Icon(Icons.content_paste_rounded),
              ),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: playButtonStyle(context),
            onPressed: () => Navigator.pop(context, _input.text),
            child: const Text('Xem thông tin bài'),
          ),
        ],
      ),
    ),
  );
}