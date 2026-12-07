import 'package:bcmusic/app_controller.dart';
import 'package:bcmusic/app_shell.dart';
import 'package:bcmusic/app_theme.dart';
import 'package:bcmusic/discovery.dart';
import 'package:bcmusic/discovery_screen.dart';
import 'package:bcmusic/main.dart';
import 'package:bcmusic/models.dart';
import 'package:bcmusic/player_controls.dart';
import 'package:bcmusic/settings_screen.dart';
import 'package:bcmusic/track_actions.dart';
import 'package:bcmusic/track_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'controller_test.dart' show FakeMusicPlatform;
import 'home_screen_test.dart' show EmptyDiscoveryRepository;

void main() {
  testWidgets('Light Mode LiquidGlassCard, Mood cards, and TrackMenu keep readable contrast', (
    tester,
  ) async {
    final discovery = DiscoveryController(EmptyDiscoveryRepository());
    addTearDown(discovery.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: bcmusicTheme(light: true),
        home: Scaffold(
          body: Column(
            children: [
              const LiquidGlassCard(child: Text('Light Glass Card')),
              TrackMenu(
                title: 'Bài Hát Thử',
                artist: 'Nghệ Sĩ',
                onSelected: (_) {},
              ),
              Expanded(
                child: SearchScreen(
                  controller: discovery,
                  history: const [],
                  onRecordSearch: (_) {},
                  onSong: (_, _) {},
                  onPlay: (_, _) {},
                  onTrackAction: (_, _) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default LiquidGlassCard uses light surface gradient instead of hardcoded dark gradient.
    final ink = tester.widget<Ink>(
      find.descendant(
        of: find.byType(LiquidGlassCard),
        matching: find.byType(Ink),
      ),
    );
    final decoration = ink.decoration as BoxDecoration;
    final gradient = decoration.gradient as LinearGradient;
    expect(gradient.colors.first, AppPalette.light.surface);

    // Mood card title explicitly uses white text on its dark mood surface.
    final moodTitle = tester.widget<Text>(find.text('Chill một chút'));
    expect(moodTitle.style?.color, Colors.white);

    // TrackMenu sheet uses Android share icon and dark primary text in Light Mode.
    await tester.tap(find.byTooltip('Tùy chọn Bài Hát Thử'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.share_rounded), findsOneWidget);
    expect(find.byIcon(Icons.ios_share_rounded), findsNothing);
    final shareText = tester.widget<Text>(find.text('Chia sẻ'));
    expect(shareText.style?.color, AppPalette.light.text);
  });

  testWidgets('Portrait tablet uses labeled vertical NavigationRail while phone keeps floating bottom bar', (
    tester,
  ) async {
    final platform = FakeMusicPlatform()
      ..state = const LibrarySnapshot(
        preferences: AppPreferences(motion: false),
      );
    final controller = MusicController(platform);
    await controller.initialize();
    final discovery = DiscoveryController(EmptyDiscoveryRepository());
    addTearDown(() async {
      controller.dispose();
      discovery.dispose();
      await platform.updates.close();
    });

    // Portrait tablet 800x1100 -> vertical NavigationRail with visible labels
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      BCMusicApp(controller: controller, discovery: discovery),
    );
    await tester.pumpAndSettle();

    final tabletNav = tester.widget<GlassNavigationBar>(
      find.byType(GlassNavigationBar),
    );
    expect(tabletNav.axis, Axis.vertical);
    expect(tabletNav.showVerticalLabels, isTrue);
    expect(find.text('Thư viện'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Compact phone 390x844 -> horizontal floating GlassNavigationBar
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    final phoneNav = tester.widget<GlassNavigationBar>(
      find.byType(GlassNavigationBar),
    );
    expect(phoneNav.axis, Axis.horizontal);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Mini Player shows artist, Now Playing supports drag-to-dismiss, and Queue removal offers Undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const u1 = 'https://www.youtube.com/watch?v=song1111111';
    const u2 = 'https://www.youtube.com/watch?v=song2222222';
    final platform = FakeMusicPlatform();
    final controller = MusicController(platform);
    await controller.initialize();
    addTearDown(() async {
      controller.dispose();
      await platform.updates.close();
    });

    await controller.playSource(
      u1,
      queue: const [u1, u2],
      queueItems: const [
        PlaybackQueueItem(url: u1, title: 'Bài Một', artist: 'Nghệ Sĩ Một'),
        PlaybackQueueItem(url: u2, title: 'Bài Hai', artist: 'Nghệ Sĩ Hai'),
      ],
    );
    platform.updates.add(
      const LibrarySnapshot(
        playback: PlaybackState(
          trackId: 'song1',
          isPlaying: true,
          positionMs: 1000,
          durationMs: 180000,
          track: OfflineTrack(
            id: 'song1',
            title: 'Bài Một',
            artist: 'Nghệ Sĩ Một',
            sourceUrl: u1,
            provider: 'youtube',
            status: 'streaming',
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: bcmusicTheme(light: false),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: PlayerControls(
              controller: controller,
              onAddToPlaylist: (_) {},
              onDownload: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Mini Player displays artist name alongside online/offline status.
    expect(find.textContaining('Nghệ Sĩ Một'), findsOneWidget);

    // Open Now Playing
    await tester.tap(find.text('Bài Một'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Thu nhỏ trình phát'), findsOneWidget);

    // Switch to Queue tab, remove 'Bài Hai', and undo via SnackBar
    await tester.tap(find.text('Tiếp theo'));
    await tester.pumpAndSettle();
    expect(find.text('Bài Hai'), findsOneWidget);

    await tester.tap(find.byTooltip('Xóa khỏi hàng đợi'));
    await tester.pumpAndSettle();
    expect(find.text('Bài Hai'), findsNothing);
    expect(find.text('Hoàn tác'), findsOneWidget);

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('Bài Hai'), findsOneWidget);

    // Drag down on the Now Playing header to dismiss
    await tester.drag(find.text('BCMusic'), const Offset(0, 140));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Thu nhỏ trình phát'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TrackArtwork upgradeHighRes decodes sharp high-res cover and upgrades SoundCloud URL', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TrackArtwork(
            url: 'https://i1.sndcdn.com/artworks-demo-large.jpg',
            size: 160,
            upgradeHighRes: true,
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.filterQuality, FilterQuality.high);
    expect(image.isAntiAlias, isTrue);
    final resized = image.image as ResizeImage;
    expect(resized.width, greaterThanOrEqualTo(640));
    final net = resized.imageProvider as NetworkImage;
    expect(net.url, 'https://i1.sndcdn.com/artworks-demo-t500x500.jpg');
  });

  testWidgets('Landscape Now Playing keeps compact tabs and left-balanced cover without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final platform = FakeMusicPlatform();
    final controller = MusicController(platform);
    await controller.initialize();
    addTearDown(() async {
      controller.dispose();
      await platform.updates.close();
    });

    const u1 = 'https://www.youtube.com/watch?v=land1111111';
    platform.updates.add(
      const LibrarySnapshot(
        playback: PlaybackState(
          trackId: 'land1',
          isPlaying: true,
          positionMs: 12000,
          durationMs: 210000,
          track: OfflineTrack(
            id: 'land1',
            title: 'Bài Ngang Thử',
            artist: 'Nghệ Sĩ Ngang',
            sourceUrl: u1,
            provider: 'youtube',
            status: 'streaming',
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: bcmusicTheme(light: false),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: PlayerControls(
              controller: controller,
              onAddToPlaylist: (_) {},
              onDownload: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bài Ngang Thử'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Only one "Lời bài hát" exists now (duplicate sub-header removed; search merged inline)
    expect(find.text('Lời bài hát'), findsOneWidget);
    final lyricsTabRect = tester.getRect(find.text('Lời bài hát'));
    final queueTabRect = tester.getRect(find.text('Tiếp theo'));
    expect(lyricsTabRect.height, lessThanOrEqualTo(24));
    expect(queueTabRect.height, lessThanOrEqualTo(24));

    final searchLyrics = find.text('Tìm theo tên khác');
    expect(searchLyrics, findsOneWidget);
    final searchRect = tester.getRect(searchLyrics);
    // Inline on the same row as the tab bar and pulled cleanly to the right edge
    expect((searchRect.center.dy - lyricsTabRect.center.dy).abs(), lessThan(8));
    expect(searchRect.left, greaterThan(queueTabRect.right + 40));
    expect(searchRect.right, greaterThan(680));

    final coverFinder = find.byWidgetPredicate(
      (w) => w is TrackArtwork && w.upgradeHighRes,
    );
    final coverRect = tester.getRect(coverFinder);
    // Larger balanced cover, never hugging phone bezel
    expect(coverRect.left, greaterThanOrEqualTo(40));
    expect(coverRect.left, lessThanOrEqualTo(80));
    expect(coverRect.width, greaterThanOrEqualTo(155));
    expect(tester.takeException(), isNull);

    // Close Now Playing cleanly so pending timers/animations dispose before teardown
    await tester.tap(find.byTooltip('Thu nhỏ trình phát'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Custom wallpaper translucent glass palette and viewport zoom % scale MediaQuery cleanly', (
    tester,
  ) async {
    expect(AppPreferences.fromMap({'uiScale': 50}).uiScale, 75);
    expect(AppPreferences.fromMap({'uiScale': 180}).uiScale, 125);
    expect(AppPreferences.fromMap({'uiScale': 85}).toMap()['uiScale'], 85);

    final glassTheme = bcmusicTheme(light: false, customWallpaper: true);
    final glassPalette = glassTheme.extension<AppPalette>()!;
    expect(glassPalette.customWallpaper, isTrue);
    expect(glassPalette.railSurface.a, lessThanOrEqualTo(0.35));
    expect(glassPalette.tileSurface.a, lessThanOrEqualTo(0.35));
    expect(glassPalette.dockSurface.a, lessThanOrEqualTo(0.45));

    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final platform = FakeMusicPlatform();
    final controller = MusicController(platform);
    final discovery = DiscoveryController(EmptyDiscoveryRepository());
    await controller.initialize();
    addTearDown(() async {
      discovery.dispose();
      controller.dispose();
      await platform.updates.close();
    });

    platform.updates.add(
      const LibrarySnapshot(
        preferences: AppPreferences(
          backgroundMode: 'custom',
          wallpaperPath: '/tmp/demo.png',
          uiScale: 80,
        ),
      ),
    );

    await tester.pumpWidget(
      BCMusicApp(controller: controller, discovery: discovery),
    );
    await tester.pumpAndSettle();

    final shellContext = tester.element(find.byType(AppShell));
    expect(shellContext.palette.customWallpaper, isTrue);
    final scaledSize = MediaQuery.sizeOf(shellContext);
    expect(scaledSize.width, closeTo(1000, 1));
    expect(scaledSize.height, closeTo(450, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ListeningHero greeting + Listen Again grid, frosted genre chips, and clean Zoom settings', (
    tester,
  ) async {
    expect(greetingForHour(8, userName: 'Bảo'), 'Chào buổi sáng, Bảo');
    expect(greetingForHour(14, userName: 'Bảo'), 'Chào buổi chiều, Bảo');
    expect(greetingForHour(22), 'Chào buổi tối');
    expect(greetingForHour(1, userName: ' '), 'Chào buổi tối');

    final recent = List.generate(
      6,
      (i) => OfflineTrack(
        id: 'r$i',
        title: 'Bài Nghe Lại $i',
        artist: 'Ca Sĩ $i',
        sourceUrl: 'https://www.youtube.com/watch?v=rec0000000$i',
        provider: 'youtube',
        status: 'streaming',
      ),
    );
    OfflineTrack? tapped;

    // Landscape width >= 560 renders 3 columns x 2 rows
    tester.view.physicalSize = const Size(800, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: bcmusicTheme(light: false, customWallpaper: true),
        home: Scaffold(
          body: ListeningHero(
            motion: false,
            userName: 'Bảo',
            now: DateTime(2026, 12, 7, 8, 30),
            recentTracks: [recent.first, ...recent], // includes duplicate
            onPlayRecent: (track, _) => tapped = track,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chào buổi sáng, Bảo'), findsOneWidget);
    expect(find.text('Nghe lại'), findsOneWidget);
    expect(find.text('Bài Nghe Lại 0'), findsOneWidget); // deduplicated
    expect(find.text('Bài Nghe Lại 5'), findsOneWidget);
    // 3 columns in landscape: tiles 0, 1, 2 share the same top Y
    final r0 = tester.getRect(find.text('Bài Nghe Lại 0'));
    final r2 = tester.getRect(find.text('Bài Nghe Lại 2'));
    final r3 = tester.getRect(find.text('Bài Nghe Lại 3'));
    expect((r0.top - r2.top).abs(), lessThan(2));
    expect(r3.top, greaterThan(r0.bottom));

    await tester.tap(find.text('Bài Nghe Lại 2'));
    expect(tapped?.id, 'r2');

    // Verify genre ChoiceChips use transparent canvasColor + BackdropFilter under customWallpaper
    final discovery = DiscoveryController(EmptyDiscoveryRepository());
    addTearDown(discovery.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: bcmusicTheme(light: false, customWallpaper: true),
        home: Scaffold(
          body: DiscoveryScreen(
            controller: discovery,
            onSong: (_, _) {},
            onPlay: (_, _) {},
            onTrackAction: (_, _) {},
            onDownload: (_) {},
            onLibrary: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final chipContext = tester.element(find.byType(ChoiceChip).first);
    expect(Theme.of(chipContext).canvasColor, Colors.transparent);
    expect(
      find.ancestor(
        of: find.byType(ChoiceChip).first,
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );

    // Verify Settings Zoom section omits the removed subtitle copy
    final platform = FakeMusicPlatform();
    final controller = MusicController(platform);
    await controller.initialize();
    addTearDown(() async {
      controller.dispose();
      await platform.updates.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: bcmusicTheme(light: false, customWallpaper: true),
        home: Scaffold(body: SettingsScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Giao diện'));
    await tester.pumpAndSettle();
    expect(find.text('Thu phóng giao diện'), findsOneWidget);
    expect(find.textContaining('giống trình duyệt'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
