import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bcmusic/app_controller.dart';
import 'package:bcmusic/lyrics.dart';
import 'package:bcmusic/models.dart';
import 'package:bcmusic/platform_bridge.dart';
import 'package:bcmusic/player_controls.dart';

class _StubPlatform implements MusicPlatform {
  final updates = StreamController<LibrarySnapshot>.broadcast(sync: true);

  @override
  Stream<LibrarySnapshot> get events => updates.stream;
  @override
  Future<LibrarySnapshot> getState() async => const LibrarySnapshot();
  @override
  Future<OfflineTrack> resolve(String url) async => throw UnimplementedError();
  @override
  Future<void> enqueue(String id) async {}
  @override
  Future<void> retry(String id) async {}
  @override
  Future<void> remove(String id) async {}
  @override
  Future<void> play(String id, {List<String>? queueIds}) async {}
  @override
  Future<void> playSource(String url, {bool autoTransition = false}) async {}
  @override
  Future<void> createPlaylist(String name, {String? trackId, String? url, bool enqueueIfMissing = false}) async {}
  @override
  Future<void> deletePlaylist(String playlistId, {bool removeDownloads = false}) async {}
  @override
  Future<void> addToPlaylist(String playlistId, String id) async {}
  @override
  Future<void> enqueueAndAddToPlaylist(String playlistId, String id, {String? url}) async {}
  @override
  Future<void> removeFromPlaylist(String playlistId, String id) async {}
  @override
  Future<void> togglePlay() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> setSleepTimer(int? minutes, {bool atEndOfTrack = false}) async {}
  @override
  Future<void> cancelSleepTimer() async {}
  @override
  Future<void> setRepeatMode(String mode) async {}
  @override
  Future<void> setShuffle(bool enabled) async {}
  @override
  Future<void> removeQueueItem(int index) async {}
  @override
  Future<void> reorderQueue(int oldIndex, int newIndex) async {}
  @override
  Future<void> seek(int positionMs) async {}
  @override
  Future<void> skip(int direction) async {}
  @override
  Future<void> openWebsite() async {}
  @override
  Future<void> updatePreferences(Map<String, Object> changes) async {}
  @override
  Future<void> authenticate(String u, String p, {String? displayName}) async {}
  @override
  Future<void> startGoogle() async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<void> clearAccountError() async {}
  @override
  Future<void> saveLyrics(String trackId, String data) async {}
  @override
  Future<String?> getLyrics(String trackId) async => null;
  @override
  Future<PlaylistPreview> resolvePlaylist(String url) async => throw UnimplementedError();
  @override
  Future<LocalPlaylist> importSoundCloudPlaylist({
    required String name,
    required String sourceUrl,
    required List<OfflineTrack> tracks,
  }) async => throw UnimplementedError();
}

class _RecordedCall {
  const _RecordedCall({
    required this.trackId,
    required this.rawTitle,
    required this.rawArtist,
    required this.durationMs,
    this.customTitle,
    this.customArtist,
    required this.forceRefresh,
  });

  final String trackId, rawTitle, rawArtist;
  final int durationMs;
  final String? customTitle, customArtist;
  final bool forceRefresh;
}

class _SpyLyricsRepository extends LyricsRepository {
  final List<_RecordedCall> calls = [];

  @override
  Future<LyricsData> getLyrics({
    required String trackId,
    required String rawTitle,
    required String rawArtist,
    int durationMs = 0,
    String? backendHost,
    String? customTitle,
    String? customArtist,
    bool forceRefresh = false,
  }) async {
    calls.add(
      _RecordedCall(
        trackId: trackId,
        rawTitle: rawTitle,
        rawArtist: rawArtist,
        durationMs: durationMs,
        customTitle: customTitle,
        customArtist: customArtist,
        forceRefresh: forceRefresh,
      ),
    );
    if (customTitle == 'Yellow' && customArtist == 'Coldplay') {
      return const LyricsData(
        status: 'plain',
        source: 'LRCLIB',
        plainLyrics: 'Look at the stars',
      );
    }
    return LyricsData.empty;
  }
}

class _TestableMusicController extends MusicController {
  _TestableMusicController(super.platform, this._repo);
  final LyricsRepository _repo;

  @override
  LyricsRepository get lyricsRepository => _repo;
}

