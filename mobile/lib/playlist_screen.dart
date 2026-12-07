import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_controller.dart';
import 'app_theme.dart';
import 'discovery_screen.dart';
import 'models.dart';
import 'platform_bridge.dart';
import 'track_actions.dart';
import 'track_widgets.dart';

Future<void> createLocalPlaylist(
  BuildContext context,
  MusicController controller, {
  OfflineTrack? initialTrack,
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => const _PlaylistNameDialog(),
  );
  if (name != null) {
    await controller.createPlaylist(name, initialTrack: initialTrack);
  }
}

class _PlaylistNameDialog extends StatefulWidget {
  const _PlaylistNameDialog();

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
  String _name = '';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AlertDialog(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: palette.border),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: palette.selection,
              border: Border.all(color: palette.border),
            ),
            child: Icon(
              Icons.queue_music_rounded,
              color: palette.action,
            ),
          ),
          const Text(
            'Tạo playlist mới',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Lưu lại những giai điệu dành riêng cho bạn.',
            style: TextStyle(fontSize: 12.5, color: palette.muted),
          ),
        ],
      ),
      content: TextField(
        autofocus: true,
        maxLength: 80,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Tên playlist',
          hintText: 'Ví dụ: Những ngày rất chill',
        ),
        onChanged: (name) => setState(() => _name = name.trim()),
        onSubmitted: (_) {
          if (_name.isNotEmpty) Navigator.pop(context, _name);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: playButtonStyle(context),
          onPressed: _name.isEmpty ? null : () => Navigator.pop(context, _name),
          child: const Text('Tạo'),
        ),
      ],
    );
  }
}

Future<void> pickLocalPlaylist(
  BuildContext context,
  MusicController controller,
  OfflineTrack track,
) async {
  final playlists = controller.snapshot.playlists;
  if (playlists.isEmpty) {
    await createLocalPlaylist(context, controller, initialTrack: track);
    return;
  }
  final id = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Thêm vào danh sách phát'),
      children: [
        for (final playlist in playlists)
          ListTile(
            enabled: !playlist.trackIds.contains(track.id),
            leading: Icon(
              Icons.queue_music_rounded,
              color: context.palette.action,
            ),
            title: Text(playlist.name),
            subtitle: playlist.trackIds.contains(track.id)
                ? const Text('Đã thêm')
                : Text('${playlist.trackIds.length} bài hát'),
            onTap: playlist.trackIds.contains(track.id)
                ? null
                : () => Navigator.pop(context, playlist.id),
          ),
      ],
    ),
  );
  if (id != null && context.mounted) await controller.addToPlaylist(id, track);
}

Future<void> pickWebPlaylist(
  BuildContext context,
  AndroidMusicPlatform platform,
  String songId,
  PlaybackQueueItem song,
) async {
  try {
    final collections = await loadAccountCollections(platform);
    final playlists = AccountPlaylist.readAll(collections['playlists']);
    if (!context.mounted) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Thêm vào playlist tài khoản'),
        children: [
          for (final playlist in playlists)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, playlist.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(playlist.name),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '+ Tạo playlist mới',
                style: TextStyle(
                  color: context.palette.action,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (!context.mounted || selected == null) return;
    final name = selected.isEmpty
        ? await showDialog<String>(
            context: context,
            builder: (_) => const _PlaylistNameDialog(),
          )
        : null;
    if (!context.mounted || (selected.isEmpty && name == null)) return;
    await platform.saveWebPlaylistSong(
      {
        'id': songId,
        'title': song.title,
        'artist': song.artist,
        'sourceUrl': song.url,
        'thumbnail': ?song.artworkUrl,
      },
      playlistId: selected.isEmpty ? null : selected,
      playlistName: name,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bài hát đã có trong playlist.')),
      );
    }
  } on PlatformException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Chưa mở được playlist.')),
      );
    }
  }
}

enum AddToPlaylistChoice { downloadOffline, existingPlaylist }

