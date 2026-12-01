import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:bcmusic/app_controller.dart';
import 'package:bcmusic/app_shell.dart';
import 'package:bcmusic/app_theme.dart';
import 'package:bcmusic/discovery.dart';
import 'package:bcmusic/discovery_screen.dart';
import 'package:bcmusic/models.dart';
import 'package:bcmusic/platform_bridge.dart';
import 'package:bcmusic/player_controls.dart';
import 'package:bcmusic/track_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'controller_test.dart' show FakeMusicPlatform;

final _transparentPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _FakeImageHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeImageRequest(url);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeImageRequest implements HttpClientRequest {
  _FakeImageRequest(this.uri);
  @override
  final Uri uri;
  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  Future<HttpClientResponse> close() async => _FakeImageResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeImageResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final HttpHeaders headers = _FakeHeaders();
  @override
  int get statusCode => HttpStatus.ok;
  @override
  int get contentLength => _transparentPng.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_transparentPng).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockDiscoveryRepo implements DiscoveryRepository {
  Completer<List<DiscoverySong>>? pendingSearch;
  List<DiscoverySong> searchResult = const [
    DiscoverySong(
      id: 'M7lc1UVf-VE',
      title: 'Nàng Thơ',
      artist: 'Hoàng Dũng',
      durationMs: 306000,
    ),
  ];

  @override
  Future<List<DiscoverySong>> feed(String query, String order) async => const [];

  @override
  Future<List<DiscoverySong>> search(String query) =>
      pendingSearch != null ? pendingSearch!.future : Future.value(searchResult);

  @override
  void dispose() {}
}

class _ProgressFakePlatform extends FakeMusicPlatform
    implements PlaybackProgressStream {
  final progressStream = StreamController<PlaybackProgress>.broadcast(sync: true);

  @override
  Stream<PlaybackProgress> get progressEvents => progressStream.stream;
}

