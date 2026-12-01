import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_config.dart';
import 'platform_io.dart';

String? _normalizePageToken(Object? value) {
  if (value is! String) return null;
  final token = value.trim();
  return token.isEmpty ? null : token;
}

class SearchPage {
  const SearchPage({required this.items, this.nextPageToken});
  final List<DiscoverySong> items;
  final String? nextPageToken;
}

class DiscoverySong {
  const DiscoverySong({
    required this.id,
    required this.title,
    required this.artist,
    this.durationMs = 0,
    this.viewCount = 0,
    this.rawTitle = '',
    this.channelTitle = '',
  });
  final String id, title, artist, rawTitle, channelTitle;
  final int durationMs, viewCount;
  String get sourceUrl => 'https://www.youtube.com/watch?v=$id';
  String get thumbnail => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

  static SearchPage parsePage(Map<String, dynamic> response) {
    final items = response['items'];
    if (items is! List) {
      throw const DiscoveryFailure('Dữ liệu nhạc chưa đọc được. Hãy thử lại.');
    }
    final songs = items
        .take(50)
        .whereType<Map>()
        .where(
          (row) =>
              row['id'] is String &&
              RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(row['id'] as String),
        )
        .map(
          (row) => DiscoverySong(
            id: row['id'] as String,
            title: _decode(row['title'], 'Chưa có tên'),
            artist: _decode(row['artist'], ''),
            durationMs: _number(row['durationSeconds']) * 1000,
            viewCount: _number(row['viewCount']),
            rawTitle: _decode(row['rawTitle'], ''),
            channelTitle: _decode(row['channelTitle'], ''),
          ),
        )
        .toList(growable: false);
    return SearchPage(
      items: songs,
      nextPageToken: _normalizePageToken(response['nextPageToken']),
    );
  }

  static List<DiscoverySong> parseItems(Map<String, dynamic> response) =>
      parsePage(response).items;

  static int _number(Object? value) =>
      (value is num ? value.toInt() : int.tryParse('$value') ?? 0).clamp(
        0,
        1 << 50,
      );
  static String _decode(Object? input, String fallback) {
    if (input is! String || input.trim().isEmpty) return fallback;
    var text = input.length > 500 ? input.substring(0, 500) : input;
    const entities = {
      '&amp;': '&',
      '&quot;': '"',
      '&#39;': "'",
      '&apos;': "'",
      '&lt;': '<',
      '&gt;': '>',
    };
    entities.forEach((entity, value) {
      text = text.replaceAll(entity, value);
    });
    return text
        .replaceAllMapped(RegExp(r'&#(x[0-9a-fA-F]+|\d+);'), (match) {
          final value = match[1]!;
          final point = value.startsWith('x')
              ? int.tryParse(value.substring(1), radix: 16)
              : int.tryParse(value);
          return point != null &&
                  point > 0 &&
                  point <= 0x10ffff &&
                  (point < 0xd800 || point > 0xdfff)
              ? String.fromCharCode(point)
              : '';
        })
        .replaceAll(RegExp(r'[\x00-\x1f]'), ' ')
        .trim();
  }
}

class DiscoveryFailure implements Exception {
  const DiscoveryFailure(this.message);
  final String message;
}

abstract class DiscoveryRepository {
  Future<List<DiscoverySong>> feed(String query, String order);
  Future<List<DiscoverySong>> search(String query);
  void dispose();
}

abstract interface class SearchSuggestions {
  Future<List<String>> suggestions(String query);
}

abstract interface class PaginatedDiscoverySearch {
  Future<SearchPage> searchPage(
    String query, {
    String order = 'relevance',
    String filter = 'all',
    String pageToken = '',
  });
}