Future<void> promptAddToPlaylist(
  BuildContext context,
  MusicController controller, {
  required PlaybackQueueItem song,
  String? songId,
  String? rawTrackId,
}) async {
  final ready = controller.tracks
      .where(
        (track) =>
            track.isReady &&
            (track.sourceUrl == song.url ||
                (rawTrackId != null && track.id == rawTrackId)),
      )
      .firstOrNull;

  final effectiveTrackId =
      ready?.id ??
      rawTrackId ??
      (songId != null && RegExp(r'^(youtube|soundcloud)_').hasMatch(songId)
          ? songId
          : (songId != null && songId.length == 11
                ? 'youtube_$songId'
                : deriveTrackId(song.url)));

  final choice = await showModalBottomSheet<AddToPlaylistChoice>(
    context: context,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TrackArtwork(url: song.artworkUrl, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.palette.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(height: 32, color: context.palette.border),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: context.palette.selection,
                ),
                child: Icon(
                  Icons.download_for_offline_rounded,
                  color: context.palette.action,
                ),
              ),
              title: const Text(
                'Tải và thêm vào playlist offline',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Tải về thiết bị và tự động gắn vào playlist offline.',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () =>
                  Navigator.pop(context, AddToPlaylistChoice.downloadOffline),
            ),
            const SizedBox(height: 6),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: context.palette.selection,
                ),
                child: Icon(
                  Icons.playlist_add_rounded,
                  color: context.palette.action,
                ),
              ),
              title: const Text(
                'Thêm ngay vào playlist có sẵn',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Thêm vào playlist tài khoản web hoặc playlist offline.',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () =>
                  Navigator.pop(context, AddToPlaylistChoice.existingPlaylist),
            ),
          ],
        ),
      ),
    ),
  );

  if (!context.mounted || choice == null) return;

  if (choice == AddToPlaylistChoice.downloadOffline) {
    await _handleDownloadAndAddToPlaylist(
      context,
      controller,
      song,
      effectiveTrackId,
    );
  } else {
    await _handleAddToExistingPlaylist(
      context,
      controller,
      song,
      songId,
      ready,
      effectiveTrackId,
    );
  }
}

Future<void> _handleDownloadAndAddToPlaylist(
  BuildContext context,
  MusicController controller,
  PlaybackQueueItem song,
  String trackId,
) async {
  final playlists = controller.snapshot.playlists;
  final selected = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Chọn playlist offline'),
      children: [
        for (final playlist in playlists)
          ListTile(
            enabled: !playlist.trackIds.contains(trackId),
            title: Text(playlist.name),
            subtitle: playlist.trackIds.contains(trackId)
                ? const Text('Đã có trong playlist')
                : Text('${playlist.trackIds.length} bài'),
            onTap: playlist.trackIds.contains(trackId)
                ? null
                : () => Navigator.pop(context, playlist.id),
          ),
        ListTile(
          leading: Icon(Icons.add_rounded, color: context.palette.action),
          title: const Text('Tạo playlist mới'),
          onTap: () => Navigator.pop(context, '__new__'),
        ),
      ],
    ),
  );

  if (!context.mounted || selected == null) return;

  if (selected == '__new__') {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _PlaylistNameDialog(),
    );
    if (!context.mounted || name == null || name.isEmpty) return;
    try {
      await controller.createPlaylist(
        name,
        trackId: trackId,
        url: song.url,
        enqueueIfMissing: true,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã tạo “$name” và bắt đầu tải bài hát.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chưa tạo được playlist: $e')),
        );
      }
    }
  } else {
    try {
      await controller.enqueueAndAddToPlaylist(
        selected,
        trackId,
        url: song.url,
      );
      final playlist = playlists.where((p) => p.id == selected).firstOrNull;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đang tải và sẽ tự động thêm vào “${playlist?.name ?? 'playlist'}”.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chưa thêm được bài vào playlist: $e')),
        );
      }
    }
  }
}