void main() {
  testWidgets(
    'LiquidGlassCard omits BackdropFilter by default and enables it only when blur > 0',
    (tester) async {
      const surfaceGradient = LinearGradient(
        colors: [Color(0xff252738), Color(0xff161a25)],
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LiquidGlassCard(gradient: surfaceGradient, child: Text('default')),
                LiquidGlassCard(blur: 12, child: Text('blurred')),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsOneWidget);
      final defaultCard = tester.widget<LiquidGlassCard>(
        find.ancestor(of: find.text('default'), matching: find.byType(LiquidGlassCard)),
      );
      expect(defaultCard.gradient, surfaceGradient);
    },
  );

  testWidgets(
    'GlassNavigationBar and PlayerControls mini-player omit BackdropFilter',
    (tester) async {
      final platform = FakeMusicPlatform()
        ..state = const LibrarySnapshot(
          playback: PlaybackState(
            trackId: 'youtube_M7lc1UVf-VE',
            isPlaying: true,
            durationMs: 180000,
            positionMs: 12000,
            track: OfflineTrack(
              id: 'youtube_M7lc1UVf-VE',
              title: 'Nàng Thơ',
              artist: 'Hoàng Dũng',
              sourceUrl: 'https://www.youtube.com/watch?v=M7lc1UVf-VE',
              provider: 'youtube',
              status: 'streaming',
            ),
          ),
        );
      final controller = MusicController(platform);
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: bcmusicTheme(light: false),
          home: Scaffold(
            body: Column(
              children: [
                PlayerControls(
                  controller: controller,
                  onAddToPlaylist: (_) {},
                  onDownload: (_) {},
                ),
                GlassNavigationBar(
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      controller.dispose();
      await platform.updates.close();
    },
  );

  testWidgets(
    'TrackArtwork bounds network image cacheWidth by dpr and enables gaplessPlayback',
    (tester) async {
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetDevicePixelRatio);

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: TrackArtwork(
                url: 'https://i.ytimg.com/vi/M7lc1UVf-VE/hqdefault.jpg',
                size: 56,
              ),
            ),
          ),
        );

        final image = tester.widget<Image>(find.byType(Image));
        expect(image.gaplessPlayback, isTrue);
        expect(image.image, isA<ResizeImage>());
        final resized = image.image as ResizeImage;
        expect(resized.width, 112);
      }, createHttpClient: (_) => _FakeImageHttpClient());
    },
  );

  testWidgets(
    'SearchScreen rebuilds from DiscoveryController standalone without AppShell ListenableBuilder',
    (tester) async {
      final repo = _MockDiscoveryRepo()..pendingSearch = Completer();
      final discovery = DiscoveryController(repo);
      addTearDown(discovery.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: bcmusicTheme(light: false),
          home: Scaffold(
            body: SearchScreen(
              controller: discovery,
              history: const [],
              onRecordSearch: (_) {},
              onSong: (_, _) {},
              onPlay: (_, _) {},
              onTrackAction: (_, _) {},
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'nang tho');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      repo.pendingSearch!.complete(repo.searchResult);
      await tester.pump();
      await tester.pump();

      expect(find.text('Nàng Thơ'), findsOneWidget);
    },
  );

  test(
    'MusicController exposes playbackProgress ValueNotifier updated without notifying full controller listeners',
    () async {
      final platform = _ProgressFakePlatform()
        ..state = const LibrarySnapshot(
          playback: PlaybackState(
            trackId: 'youtube_M7lc1UVf-VE',
            isPlaying: true,
            positionMs: 42000,
            durationMs: 180000,
          ),
        );
      final controller = MusicController(platform);
      await controller.initialize();

      expect(controller.playbackProgress.value.positionMs, 42000);
      expect(controller.playbackProgress.value.durationMs, 180000);

      var fullNotifications = 0;
      controller.addListener(() => fullNotifications++);
      platform.progressStream.add(
        const PlaybackProgress(positionMs: 45000, durationMs: 180000),
      );

      expect(controller.playbackProgress.value.positionMs, 45000);
      expect(fullNotifications, 0);

      controller.dispose();
      await platform.progressStream.close();
      await platform.updates.close();
    },
  );

  testWidgets(
    'Now Playing background wraps ImageFiltered in RepaintBoundary with cacheWidth <= 128 and sigma <= 28',
    (tester) async {
      final platform = FakeMusicPlatform()
        ..state = const LibrarySnapshot(
          playback: PlaybackState(
            trackId: 'youtube_M7lc1UVf-VE',
            isPlaying: true,
            durationMs: 180000,
            positionMs: 12000,
            track: OfflineTrack(
              id: 'youtube_M7lc1UVf-VE',
              title: 'Bài Một',
              artist: 'Ca sĩ',
              sourceUrl: 'https://www.youtube.com/watch?v=M7lc1UVf-VE',
              provider: 'youtube',
              status: 'streaming',
              artworkUrl: 'https://i.ytimg.com/vi/M7lc1UVf-VE/hqdefault.jpg',
            ),
          ),
        );
      final controller = MusicController(platform);
      await controller.initialize();

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: bcmusicTheme(light: false),
            home: Scaffold(
              body: PlayerControls(
                controller: controller,
                onAddToPlaylist: (_) {},
                onDownload: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Bài Một'));
        await tester.pumpAndSettle();

        final imageFilteredFinder = find.byType(ImageFiltered);
        expect(imageFilteredFinder, findsOneWidget);

        final switcherFinder = find.ancestor(
          of: imageFilteredFinder,
          matching: find.byType(AnimatedSwitcher),
        );
        final boundaryFinder = find.descendant(
          of: switcherFinder,
          matching: find.byType(RepaintBoundary),
        );
        expect(boundaryFinder, findsWidgets);

        final filtered = tester.widget<ImageFiltered>(imageFilteredFinder);
        expect(
          filtered.imageFilter,
          isNot(ImageFilter.blur(sigmaX: 70, sigmaY: 70, tileMode: TileMode.mirror)),
        );
        expect(
          filtered.imageFilter,
          ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.mirror),
        );

        final bgImage = tester.widget<Image>(
          find.descendant(of: imageFilteredFinder, matching: find.byType(Image)),
        );
        expect(bgImage.image, isA<ResizeImage>());
        expect((bgImage.image as ResizeImage).width, lessThanOrEqualTo(128));
      }, createHttpClient: (_) => _FakeImageHttpClient());

      controller.dispose();
      await platform.updates.close();
    },
  );
}