class WebsiteDiscoveryRepository
    implements DiscoveryRepository, SearchSuggestions, PaginatedDiscoverySearch {
  WebsiteDiscoveryRepository({String? host})
      : host = host ?? BCMusicConfig.websiteHost;

  static const defaultWebsiteHost = BCMusicConfig.defaultWebsiteHost;

  final String host;
  final _client = JsonClient(const Duration(seconds: 15));
  final _cache = <String, (DateTime, SearchPage)>{};
  final _pending = <String, Future<SearchPage>>{};

  @override
  Future<List<DiscoverySong>> feed(String query, String order) async =>
      (await _cached('explore', {'q': query, 'order': order})).items;
  @override
  Future<List<DiscoverySong>> search(String query) async =>
      (await searchPage(query)).items;

  @override
  Future<SearchPage> searchPage(
    String query, {
    String order = 'relevance',
    String filter = 'all',
    String pageToken = '',
  }) {
    final token = _normalizePageToken(pageToken);
    return _cached('search', {
      'q': query,
      'maxResults': '20',
      'order': order,
      'filter': filter,
      'pageToken': ?token,
    });
  }

  @override
  Future<List<String>> suggestions(String query) async {
    final data = await _request(
      Uri.https(host, '/api/search/suggestions', {
        'q': query,
        'language': 'vi',
      }),
    ).timeout(const Duration(seconds: 5));
    final rows = data['suggestions'];
    return rows is List
        ? rows
              .whereType<String>()
              .where((text) => text.trim().isNotEmpty && text.length <= 200)
              .take(6)
              .toList()
        : [];
  }

  Future<SearchPage> _cached(
    String endpoint,
    Map<String, String> parameters,
  ) async {
    final uri = Uri.https(
      host,
      '/api/$endpoint',
      parameters,
    );
    final key = uri.toString();
    final cached = _cache[key];
    if (cached != null &&
        DateTime.now().difference(cached.$1) < const Duration(minutes: 10)) {
      return cached.$2;
    }
    if (_pending[key] case final request?) return request;
    final future = _request(uri).then(DiscoverySong.parsePage);
    _pending[key] = future;
    try {
      final page = await future;
      if (_cache.length >= 30) _cache.remove(_cache.keys.first);
      _cache[key] = (DateTime.now(), page);
      return page;
    } finally {
      _pending.remove(key);
    }
  }

  Future<Map<String, dynamic>> _request(Uri uri) async {
    try {
      final json = await _client.get(
        uri,
        responseTimeout: const Duration(seconds: 35),
        bodyTimeout: const Duration(seconds: 20),
        maxBytes: 2 * 1024 * 1024,
      );
      if (json == null) {
        throw const DiscoveryFailure('Nguồn khám phá đang bận. Hãy thử lại sau.');
      }
      return json;
    } on DiscoveryFailure {
      rethrow;
    } on PlatformException catch (error) {
      throw DiscoveryFailure(switch (error.code) {
        'offline' => 'Không có kết nối. Bạn vẫn có thể nghe các bài đã tải.',
        'response_too_large' => 'Dữ liệu trả về quá lớn.',
        _ => 'Không tải được danh sách nhạc. Hãy thử lại.',
      });
    } on TimeoutException {
      throw const DiscoveryFailure('Kết nối chậm. Hãy thử lại.');
    } catch (_) {
      throw const DiscoveryFailure(
        'Không tải được danh sách nhạc. Hãy thử lại.',
      );
    }
  }

  @override
  void dispose() => _client.close();
}

class MusicGenre {
  const MusicGenre(this.label, this.query);
  final String label, query;
}

const musicGenres = [
  MusicGenre('TikTok Remix', 'tiktok remix'),
  MusicGenre('Nhạc Trung', 'nhạc trung douyin'),
  MusicGenre('Lofi', 'lofi chill vietnamese'),
  MusicGenre('EDM', 'edm ncs'),
  MusicGenre('Acoustic', 'acoustic nhẹ nhàng'),
  MusicGenre('K-Pop', 'kpop hit'),
  MusicGenre('Rap Việt', 'rap việt hot'),
  MusicGenre('R&B', 'rnb soul'),
  MusicGenre('Piano', 'piano instrumental relaxing'),
  MusicGenre('Pop Hits', 'pop hits 2024 2025'),
];

class FeedSection {
  const FeedSection({this.songs = const [], this.loading = true, this.error});
  final List<DiscoverySong> songs;
  final bool loading;
  final String? error;
}

class DiscoveryController extends ChangeNotifier {
  DiscoveryController(this.repository);
  final DiscoveryRepository repository;
  int genreIndex = 0;
  bool forYouSelected = false;
  List<FeedSection> sections = List.generate(3, (_) => const FeedSection());
  List<DiscoverySong> searchResults = [];
  String query = '';
  String searchOrder = 'relevance';
  String searchFilter = 'all';
  String? searchNextPageToken;
  String? searchError;
  bool searching = false, loadingMoreSearch = false, _disposed = false;
  int _feedRequest = 0, _searchRequest = 0;

  bool get hasMoreSearchResults =>
      _normalizePageToken(searchNextPageToken) != null;

  void selectForYou() {
    if (forYouSelected) return;
    forYouSelected = true;
    _notify();
  }

  Future<void> selectGenre(int index) async {
    if (index < 0 || index >= musicGenres.length) return;
    final request = ++_feedRequest;
    forYouSelected = false;
    genreIndex = index;
    sections = List.generate(3, (_) => const FeedSection());
    _notify();
    final query = musicGenres[index].query;
    await Future.wait([
      _section(0, '$query trending', 'relevance', request),
      _section(1, query, 'viewCount', request),
      _section(2, query, 'date', request),
    ]);
  }