Future<void> _handleAddToExistingPlaylist(
  BuildContext context,
  MusicController controller,
  PlaybackQueueItem song,
  String? songId,
  OfflineTrack? readyTrack,
  String trackId,
) async {
  final platform = controller.platform;
  final account = controller.snapshot.account;

  if (account != null && platform is AndroidMusicPlatform) {
    final id =
        songId ??
        (trackId.startsWith('youtube_')
            ? trackId.replaceFirst('youtube_', '')
            : trackId);
    await pickWebPlaylist(context, platform, id, song);
    return;
  }

  if (readyTrack != null) {
    await pickLocalPlaylist(context, controller, readyTrack);
    return;
  }

  final proceed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Bài chưa có trên máy'),
      content: const Text(
        'Bài hát này chưa được tải về máy nên chưa thể thêm trực tiếp vào playlist offline.\n\n'
        'Bạn có thể chọn "Tải và thêm vào playlist offline" hoặc đăng nhập tài khoản để lưu vào playlist online.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Đóng'),
        ),
        FilledButton(
          style: playButtonStyle(context),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Tải và thêm vào playlist offline'),
        ),
      ],
    ),
  );

  if (proceed == true && context.mounted) {
    await _handleDownloadAndAddToPlaylist(context, controller, song, trackId);
  }
}

Future<Map<String, dynamic>> loadAccountCollections(
  AndroidMusicPlatform? platform,
) async {
  final raw = await platform?.getProfileCollections();
  return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
}

Widget accountSongTile(
  MusicController controller,
  PlaybackQueueItem song,
  List<PlaybackQueueItem> queue, {
  Widget? trailing,
  bool inPlaylist = false,
}) => Builder(
  builder: (context) {
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: light ? palette.surface : const Color(0xa814151a),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.border),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 4,
          ),
          leading: TrackArtwork(url: song.artworkUrl, size: 46),
          title: Text(
            song.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          subtitle: Text(
            song.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: palette.muted),
          ),
          trailing: trailing,
          onTap: () => controller.playSource(
            song.url,
            queue: queue.map((item) => item.url),
            queueItems: queue,
            playlistArtworkUrls: inPlaylist
                ? queue.map((item) => item.artworkUrl)
                : null,
          ),
        ),
      ),
    );
  },
);

class AccountPlaylistDetail extends StatefulWidget {
  const AccountPlaylistDetail({
    super.key,
    required this.controller,
    required this.playlist,
    required this.onReturn,
  });

  final MusicController controller;
  final AccountPlaylist playlist;
  final VoidCallback onReturn;

  @override
  State<AccountPlaylistDetail> createState() => _AccountPlaylistDetailState();
}

class _AccountPlaylistDetailState extends State<AccountPlaylistDetail> {
  late Map<String, PlaybackQueueItem> _entries;
  final _pending = <String>{};
  bool _savingOffline = false;

  @override
  void initState() {
    super.initState();
    _entries = Map.of(widget.playlist.songs);
  }

