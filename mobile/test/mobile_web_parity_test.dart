import 'dart:convert';

import 'package:bcmusic/app_controller.dart';
import 'package:bcmusic/app_shell.dart';
import 'package:bcmusic/app_theme.dart';
import 'package:bcmusic/discovery.dart';
import 'package:bcmusic/lyrics.dart';
import 'package:bcmusic/main.dart';
import 'package:bcmusic/models.dart';
import 'package:bcmusic/player_controls.dart';
import 'package:bcmusic/settings_screen.dart';
import 'package:bcmusic/track_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'controller_test.dart' show FakeMusicPlatform;
import 'home_screen_test.dart' show EmptyDiscoveryRepository;

class _ParityPlatform extends FakeMusicPlatform {
  final List<Map<String, Object>> prefUpdates = [];
  final List<int> seekTargets = [];
  final Map<String, String> cachedLyrics = {};

  @override
  Future<void> updatePreferences(Map<String, Object> changes) async {
    prefUpdates.add(Map<String, Object>.from(changes));
    final merged = Map<String, Object>.from(state.preferences.toMap())
      ..addAll(changes);
    state = LibrarySnapshot(
      tracks: state.tracks,
      playlists: state.playlists,
      playback: state.playback,
      preferences: AppPreferences.fromMap(merged),
      account: state.account,
      accountError: state.accountError,
      networkAvailable: state.networkAvailable,
      searchHistory: state.searchHistory,
      shareSequence: state.shareSequence,
    );
    updates.add(state);
  }

  @override
  Future<void> seek(int positionMs) async {
    seekTargets.add(positionMs);
  }

  @override
  Future<String?> getLyrics(String trackId) async => cachedLyrics[trackId];
}