  Future<void> _section(
    int index,
    String query,
    String order,
    int request,
  ) async {
    try {
      final songs = await repository.feed(query, order);
      if (!_disposed && request == _feedRequest) {
        sections[index] = FeedSection(songs: songs, loading: false);
      }
    } catch (error) {
      if (!_disposed && request == _feedRequest) {
        sections[index] = FeedSection(loading: false, error: _message(error));
      }
    }
    if (request == _feedRequest) _notify();
  }

  void clearSearch() {
    if (_disposed) return;
    ++_searchRequest;
    query = '';
    searchError = null;
    searchResults = [];
    searchNextPageToken = null;
    loadingMoreSearch = false;
    searching = false;
    _notify();
  }

  Future<void> setSearchOrder(String order) => _updateSearchOption(
    changed: order.isNotEmpty && order != searchOrder,
    apply: () => searchOrder = order,
  );

  Future<void> setSearchFilter(String filter) => _updateSearchOption(
    changed: filter.isNotEmpty && filter != searchFilter,
    apply: () => searchFilter = filter,
  );

  Future<void> _updateSearchOption({
    required bool changed,
    required VoidCallback apply,
  }) async {
    if (_disposed || !changed) return;
    apply();
    if (query.isNotEmpty) {
      await search(query);
    } else {
      _notify();
    }
  }

  Future<void> search(String input, {String? order, String? filter}) async {
    if (_disposed) return;
    if (order != null && order.isNotEmpty) searchOrder = order;
    if (filter != null && filter.isNotEmpty) searchFilter = filter;
    final trimmed = input.trim();
    final nextQuery = trimmed.substring(0, trimmed.length.clamp(0, 200));
    if (nextQuery.isEmpty) {
      clearSearch();
      return;
    }
    final request = ++_searchRequest;
    query = nextQuery;
    searchError = null;
    searchResults = [];
    searchNextPageToken = null;
    loadingMoreSearch = false;
    searching = true;
    _notify();
    try {
      if (repository case final PaginatedDiscoverySearch paginated) {
        final page = await paginated.searchPage(
          query,
          order: searchOrder,
          filter: searchFilter,
        );
        if (!_disposed && request == _searchRequest) {
          searchResults = _deduplicateById(page.items);
          searchNextPageToken = _normalizePageToken(page.nextPageToken);
        }
      } else {
        final songs = await repository.search(query);
        if (!_disposed && request == _searchRequest) {
          searchResults = _deduplicateById(songs);
          searchNextPageToken = null;
        }
      }
    } catch (error) {
      if (!_disposed && request == _searchRequest) {
        searchError = _message(error);
      }
    } finally {
      if (!_disposed && request == _searchRequest) {
        searching = false;
        _notify();
      }
    }
  }

  Future<void> loadMoreSearch() async {
    final pageToken = _normalizePageToken(searchNextPageToken);
    final paginated = repository is PaginatedDiscoverySearch
        ? repository as PaginatedDiscoverySearch
        : null;
    if (_disposed ||
        searching ||
        loadingMoreSearch ||
        pageToken == null ||
        query.isEmpty ||
        paginated == null) {
      return;
    }
    final request = _searchRequest;
    loadingMoreSearch = true;
    _notify();
    try {
      final page = await paginated.searchPage(
        query,
        order: searchOrder,
        filter: searchFilter,
        pageToken: pageToken,
      );
      if (_disposed || request != _searchRequest) return;
      searchResults = _deduplicateById(page.items, searchResults);
      searchNextPageToken = _normalizePageToken(page.nextPageToken);
    } catch (_) {
      // Keep existing searchResults and searchNextPageToken intact when pagination fails.
    } finally {
      if (!_disposed && request == _searchRequest) {
        loadingMoreSearch = false;
        _notify();
      }
    }
  }

  static List<DiscoverySong> _deduplicateById(
    Iterable<DiscoverySong> incoming, [
    List<DiscoverySong> existing = const [],
  ]) {
    final seen = {for (final song in existing) song.id};
    final added = [
      for (final song in incoming)
        if (seen.add(song.id)) song,
    ];
    return existing.isEmpty ? added : [...existing, ...added];
  }

  String _message(Object error) => error is DiscoveryFailure
      ? error.message
      : 'Không tải được nhạc. Hãy thử lại.';
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    repository.dispose();
    super.dispose();
  }
}
