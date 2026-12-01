import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bcmusic/app_controller.dart';
import 'package:bcmusic/app_shell.dart';
import 'package:bcmusic/app_theme.dart';
import 'package:bcmusic/discovery.dart';
import 'package:bcmusic/discovery_screen.dart';
import 'package:bcmusic/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_music_platform.dart';

typedef _SearchCall = ({
  String query,
  String order,
  String filter,
  String pageToken,
});

class _FakePaginatedSearchRepository
    implements DiscoveryRepository, PaginatedDiscoverySearch {
  _FakePaginatedSearchRepository({this.onSearchPage});

  final List<_SearchCall> calls = [];
  int legacySearchCalls = 0;
  final Future<SearchPage> Function(_SearchCall call)? onSearchPage;

  @override
  Future<List<DiscoverySong>> feed(String query, String order) async =>
      const [];

  @override
  Future<List<DiscoverySong>> search(String query) async {
    legacySearchCalls++;
    return const [];
  }

  @override
  Future<SearchPage> searchPage(
    String query, {
    String order = 'relevance',
    String filter = 'all',
    String pageToken = '',
  }) {
    final call = (
      query: query,
      order: order,
      filter: filter,
      pageToken: pageToken,
    );
    calls.add(call);
    if (onSearchPage != null) return onSearchPage!(call);
    return Future.value(
      const SearchPage(
        items: [
          DiscoverySong(
            id: 'M7lc1UVf-VE',
            title: 'Nàng Thơ',
            artist: 'Hoàng Dũng',
            durationMs: 254000,
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {}
}

class _LegacySearchRepository implements DiscoveryRepository {
  final List<String> queries = [];

  @override
  Future<List<DiscoverySong>> feed(String query, String order) async =>
      const [];

  @override
  Future<List<DiscoverySong>> search(String query) async {
    queries.add(query);
    return const [
      DiscoverySong(
        id: 'M7lc1UVf-VE',
        title: 'Nàng Thơ',
        artist: 'Hoàng Dũng',
        durationMs: 254000,
      ),
    ];
  }

  @override
  void dispose() {}
}

class _RecordingMusicPlatform extends FakeMusicPlatform {
  final List<String> played = [];

  @override
  Future<void> play(String id, {List<String>? queueIds}) async {
    played.add(id);
  }
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this._body);

  final String _body;

  @override
  int get statusCode => 200;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(utf8.encode(_body)).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this._body);

  final String _body;
  final _headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> close() async => _FakeHttpClientResponse(_body);

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this._responder);

  final String Function(Uri url) _responder;
  final List<Uri> requestedUris = [];

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requestedUris.add(url);
    return _FakeHttpClientRequest(_responder(url));
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'DiscoverySong preserves optional rawTitle, channelTitle, and nextPageToken from search response',
    () {
      final response = {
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
        'nextPageToken': '  PAGE_2  ',
      };
      final songs = DiscoverySong.parseItems(response);
      expect(songs, hasLength(1));
      expect(songs.single.rawTitle, 'Nàng Thơ - Hoàng Dũng (Official MV)');
      expect(songs.single.channelTitle, 'Hoàng Dũng Official');

      final page = DiscoverySong.parsePage(response);
      expect(page.items, hasLength(1));
      expect(page.nextPageToken, 'PAGE_2');

      final blankTokenPage = DiscoverySong.parsePage({
        'items': const [],
        'nextPageToken': '   ',
      });
      expect(blankTokenPage.nextPageToken, isNull);
    },
  );

  test(
    'DiscoveryController tracks searchOrder, searchFilter, and reloads current query via PaginatedDiscoverySearch when filter or order changes',
    () async {
      final repo = _FakePaginatedSearchRepository();
      final controller = DiscoveryController(repo);
      addTearDown(controller.dispose);

      expect(controller.searchOrder, 'relevance');
      expect(controller.searchFilter, 'all');

      await controller.search('Nàng thơ');
      await controller.setSearchOrder('viewCount');
      await controller.setSearchFilter('official');
      await controller.setSearchOrder('viewCount');

      expect(controller.searchOrder, 'viewCount');
      expect(controller.searchFilter, 'official');
      expect(repo.legacySearchCalls, 0);
      expect(repo.calls, [
        (query: 'Nàng thơ', order: 'relevance', filter: 'all', pageToken: ''),
        (query: 'Nàng thơ', order: 'viewCount', filter: 'all', pageToken: ''),
        (
          query: 'Nàng thơ',
          order: 'viewCount',
          filter: 'official',
          pageToken: '',
        ),
      ]);

      final legacyRepo = _LegacySearchRepository();
      final legacyController = DiscoveryController(legacyRepo);
      addTearDown(legacyController.dispose);
      await legacyController.search('Nàng thơ');
      expect(legacyRepo.queries, ['Nàng thơ']);
      expect(legacyController.searchResults, hasLength(1));
      expect(legacyController.searchNextPageToken, isNull);
      expect(legacyController.hasMoreSearchResults, isFalse);
    },
  );

  test(
    'DiscoveryController.loadMoreSearch appends next page, deduplicates by id, and ignores stale responses',
    () async {
      const songA = DiscoverySong(
        id: 'M7lc1UVf-VE',
        title: 'Nàng Thơ',
        artist: 'Hoàng Dũng',
        durationMs: 254000,
      );
      const songB = DiscoverySong(
        id: 'AAAAAAAAAAA',
        title: 'Nàng Thơ (Acoustic)',
        artist: 'Hoàng Dũng',
        durationMs: 240000,
      );
      const songC = DiscoverySong(
        id: 'BBBBBBBBBBB',
        title: 'Nàng Thơ (Live)',
        artist: 'Hoàng Dũng',
        durationMs: 260000,
      );
      const songD = DiscoverySong(
        id: 'CCCCCCCCCCC',
        title: 'Nàng Thơ (Lofi Remix)',
        artist: 'Lofi Chill',
        durationMs: 210000,
      );
      const songE = DiscoverySong(
        id: 'DDDDDDDDDDD',
        title: 'Lạc Trôi',
        artist: 'Sơn Tùng M-TP',
        durationMs: 233000,
      );
      const songStale = DiscoverySong(
        id: 'EEEEEEEEEEE',
        title: 'Stale Track',
        artist: 'Unknown',
        durationMs: 180000,
      );

      final pending = <String, Completer<SearchPage>>{};
      String keyFor(_SearchCall call) =>
          '${call.query}|${call.order}|${call.filter}|${call.pageToken}';

      final repo = _FakePaginatedSearchRepository(
        onSearchPage: (call) =>
            (pending[keyFor(call)] ??= Completer<SearchPage>()).future,
      );
      final controller = DiscoveryController(repo);
      addTearDown(controller.dispose);

      final page1Future = controller.search('Nàng thơ');
      pending['Nàng thơ|relevance|all|']!.complete(
        const SearchPage(items: [songA, songB], nextPageToken: 'PAGE_2'),
      );
      await page1Future;

      expect(controller.hasMoreSearchResults, isTrue);
      expect(controller.searchNextPageToken, 'PAGE_2');
      expect(
        controller.searchResults.map((s) => s.id).toList(),
        ['M7lc1UVf-VE', 'AAAAAAAAAAA'],
      );

      final page2Future = controller.loadMoreSearch();
      expect(controller.loadingMoreSearch, isTrue);
      expect(
        repo.calls.last,
        (
          query: 'Nàng thơ',
          order: 'relevance',
          filter: 'all',
          pageToken: 'PAGE_2',
        ),
      );
      pending['Nàng thơ|relevance|all|PAGE_2']!.complete(
        const SearchPage(items: [songB, songC], nextPageToken: 'PAGE_3'),
      );
      await page2Future;

      expect(controller.loadingMoreSearch, isFalse);
      expect(
        controller.searchResults.map((s) => s.id).toList(),
        ['M7lc1UVf-VE', 'AAAAAAAAAAA', 'BBBBBBBBBBB'],
      );
      expect(controller.hasMoreSearchResults, isTrue);
      expect(controller.searchNextPageToken, 'PAGE_3');

      final stalePage3Future = controller.loadMoreSearch();
      final filterFuture = controller.setSearchFilter('remix');
      pending['Nàng thơ|relevance|remix|']!.complete(
        const SearchPage(items: [songD], nextPageToken: null),
      );
      await filterFuture;

      pending['Nàng thơ|relevance|all|PAGE_3']!.complete(
        const SearchPage(items: [songStale], nextPageToken: 'STALE_4'),
      );
      await stalePage3Future;

      expect(controller.searchResults.map((s) => s.id).toList(), ['CCCCCCCCCCC']);
      expect(controller.searchNextPageToken, isNull);
      expect(controller.hasMoreSearchResults, isFalse);
      expect(controller.loadingMoreSearch, isFalse);

      final staleSearchFuture = controller.search('Cũ');
      final freshSearchFuture = controller.search('Mới');
      pending['Mới|relevance|remix|']!.complete(
        const SearchPage(items: [songE], nextPageToken: null),
      );
      await freshSearchFuture;
      pending['Cũ|relevance|remix|']!.complete(
        const SearchPage(items: [songStale], nextPageToken: 'STALE_5'),
      );
      await staleSearchFuture;

      expect(controller.query, 'Mới');
      expect(controller.searchResults.map((s) => s.id).toList(), ['DDDDDDDDDDD']);
      expect(controller.searchNextPageToken, isNull);
    },
  );

  test(
    'WebsiteDiscoveryRepository.searchPage constructs /api/search query parameters and parses SearchPage',
    () async {
      late _FakeHttpClient httpClient;
      await HttpOverrides.runZoned(() async {
        final repo = WebsiteDiscoveryRepository(host: 'music.example.test');
        addTearDown(repo.dispose);

        final page1 = await repo.searchPage(
          'Nàng thơ',
          order: 'viewCount',
          filter: 'official',
          pageToken: 'NEXT_1',
        );
        expect(page1.items, hasLength(1));
        expect(page1.items.single.id, 'M7lc1UVf-VE');
        expect(page1.items.single.title, 'Nàng Thơ');
        expect(page1.items.single.artist, 'Hoàng Dũng');
        expect(page1.nextPageToken, 'PAGE_2');

        final firstUri = httpClient.requestedUris[0];
        expect(firstUri.scheme, 'https');
        expect(firstUri.host, 'music.example.test');
        expect(firstUri.path, '/api/search');
        expect(firstUri.queryParameters, {
          'q': 'Nàng thơ',
          'maxResults': '20',
          'order': 'viewCount',
          'filter': 'official',
          'pageToken': 'NEXT_1',
        });

        await repo.searchPage('Lạc Trôi', pageToken: '   ');
        final secondUri = httpClient.requestedUris[1];
        expect(secondUri.queryParameters.containsKey('pageToken'), isFalse);
        expect(secondUri.queryParameters, {
          'q': 'Lạc Trôi',
          'maxResults': '20',
          'order': 'relevance',
          'filter': 'all',
        });
      }, createHttpClient: (_) {
        httpClient = _FakeHttpClient(
          (_) => jsonEncode({
            'items': [
              {
                'id': 'M7lc1UVf-VE',
                'title': 'Nàng Thơ',
                'artist': 'Hoàng Dũng',
                'durationSeconds': 254,
              },
            ],
            'nextPageToken': 'PAGE_2',
          }),
        );
        return httpClient;
      });
    },
  );

  testWidgets(
    'SearchScreen renders filter chips, sort chips, load-more button, and empty-filter reset button and forwards interactions',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const songPage1 = DiscoverySong(
        id: 'M7lc1UVf-VE',
        title: 'Nàng Thơ',
        artist: 'Hoàng Dũng',
        durationMs: 254000,
      );
      const songPage2 = DiscoverySong(
        id: 'BBBBBBBBBBB',
        title: 'Nàng Thơ (Live)',
        artist: 'Hoàng Dũng',
        durationMs: 260000,
      );

      final repo = _FakePaginatedSearchRepository(
        onSearchPage: (call) async {
          if (call.filter == 'official') {
            return const SearchPage(items: [], nextPageToken: null);
          }
          if (call.pageToken == 'PAGE_2') {
            return const SearchPage(items: [songPage2], nextPageToken: null);
          }
          return const SearchPage(
            items: [songPage1],
            nextPageToken: 'PAGE_2',
          );
        },
      );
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
      expect(find.text('Nàng Thơ'), findsOneWidget);
      expect(find.text('Tải thêm kết quả'), findsOneWidget);

      await tester.ensureVisible(find.text('Tải thêm kết quả'));
      await tester.tap(find.text('Tải thêm kết quả'));
      await tester.pumpAndSettle();

      expect(
        repo.calls.last,
        (
          query: 'Nàng thơ',
          order: 'relevance',
          filter: 'all',
          pageToken: 'PAGE_2',
        ),
      );
      expect(find.text('Nàng Thơ'), findsOneWidget);
      expect(find.text('Nàng Thơ (Live)'), findsOneWidget);
      expect(find.text('Tải thêm kết quả'), findsNothing);

      await tester.ensureVisible(find.text('Bản gốc'));
      await tester.tap(find.text('Bản gốc'));
      await tester.pumpAndSettle();

      expect(controller.searchFilter, 'official');
      expect(
        repo.calls.last,
        (
          query: 'Nàng thơ',
          order: 'relevance',
          filter: 'official',
          pageToken: '',
        ),
      );
      expect(
        find.text('Không có kết quả phù hợp với bộ lọc này.'),
        findsOneWidget,
      );
      expect(find.text('Hiển thị tất cả'), findsOneWidget);

      await tester.ensureVisible(find.text('Nhiều lượt xem'));
      await tester.tap(find.text('Nhiều lượt xem'));
      await tester.pumpAndSettle();

      expect(controller.searchOrder, 'viewCount');
      expect(
        repo.calls.last,
        (
          query: 'Nàng thơ',
          order: 'viewCount',
          filter: 'official',
          pageToken: '',
        ),
      );

      await tester.ensureVisible(find.text('Hiển thị tất cả'));
      await tester.tap(find.text('Hiển thị tất cả'));
      await tester.pumpAndSettle();

      expect(controller.searchFilter, 'all');
      expect(
        repo.calls.last,
        (query: 'Nàng thơ', order: 'viewCount', filter: 'all', pageToken: ''),
      );
      expect(find.text('Nàng Thơ'), findsOneWidget);
      expect(find.text('Hiển thị tất cả'), findsNothing);
    },
  );

  testWidgets(
    'AppShell Search tab shows instant accent-insensitive matches from local offline library while typing and gates taps on ready tracks',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final platform = _RecordingMusicPlatform()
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
            OfflineTrack(
              id: 'youtube_DL000000001',
              title: 'Nàng Thơ (Live)',
              artist: 'Hoàng Dũng',
              sourceUrl: 'https://www.youtube.com/watch?v=DL000000001',
              provider: 'youtube',
              status: 'downloading',
            ),
          ],
        );
      final controller = MusicController(platform);
      await controller.initialize();
      final discovery = DiscoveryController(_FakePaginatedSearchRepository());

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
      expect(find.text('Nàng Thơ (Live)'), findsOneWidget);

      final unreadyTile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text('Nàng Thơ (Live)'),
          matching: find.byType(ListTile),
        ),
      );
      expect(unreadyTile.onTap, isNull);

      await tester.tap(find.text('Nàng Thơ (Live)'));
      await tester.pump();
      expect(platform.played, isEmpty);

      await tester.tap(find.text('Nàng Thơ'));
      await tester.pump();
      expect(platform.played, ['youtube_M7lc1UVf-VE']);

      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      discovery.dispose();
      await platform.updates.close();
    },
  );
}