void main() {
  group('Lyrics recovery and metadata extraction', () {
    test('resolveLyricsQuery preserves Artist from title, extracts K-Pop quotes, and strips Official', () {
      final rap = resolveLyricsQuery(
        'Andree Right Hand - Chơi Như Tụi Mỹ | Official MV',
        'Vie Channel - MUSIC',
      );
      expect(rap.artist, 'Andree Right Hand');
      expect(rap.title, 'Chơi Như Tụi Mỹ');

      final kpop = resolveLyricsQuery(
        "BTS (방탄소년단) &#39;Dynamite&#39; Official MV",
        'HYBE LABELS',
      );
      expect(kpop.artist, 'BTS');
      expect(kpop.title, 'Dynamite');

      final vpop = resolveLyricsQuery(
        'CHÚNG TA CỦA TƯƠNG LAI (prod. by Onionn)',
        'Sơn Tùng M-TP Official',
      );
      expect(vpop.artist, 'Sơn Tùng M-TP');
      expect(vpop.title, 'CHÚNG TA CỦA TƯƠNG LAI');
    });

    test('selectLrclibLyrics keeps MV synced lyrics within 90s, prefers exact duration, and rejects long mixes', () {
      const lrc = '[00:08.50]Line one\n[00:14.28]Line two';
      final mv = selectLrclibLyrics(
        [
          {
            'id': 7934876,
            'trackName': 'Chơi Như Tụi Mỹ',
            'artistName': 'Andree Right Hand',
            'duration': 161,
            'syncedLyrics': lrc,
          },
        ],
        title: 'Chơi Như Tụi Mỹ',
        artist: 'Andree Right Hand',
        durationSeconds: 194,
      );
      expect(mv.isSynced, isTrue);
      expect(mv.lines.length, 2);

      final exact = selectLrclibLyrics(
        [
          {
            'id': 1,
            'trackName': 'Dynamite',
            'artistName': 'BTS',
            'duration': 199,
            'syncedLyrics': '[00:01.00]Studio 1\n[00:04.00]Studio 2',
          },
          {
            'id': 2,
            'trackName': 'Dynamite',
            'artistName': 'BTS',
            'duration': 223,
            'syncedLyrics': '[00:02.00]MV 1\n[00:06.00]MV 2',
          },
        ],
        title: 'Dynamite',
        artist: 'BTS',
        durationSeconds: 224,
      );
      expect(exact.isSynced, isTrue);
      expect(exact.lines.first.text, 'MV 1');

      final mix = selectLrclibLyrics(
        [
          {
            'id': 7934876,
            'trackName': 'Chơi Như Tụi Mỹ',
            'artistName': 'Andree Right Hand',
            'duration': 161,
            'syncedLyrics': lrc,
          },
        ],
        title: 'Chơi Như Tụi Mỹ',
        artist: 'Andree Right Hand',
        durationSeconds: 3600,
      );
      expect(mix.isSynced, isFalse);
      expect(mix.status, 'plain');
    });

    testWidgets('NowPlaying uses track.durationMs when playback.durationMs is 0 and supports manual search', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final platform = _StubPlatform();
      final spyRepo = _SpyLyricsRepository();
      final controller = _TestableMusicController(platform, spyRepo);
      await controller.initialize();

      const trackId = 'youtube_yKNxeF4KMsY';
      platform.updates.add(
        const LibrarySnapshot(
          playback: PlaybackState(
            trackId: trackId,
            isPlaying: true,
            positionMs: 0,
            durationMs: 0, // Still buffering in ExoPlayer
            track: OfflineTrack(
              id: trackId,
              title: 'Mystery Clip',
              artist: 'Random Uploader',
              sourceUrl: 'https://www.youtube.com/watch?v=yKNxeF4KMsY',
              provider: 'youtube',
              status: 'streaming',
              durationMs: 224000,
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayerControls(
              controller: controller,
              onAddToPlaylist: (_) {},
              onDownload: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mystery Clip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lời bài hát'));
      await tester.pumpAndSettle();

      expect(spyRepo.calls, isNotEmpty);
      expect(spyRepo.calls.first.durationMs, 224000);

      await tester.tap(find.text('Tìm theo tên khác'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'Yellow');
      await tester.enterText(fields.at(1), 'Coldplay');
      await tester.tap(find.text('Tìm lời'));
      await tester.pumpAndSettle();

      expect(spyRepo.calls.last.customTitle, 'Yellow');
      expect(spyRepo.calls.last.customArtist, 'Coldplay');
      expect(spyRepo.calls.last.forceRefresh, isTrue);
      expect(find.text('Look at the stars'), findsOneWidget);

      controller.dispose();
    });
  });
}