  Future<void> _saveAsOfflinePlaylist() async {
    if (_entries.isEmpty || _savingOffline) return;
    setState(() => _savingOffline = true);
    try {
      await widget.controller.saveAccountPlaylistOffline(
        AccountPlaylist(
          widget.playlist.id,
          widget.playlist.name,
          _entries,
          source: widget.playlist.source,
          isLiked: widget.playlist.isLiked,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu “${widget.playlist.name}” vào Playlist offline.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa lưu được playlist offline. Hãy thử lại.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingOffline = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final platform = controller.platform;
    final isYouTube = widget.playlist.isYouTube;
    final light = Theme.of(context).brightness == Brightness.light;
    final queue = _entries.values.toList();
    final urls = _entries.values.map((s) => s.artworkUrl).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.playlist.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 24),
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.palette.border)),
            ),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(19),
                    boxShadow: [
                      BoxShadow(
                        color: isYouTube
                            ? const Color(0x33ff5c70)
                            : (light
                                  ? const Color(0x1f000000)
                                  : const Color(0x4d000000)),
                        blurRadius: 36,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: PlaylistArtwork(urls: urls, size: 180),
                ),
                const SizedBox(height: 18),
                if (isYouTube) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: light
                          ? const Color(0xffffeef1)
                          : const Color(0x2eff5c70),
                      border: Border.all(
                        color: light
                            ? const Color(0x57d6455d)
                            : const Color(0x66ff6b8b),
                      ),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'YouTube · Chỉ đọc',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: light
                            ? const Color(0xffb8324a)
                            : const Color(0xffff9aa8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  widget.playlist.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isYouTube
                      ? '${_entries.length} bài · YouTube'
                      : '${_entries.length} bài',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.palette.muted,
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: playButtonStyle(context),
                      onPressed: _entries.isEmpty
                          ? null
                          : () => controller.playAccountPlaylist(
                              AccountPlaylist(
                                widget.playlist.id,
                                widget.playlist.name,
                                _entries,
                                source: widget.playlist.source,
                                isLiked: widget.playlist.isLiked,
                              ),
                              shuffle: false,
                            ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Phát tất cả'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        side: BorderSide(color: context.palette.border),
                      ),
                      onPressed: _entries.isEmpty
                          ? null
                          : () => controller.playAccountPlaylist(
                              AccountPlaylist(
                                widget.playlist.id,
                                widget.playlist.name,
                                _entries,
                                source: widget.playlist.source,
                                isLiked: widget.playlist.isLiked,
                              ),
                              shuffle: true,
                            ),
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Trộn bài'),
                    ),
                    if (isYouTube)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                          side: BorderSide(
                            color: light
                                ? const Color(0x57d6455d)
                                : const Color(0x57ff5c70),
                          ),
                        ),
                        onPressed: _entries.isEmpty || _savingOffline
                            ? null
                            : _saveAsOfflinePlaylist,
                        icon: const Icon(
                          Icons.download_for_offline_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _savingOffline
                              ? 'Đang lưu...'
                              : 'Lưu thành Playlist offline',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (_entries.isEmpty)
            const DataMessage(message: 'Chưa có bài nào trong playlist này.'),
          for (final MapEntry(key: songId, value: song) in _entries.entries)
            accountSongTile(
              controller,
              song,
              queue,
              inPlaylist: true,
              trailing: TrackMenu(
                title: song.title,
                artist: song.artist,
                artworkUrl: song.artworkUrl,
                inPlaylist: !isYouTube,
                onSelected: (action) async {
                  if (platform is! AndroidMusicPlatform) return;
                  switch (action) {
                    case TrackAction.share:
                      await shareSong(context, controller, song.url);
                    case TrackAction.playlist:
                      await promptAddToPlaylist(
                        context,
                        controller,
                        song: song,
                        songId: songId,
                      );
                    case TrackAction.queue:
                      enqueueSong(context, controller, song);
                    case TrackAction.info:
                      await showTrackInfo(context, song);
                    case TrackAction.remove:
                      if (isYouTube) return;
                      if (!_pending.add(songId)) return;
                      try {
                        await platform.removeWebPlaylistSong(
                          widget.playlist.id,
                          songId,
                        );
                        if (context.mounted) {
                          setState(() => _entries.remove(songId));
                        }
                      } on PlatformException catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                error.message ?? 'Chưa xóa được bài hát.',
                              ),
                            ),
                          );
                        }
                      } finally {
                        _pending.remove(songId);
                      }
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

class AccountPlaylistTile extends StatelessWidget {
  const AccountPlaylistTile({
    super.key,
    required this.controller,
    required this.playlist,
    required this.onReturn,
    this.cardWidth,
  });