void main() {
  group('Web-parity models, artwork & layout helpers', () {
    test('AppPreferences validates and round-trips background/wallpaper settings', () {
      const defaults = AppPreferences();
      expect(defaults.backgroundMode, 'dynamic');
      expect(defaults.wallpaperPath, isEmpty);
      expect(defaults.wallpaperBlur, 16);
      expect(defaults.wallpaperDim, 46);
      expect(defaults.hasCustomWallpaper, isFalse);

      final custom = AppPreferences.fromMap({
        'backgroundMode': 'custom',
        'wallpaperPath': '/data/user/0/app/files/custom_wallpaper_1.png',
        'wallpaperBlur': 99,
        'wallpaperDim': -5,
      });
      expect(custom.backgroundMode, 'custom');
      expect(custom.hasCustomWallpaper, isTrue);
      expect(custom.wallpaperBlur, 40);
      expect(custom.wallpaperDim, 0);

      final roundTripped = AppPreferences.fromMap(custom.toMap());
      expect(roundTripped.backgroundMode, 'custom');
      expect(roundTripped.wallpaperPath, custom.wallpaperPath);
      expect(roundTripped.wallpaperBlur, 40);
      expect(roundTripped.wallpaperDim, 0);

      final invalid = AppPreferences.fromMap({'backgroundMode': 'neon'});
      expect(invalid.backgroundMode, 'dynamic');
    });

    test('highResYouTubeCandidates upgrades thumbnails and detects 4:3 letterbox', () {
      const hq = 'https://i.ytimg.com/vi/M7lc1UVf-VE/hqdefault.jpg';
      expect(highResYouTubeCandidates(hq), [
        'https://i.ytimg.com/vi/M7lc1UVf-VE/maxresdefault.jpg',
        'https://i.ytimg.com/vi/M7lc1UVf-VE/sddefault.jpg',
        hq,
      ]);
      expect(isLetterboxedYouTubeThumbnail(hq), isTrue);
      expect(
        isLetterboxedYouTubeThumbnail(
          'https://i.ytimg.com/vi/M7lc1UVf-VE/maxresdefault.jpg',
        ),
        isFalse,
      );
      expect(
        isLetterboxedYouTubeThumbnail('https://i1.sndcdn.com/artworks-1-t500x500.jpg'),
        isFalse,
      );
    });

    test('isLandscapeLayout activates on phone/tablet landscape, not 800x600 or portrait', () {
      expect(isLandscapeLayout(const Size(375, 812)), isFalse);
      expect(isLandscapeLayout(const Size(800, 600)), isFalse);
      expect(isLandscapeLayout(const Size(800, 1100)), isFalse);
      expect(isLandscapeLayout(const Size(812, 375)), isTrue);
      expect(isLandscapeLayout(const Size(844, 390)), isTrue);
      expect(isLandscapeLayout(const Size(1280, 720)), isTrue);
    });
  });

  group('Redesigned SettingsScreen', () {
    testWidgets('live search filters items and custom background mode reveals wallpaper controls', (
      tester,
    ) async {
      final platform = _ParityPlatform();
      final controller = MusicController(platform);
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: bcmusicTheme(light: false),
          home: Scaffold(body: SettingsScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chế độ nền'), findsOneWidget);
      expect(find.text('Âm lượng'), findsOneWidget);
      expect(find.text('Chọn ảnh từ máy'), findsNothing);

      // Search filters to background settings
      await tester.enterText(find.byType(TextField), 'nen');
      await tester.pumpAndSettle();
      expect(find.text('Chế độ nền'), findsOneWidget);
      expect(find.text('Âm lượng'), findsNothing);

      // Clear search restores all sections
      await tester.tap(find.byTooltip('Xóa tìm kiếm'));
      await tester.pumpAndSettle();
      expect(find.text('Âm lượng'), findsOneWidget);

      // Switch background mode to custom reveals picker, blur, and dim controls
      await tester.ensureVisible(find.text('Ảnh tùy chỉnh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ảnh tùy chỉnh'));
      await tester.pumpAndSettle();
      expect(platform.prefUpdates.last['backgroundMode'], 'custom');
      expect(find.text('Chọn ảnh từ máy'), findsOneWidget);
      expect(find.text('Độ mờ ảnh nền'), findsOneWidget);
      expect(find.text('Độ tối lớp phủ'), findsOneWidget);
      expect(tester.takeException(), isNull);

      controller.dispose();
      await platform.updates.close();
    });

    testWidgets('uses 2-column section layout in landscape with zero overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final platform = _ParityPlatform();
      final controller = MusicController(platform);
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: bcmusicTheme(light: false),
          home: Scaffold(body: SettingsScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tất cả'), findsOneWidget);
      expect(find.text('Giao diện & Hình nền'), findsOneWidget);
      expect(find.text('Phát nhạc'), findsWidgets);

      // Tap section filter in left rail
      await tester.tap(find.text('Phát nhạc').first);
      await tester.pumpAndSettle();
      expect(find.text('Âm lượng'), findsOneWidget);
      expect(find.text('Giao diện & Hình nền'), findsNothing);
      expect(tester.takeException(), isNull);

      controller.dispose();
      await platform.updates.close();
    });
  });

  group('Landscape AppShell & 2-Column Now Playing', () {
    testWidgets('AppShell renders vertical GlassNavigationBar sidebar in landscape', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final platform = _ParityPlatform();
      final controller = MusicController(platform);
      await controller.initialize();
      final discovery = DiscoveryController(EmptyDiscoveryRepository());

      await tester.pumpWidget(
        BCMusicApp(controller: controller, discovery: discovery),
      );
      await tester.pumpAndSettle();

      final nav = tester.widget<GlassNavigationBar>(
        find.byType(GlassNavigationBar),
      );
      expect(nav.axis, Axis.vertical);
      // Landscape sidebar hides text labels and exposes tooltips on icon-only buttons
      expect(
        find.descendant(
          of: find.byType(GlassNavigationBar),
          matching: find.text('Trang chủ'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(GlassNavigationBar),
          matching: find.byTooltip('Trang chủ'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      discovery.dispose();
      await platform.updates.close();
    });

    testWidgets('Now Playing renders 2-column web layout with side-by-side depth-blurred lyrics in landscape', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const trackId = 'youtube_landscape_01';
      final platform = _ParityPlatform();
      platform.cachedLyrics[trackId] = jsonEncode(
        const LyricsData(
          status: 'synced',
          source: 'lrclib',
          lines: [
            LyricLine(timeMs: 1000, text: 'Câu hát đầu tiên'),
            LyricLine(timeMs: 5000, text: 'Câu hát đang sáng rõ'),
            LyricLine(timeMs: 12000, text: 'Câu hát tiếp theo'),
          ],
        ).toMap(),
      );
      platform.state = const LibrarySnapshot(
        playback: PlaybackState(
          trackId: trackId,
          isPlaying: true,
          positionMs: 6000,
          durationMs: 180000,
          track: OfflineTrack(
            id: trackId,
            title: 'Bản Nhạc Ngang',
            artist: 'Ca Sĩ Test',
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
            body: PlayerControls(
              controller: controller,
              onAddToPlaylist: (_) {},
              onDownload: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Landscape player bar exposes full web playback controls
      expect(find.byTooltip('Bài trước'), findsOneWidget);
      expect(find.byTooltip('Bật trộn bài'), findsOneWidget);

      await tester.tap(find.text('Bản Nhạc Ngang'));
      await tester.pumpAndSettle();

      // Opens directly in 2-column landscape layout with lyrics visible alongside cover & bottom bar
      expect(find.byKey(const ValueKey('now-playing-landscape')), findsOneWidget);
      expect(find.text('NOW PLAYING'), findsOneWidget);
      expect(find.text('Câu hát đang sáng rõ'), findsOneWidget);
      expect(find.byTooltip('Tạm dừng'), findsOneWidget);
      expect(find.byType(ImageFiltered), findsWidgets);

      // Tap lyric line seeks without error
      await tester.ensureVisible(find.text('Câu hát tiếp theo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Câu hát tiếp theo'));
      await tester.pump();
      expect(platform.seekTargets, contains(12000));

      // Switch right-column tabs cleanly with zero overflow
      await tester.tap(find.text('Tiếp theo'));
      await tester.pumpAndSettle();
      expect(find.text('ĐANG PHÁT'), findsOneWidget);

      await tester.tap(find.byTooltip('Tùy chọn bài hát'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm vào playlist'), findsOneWidget);
      expect(find.text('Điều khiển phát nhạc'), findsOneWidget);
      expect(tester.takeException(), isNull);

      controller.dispose();
      await platform.updates.close();
    });
  });
}
