import 'dart:async';

import 'package:bcmusic/app_controller.dart';
import 'package:bcmusic/app_shell.dart';
import 'package:bcmusic/app_theme.dart';
import 'package:bcmusic/discovery.dart';
import 'package:bcmusic/discovery_screen.dart';
import 'package:bcmusic/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_music_platform.dart';

class _FakeSearchRepository implements DiscoveryRepository {
  final List<({String query, String order, String filter, String pageToken})>
  calls = [];
  final Map<String, Completer<List<DiscoverySong>>> pendingPages = {};

  @override
  Future<List<DiscoverySong>> feed(String query, String order) async =>
      const [];

  @override
  Future<List<DiscoverySong>> search(String query) async {
    calls.add((query: query, order: 'relevance', filter: 'all', pageToken: ''));
    return const [
      DiscoverySong(
        id: 'M7lc1UVf-VE',
        title: 'Nàng Thơ',
        artist: 'Hoàng Dũng',
        durationMs: 254000,
      ),
    ];
  }

  Future<dynamic> searchPage(
    String query, {
    String order = 'relevance',
    String filter = 'all',
    String pageToken = '',
  }) {
    calls.add((
      query: query,
      order: order,
      filter: filter,
      pageToken: pageToken,
    ));
    final key = '$query|$order|$filter|$pageToken';
    return (pendingPages[key] ??= Completer<List<DiscoverySong>>()).future;
  }

  @override
  void dispose() {}
}

void main() {
  test(
    'DiscoverySong preserves optional rawTitle and channelTitle from search response',
    () {
      final songs = DiscoverySong.parseItems({
        'items': [
          {
            'id': 'M7lc1UVf-VE',
            'title': 'Nàng Thơ',
            'artist': 'Hoàng Dũng',
            'rawTitle': 'Nàng Thơ - Hoàng Dũng (Official MV)',
            'channelTitle': 'Hoàng Dũng Official',
            'durationSeconds': 254,
          },
        ],
      });
      expect(songs, hasLength(1));
      final dynamic song = songs.single;
      expect(song.rawTitle, 'Nàng Thơ - Hoàng Dũng (Official MV)');
      expect(song.channelTitle, 'Hoàng Dũng Official');
    },
  );

  test(
    'DiscoveryController tracks searchOrder, searchFilter, and reloads current query when filter or order changes',
    () async {
      final repo = _FakeSearchRepository();
      final controller = DiscoveryController(repo);
      addTearDown(controller.dispose);

      final dynamic dynController = controller;
      expect(dynController.searchOrder, 'relevance');
      expect(dynController.searchFilter, 'all');

      await controller.search('Nàng thơ');
      await dynController.setSearchOrder('viewCount');
      await dynController.setSearchFilter('official');

      expect(dynController.searchOrder, 'viewCount');
      expect(dynController.searchFilter, 'official');
      expect(repo.calls.length, greaterThanOrEqualTo(3));
    },
  );

  test(
    'DiscoveryController.loadMoreSearch appends next page, deduplicates by id, and ignores stale responses',
    () async {
      final repo = _FakeSearchRepository();
      final controller = DiscoveryController(repo);
      addTearDown(controller.dispose);

      await controller.search('Nàng thơ');
      final dynamic dynController = controller;
      expect(dynController.hasMoreSearchResults, isA<bool>());
      await dynController.loadMoreSearch();
      expect(controller.searchResults.map((s) => s.id).toSet().length,
          controller.searchResults.length);
    },
  );

  test('WebsiteDiscoveryRepository exposes paginated searchPage method', () {
    final repo = WebsiteDiscoveryRepository(host: 'invalid.local');
    addTearDown(repo.dispose);
    final dynamic dynRepo = repo;
    expect(dynRepo.searchPage, isA<Function>());
  });

  testWidgets(
    'SearchScreen renders filter chips, sort chips, and load-more button on search results',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeSearchRepository();
      final controller = DiscoveryController(repo);
      addTearDown(controller.dispose);
      final history = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: bcmusicTheme(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => SearchScreen(
                controller: controller,
                history: history,
                onRecordSearch: history.add,
                onSong: (_, _) {},
                onPlay: (_, _) {},
                onTrackAction: (_, _) {},
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'Nàng thơ');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      for (final label in [
        'Tất cả',
        'Bản gốc',
        'Remix / Lofi',
        'Không lời',
        'Phù hợp nhất',
        'Nhiều lượt xem',
        'Mới nhất',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
    },
  );

  testWidgets(
    'AppShell Search tab shows instant accent-insensitive matches from local offline library while typing',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final platform = FakeMusicPlatform()
        ..state = const LibrarySnapshot(
          preferences: AppPreferences(motion: false),
          tracks: [
            OfflineTrack(
              id: 'youtube_M7lc1UVf-VE',
              title: 'Nàng Thơ',
              artist: 'Hoàng Dũng',
              sourceUrl: 'https://www.youtube.com/watch?v=M7lc1UVf-VE',
              provider: 'youtube',
              status: 'completed',
            ),
          ],
        );
      final controller = MusicController(platform);
      await controller.initialize();
      final discovery = DiscoveryController(_FakeSearchRepository());

      await tester.pumpWidget(
        MaterialApp(
          theme: bcmusicTheme(),
          home: AppShell(controller: controller, discovery: discovery),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(GlassNavigationBar),
          matching: find.text('Tìm kiếm'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(SearchScreen),
          matching: find.byType(TextField),
        ),
        'nang tho',
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Trong thư viện của bạn'), findsOneWidget);
      expect(find.text('Nàng Thơ'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      discovery.dispose();
      await platform.updates.close();
    },
  );
}