  final MusicController controller;
  final AccountPlaylist playlist;
  final VoidCallback onReturn;
  final double? cardWidth;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    final isYouTube = playlist.isYouTube;
    final isLiked = isYouTube && playlist.isLiked;
    if (cardWidth case final width?) {
      final Gradient? cardGradient = isLiked
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: light
                  ? const [Color(0xfffff1f4), Color(0xfff6eefa)]
                  : const [Color(0xff40182a), Color(0xff20182e)],
            )
          : isYouTube
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: light
                  ? const [Color(0xfffff4f5), Color(0xfff5f3fa)]
                  : const [Color(0xff341922), Color(0xff191927)],
            )
          : null;
      final Color? cardBorderColor = isLiked
          ? const Color(0x6bff6b8b)
          : isYouTube
          ? const Color(0x57ff5c70)
          : null;
      final String? sourceBadge = isLiked
          ? '♥ YouTube'
          : isYouTube
          ? '▶ YouTube'
          : null;
      return _PlaylistCard(
        name: playlist.name,
        count: playlist.songs.length,
        offline: false,
        width: width,
        cardGradient: cardGradient,
        cardBorderColor: cardBorderColor,
        sourceBadge: sourceBadge,
        subtitleOverride: isYouTube
            ? '${playlist.songs.length} bài · YouTube'
            : null,
        artwork: PlaylistArtwork(
          urls: playlist.songs.values.map((song) => song.artworkUrl).toList(),
          size: width - 22,
        ),
        onTap: () => _open(context),
        onPlay: playlist.songs.isEmpty
            ? null
            : () => controller.playAccountPlaylist(playlist),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        isLiked
            ? Icons.favorite_rounded
            : isYouTube
            ? Icons.play_circle_outline_rounded
            : Icons.queue_music_rounded,
        color: isYouTube ? const Color(0xffff6b8b) : context.palette.action,
      ),
      title: Text(playlist.name),
      subtitle: Text(
        isYouTube
            ? '${playlist.songs.length} bài · YouTube'
            : '${playlist.songs.length} bài',
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => _open(context),
    );
  }

  Future<void> _open(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AccountPlaylistDetail(
          controller: controller,
          playlist: playlist,
          onReturn: onReturn,
        ),
      ),
    );
    if (context.mounted) onReturn();
  }
}

class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({
    super.key,
    required this.controller,
    required this.active,
  });
  final MusicController controller;
  final bool active;

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  Future<Map<String, dynamic>>? _collections;
  String? _accountKey;
  int _youtubeRevision = 0;

  @override
  void initState() {
    super.initState();
    _youtubeRevision = widget.controller.youtubeRevision;
    _updateAccount();
  }

  @override
  void didUpdateWidget(covariant PlaylistScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ytChanged = widget.controller.youtubeRevision != _youtubeRevision;
    if (ytChanged) {
      _youtubeRevision = widget.controller.youtubeRevision;
    }
    _updateAccount(reopened: (widget.active && !oldWidget.active) || ytChanged);
  }

  void _updateAccount({bool reopened = false}) {
    final account = widget.controller.snapshot.account;
    final key = account?.id ?? account?.username;
    final changed = key != _accountKey;
    if (changed) {
      _accountKey = key;
      _collections = null;
    }
    if (widget.active && key != null && (_collections == null || reopened)) {
      _loadAccount();
    }
  }

  void _loadAccount() {
    final platform = widget.controller.platform;
    _collections = loadAccountCollections(
      platform is AndroidMusicPlatform ? platform : null,
    );
  }

  void _refreshAccount() {
    if (_accountKey != null) setState(_loadAccount);
  }

  Future<void> _createWebPlaylist() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _PlaylistNameDialog(),
    );
    if (name == null || !mounted) return;
    final platform = widget.controller.platform;
    if (platform is! AndroidMusicPlatform) return;
    try {
      await platform.saveWebPlaylistSong(const {}, playlistName: name);
      if (mounted) _refreshAccount();
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Chưa tạo được playlist.')),
        );
      }
    }
  }

  Widget _accountPlaylists() => FutureBuilder(
    future: _collections,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: LinearProgressIndicator(
            semanticsLabel: 'Đang tải playlist tài khoản',
          ),
        );
      }
      if (snapshot.hasError) {
        return DataMessage(
          message: 'Chưa tải được playlist tài khoản.',
          onRetry: _refreshAccount,
        );
      }
      final rawPlaylists = AccountPlaylist.readAll(snapshot.data?['playlists']);
      final playlists = [
        ...rawPlaylists.where((p) => p.isYouTube && p.isLiked),
        ...rawPlaylists.where((p) => p.isYouTube && !p.isLiked),
        ...rawPlaylists.where((p) => !p.isYouTube),
      ];
      return _playlistGrid(
        playlists.length + 1,
        (index, width) {
          if (index == playlists.length) {
            return _PlaylistCreateCard(
              width: width,
              onTap: _createWebPlaylist,
            );
          }
          return AccountPlaylistTile(
            controller: widget.controller,
            playlist: playlists[index],
            onReturn: _refreshAccount,
            cardWidth: width,
          );
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final playlists = controller.snapshot.playlists;
    final error = controller.snapshot.playlistError;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          sliver: SliverList.list(
            children: [
              const Text(
                'Playlist của bạn',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Quản lý danh sách phát đồng bộ và lưu offline.',
                style: TextStyle(color: context.palette.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 20),

              // 1. Playlist tài khoản (.playlist-section)
              if (_collections != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Playlist tài khoản',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (controller.youtubeStatus.connected) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.light
                                    ? const Color(0xffffeef1)
                                    : const Color(0x2eff5c70),
                                border: Border.all(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.light
                                      ? const Color(0x57d6455d)
                                      : const Color(0x57ff5c70),
                                ),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '+ YouTube',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.light
                                      ? const Color(0xffb8324a)
                                      : const Color(0xffff9aa8),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Làm mới playlist tài khoản',
                      onPressed: _refreshAccount,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _accountPlaylists(),
                const SizedBox(height: 28),
              ],

              // 2. Playlist offline (.playlist-section)
              Row(
                children: const [
                  Expanded(
                    child: Text(
                      'Playlist offline',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (error != null)
                DataMessage(message: error)
              else if (controller.loading)
                const Center(child: CircularProgressIndicator())
              else
                _playlistGrid(playlists.length + 1, (index, width) {
                  if (index == playlists.length) {
                    return _PlaylistCreateCard(
                      width: width,
                      onTap: () => createLocalPlaylist(context, controller),
                    );
                  }
                  final playlist = playlists[index];
                  final readyTracks = controller.tracks
                      .where(
                        (track) =>
                            playlist.trackIds.contains(track.id) &&
                            track.isReady,
                      )
                      .toList();
                  return _PlaylistCard(
                    name: playlist.name,
                    count: playlist.trackIds.length,
                    offline: true,
                    width: width,
                    artwork: PlaylistArtwork(
                      tracks: controller.tracks
                          .where(
                            (track) => playlist.trackIds.contains(track.id),
                          )
                          .toList(),
                      size: width - 22,
                    ),
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PlaylistDetail(
                          controller: controller,
                          playlistId: playlist.id,
                        ),
                      ),
                    ),
                    onPlay: readyTracks.isEmpty
                        ? null
                        : () => controller.play(
                            readyTracks.first,
                            queueIds: readyTracks.map((t) => t.id).toList(),
                            playlistId: playlist.id,
                          ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _playlistGrid(
  int count,
  Widget Function(int index, double width) item,
) => LayoutBuilder(
  builder: (context, constraints) {
    final columns = constraints.maxWidth > 650 ? 3 : 2;
    final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
    return Wrap(
      spacing: 12,
      runSpacing: 14,
      children: [
        for (var index = 0; index < count; index++) item(index, width),
      ],
    );
  },
);

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({
    required this.name,
    required this.count,
    required this.width,
    required this.artwork,
    required this.onTap,
    this.offline = true,
    this.onPlay,
    this.cardGradient,
    this.cardBorderColor,
    this.sourceBadge,
    this.subtitleOverride,
  });
  final String name;
  final int count;
  final double width;
  final Widget artwork;
  final VoidCallback onTap;
  final bool offline;
  final VoidCallback? onPlay;
  final Gradient? cardGradient;
  final Color? cardBorderColor;
  final String? sourceBadge;
  final String? subtitleOverride;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    final palette = context.palette;
    return SizedBox(
      width: width,
      child: LiquidGlassCard(
        borderRadius: 16,
        padding: const EdgeInsets.all(11),
        gradient: cardGradient ?? (light ? palette.surfaceGradient : null),
        borderColor: cardBorderColor ?? (light ? palette.border : null),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                artwork,
                if (sourceBadge != null)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: light
                            ? const Color(0xe6ffffff)
                            : const Color(0xc71a0e18),
                        border: Border.all(
                          color: light
                              ? const Color(0x66d6455d)
                              : const Color(0x7aff6b8b),
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        sourceBadge!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: light
                              ? const Color(0xffb8324a)
                              : const Color(0xffffb3c1),
                        ),
                      ),
                    ),
                  ),
                if (onPlay != null && count > 0)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Semantics(
                      button: true,
                      label: 'Phát $name',
                      child: Tooltip(
                        message: 'Phát $name',
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onPlay,
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xd809090b),
                                    border: Border.all(
                                      color: const Color(0x66ffffff),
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
            const SizedBox(height: 12),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitleOverride ??
                  '$count bài hát · ${offline ? "Trên thiết bị" : "Tài khoản"}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ tạo Playlist mới
class _PlaylistCreateCard extends StatelessWidget {
  const _PlaylistCreateCard({required this.width, required this.onTap});
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final textHeight = MediaQuery.textScalerOf(context).scale(42);
    return SizedBox(
      width: width,
      height: (width - 22) + 22 + 12 + textHeight,
      child: Material(
        color: light ? palette.surface : const Color(0x8814151a),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.selection,
                      border: Border.all(color: palette.border),
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 24,
                      color: palette.action,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tạo playlist mới',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lưu bài hát yêu thích của bạn',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PlaylistDetail extends StatelessWidget {
  const PlaylistDetail({
    super.key,
    required this.controller,
    required this.playlistId,
  });
  final MusicController controller;
  final String playlistId;

  Future<void> _delete(BuildContext context, LocalPlaylist playlist) async {
    final removeDownloads = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa playlist?'),
        content: Text(
          'Xóa “${playlist.name}” và chọn cách xử lý các bản tải. Bài có trong playlist khác vẫn được giữ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ nhạc đã tải'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa cả nhạc đã tải'),
          ),
        ],
      ),
    );
    if (removeDownloads != null && context.mounted) {
      await controller.deletePlaylist(playlist.id, removeDownloads: removeDownloads);
      if (context.mounted &&
          !controller.snapshot.playlists.any(
            (item) => item.id == playlist.id,
          )) {
        Navigator.pop(context);
      }
    }
  }

  Future<void> _add(BuildContext context, List<OfflineTrack> tracks) async {
    final track = await showDialog<OfflineTrack>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Chọn bài đã tải'),
        children: [
          for (final item in tracks)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, item),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: TrackArtwork(path: item.artworkPath, size: 42),
                title: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
    if (track != null) await controller.addToPlaylist(playlistId, track);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final playlist = controller.snapshot.playlists
          .where((item) => item.id == playlistId)
          .firstOrNull;
      final library = {
        for (final track in controller.tracks.where((track) => track.isReady))
          track.id: track,
      };
      final tracks = (playlist?.trackIds ?? [])
          .map((id) => library[id])
          .whereType<OfflineTrack>()
          .toList();
      final available = library.values
          .where((item) => !(playlist?.trackIds.contains(item.id) ?? false))
          .toList();
      final queue = tracks.map((track) => track.id).toList();
      final palette = context.palette;
      final light = Theme.of(context).brightness == Brightness.light;
      return Scaffold(
        appBar: AppBar(
          title: Text(playlist?.name ?? 'Playlist'),
          actions: [
            if (playlist != null)
              IconButton(
                tooltip: 'Xóa playlist',
                onPressed: () => _delete(context, playlist),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
          children: [
            if (controller.error case final error?) DataMessage(message: error),
            if (playlist == null)
              const DataMessage(message: 'Playlist không còn tồn tại.')
            else ...[
              Container(
                padding: const EdgeInsets.only(bottom: 24),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: palette.border)),
                ),
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(19),
                        boxShadow: [
                          BoxShadow(
                            color: light
                                ? const Color(0x1f000000)
                                : const Color(0x4d000000),
                            blurRadius: 36,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: PlaylistArtwork(tracks: tracks, size: 180),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      playlist.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${tracks.length} bài hát · ${formatTime(tracks.fold<int>(0, (total, track) => total + track.durationMs))}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: palette.muted),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          style: playButtonStyle(context),
                          onPressed: tracks.isEmpty
                              ? null
                              : () => controller.play(
                                  tracks.first,
                                  queueIds: queue,
                                  playlistId: playlistId,
                                ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Phát'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: palette.border),
                          ),
                          onPressed: tracks.isEmpty
                              ? null
                              : () {
                                  final shuffled = List<OfflineTrack>.from(
                                    tracks,
                                  )..shuffle();
                                  controller.play(
                                    shuffled.first,
                                    queueIds: shuffled
                                        .map((t) => t.id)
                                        .toList(),
                                    playlistId: playlistId,
                                  );
                                },
                          icon: const Icon(Icons.shuffle_rounded, size: 17),
                          label: const Text('Trộn bài'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: palette.border),
                          ),
                          onPressed: available.isEmpty
                              ? null
                              : () => _add(context, available),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Thêm bài'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (tracks.isEmpty)
                DataMessage(
                  message: available.isEmpty
                      ? 'Hãy tải bài về thư viện trước.'
                      : 'Chọn bài đã tải để thêm vào playlist.',
                ),
              for (final track in tracks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: controller.playback.trackId == track.id
                        ? (light ? palette.selection : const Color(0x1fffffff))
                        : (light ? palette.surface : const Color(0xa814151a)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: controller.playback.trackId == track.id
                            ? (light
                                  ? palette.action.withValues(alpha: 0.35)
                                  : const Color(0x38ffffff))
                            : palette.border,
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      leading: TrackArtwork(path: track.artworkPath, size: 46),
                      title: Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                      subtitle: Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: palette.muted),
                      ),
                      selected: controller.playback.trackId == track.id,
                      onTap: () => controller.play(track, queueIds: queue, playlistId: playlistId),
                      trailing: TrackMenu(
                        title: track.title,
                        artist: track.artist,
                        artworkUrl: track.artworkUrl,
                        inPlaylist: true,
                        onSelected: (action) {
                          final item = PlaybackQueueItem(
                            url: track.sourceUrl,
                            title: track.title,
                            artist: track.artist,
                            artworkUrl: track.artworkUrl,
                          );
                          switch (action) {
                            case TrackAction.share:
                              shareSong(context, controller, item.url);
                            case TrackAction.playlist:
                              promptAddToPlaylist(
                                context,
                                controller,
                                song: item,
                                rawTrackId: track.id,
                              );
                            case TrackAction.remove:
                              controller.removeFromPlaylist(playlistId, track);
                            case TrackAction.queue:
                              enqueueSong(context, controller, item);
                            case TrackAction.info:
                              showTrackInfo(
                                context,
                                item,
                                durationMs: track.durationMs,
                                artworkPath: track.artworkPath,
                              );
                          }
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

class PlaylistArtwork extends StatelessWidget {
  const PlaylistArtwork({
    super.key,
    this.tracks = const [],
    this.urls = const [],
    required this.size,
  });
  final List<OfflineTrack> tracks;
  final List<String?> urls;
  final double size;

  @override
  Widget build(BuildContext context) {
    final covers = [
      for (final track in tracks.take(4)) (track.artworkPath, track.artworkUrl),
      for (final url in urls.take(4)) (null, url),
    ];
    if (covers.isEmpty) return TrackArtwork(size: size);
    if (covers.length < 4) {
      final (path, url) = covers.first;
      return TrackArtwork(path: path, url: url, size: size);
    }
    final tileSize = size / 2;
    Widget tile((String?, String?) cover) => Expanded(
      child: TrackArtwork(
        path: cover.$1,
        url: cover.$2,
        size: tileSize,
        borderRadius: 0,
        showBorder: false,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          children: [
            Expanded(child: Row(children: [tile(covers[0]), tile(covers[1])])),
            Expanded(child: Row(children: [tile(covers[2]), tile(covers[3])])),
          ],
        ),
      ),
    );
  }
}
