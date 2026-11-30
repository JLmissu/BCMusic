import 'dart:async';
import 'dart:convert';

import 'app_config.dart';
import 'platform_bridge.dart';
import 'platform_io.dart';

class LyricLine {
  const LyricLine({required this.timeMs, required this.text});
  final int timeMs;
  final String text;

  Map<String, dynamic> toMap() => {'timeMs': timeMs, 'text': text};

  factory LyricLine.fromMap(Map<String, dynamic> map) => LyricLine(
        timeMs: (map['timeMs'] as num?)?.toInt() ?? 0,
        text: (map['text'] as String?) ?? '',
      );
}

class LyricsData {
  const LyricsData({
    required this.status,
    this.source,
    this.plainLyrics = '',
    this.lines = const [],
  });

  final String status;
  final String? source;
  final String plainLyrics;
  final List<LyricLine> lines;

  bool get isSynced => status == 'synced' && lines.isNotEmpty;
  bool get isInstrumental => status == 'instrumental';
  bool get hasLyrics => isSynced || plainLyrics.isNotEmpty;

  Map<String, dynamic> toMap() => {
        'status': status,
        'source': source,
        'plainLyrics': plainLyrics,
        'lines': lines.map((line) => line.toMap()).toList(),
      };

  factory LyricsData.fromMap(Map<String, dynamic> map) => LyricsData(
        status: (map['status'] as String?) ?? 'unavailable',
        source: map['source'] as String?,
        plainLyrics: (map['plainLyrics'] as String?) ?? '',
        lines: ((map['lines'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => LyricLine.fromMap(Map<String, dynamic>.from(e)))
            .toList(),
      );

  static const empty = LyricsData(status: 'unavailable');
}

const _presentationLabel =
    r'official(?:\s+(?:music|lyric))?(?:\s+video)?|official\s+mv|official\s+audio|lyrics?(?:\s+video)?|music\s+video|m/?v|(?:full\s+)?audio|vietsub(?:\s*\+\s*lyrics?)?|karaoke|performance\s+video|special\s+clip|dance\s+practice|(?:hd|4k)(?:\s+remaster(?:ed)?)?|visualizer|prod\.?\s+by\s+[^()[\]|]+';

final _bracketLabelRe = RegExp(
  r'\s*[[(](?:' + _presentationLabel + r')[\])]\s*',
  caseSensitive: false,
);
final _trailingLabelRe = RegExp(
  r'\s*(?:\||[-–—])\s*(?:' + _presentationLabel + r')\s*$',
  caseSensitive: false,
);
final _unbracketedMvRe = RegExp(
  r'\s+(?:official(?:\s+(?:music|lyric))?(?:\s+video)?|official\s+mv|official\s+audio|m/v)\s*$',
  caseSensitive: false,
);
final _hashtagTailRe = RegExp(r'(?:\s+#[^\s#]+)+\s*$');
final _quotedMvRe = RegExp(r'''^(.+?)\s+['"‘“「『]([^'"’”」』]{2,})['"’”」』]$''');
final _featuredRe = RegExp(
  r'\s+(?:[[(](?:feat(?:uring)?|ft)\.?\s+([^()[\]]+)[\])]|(?:feat(?:uring)?|ft)\.?\s+([^()[\]]+))$',
  caseSensitive: false,
);
final _songIdRe = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

String _decodeEntities(String input) {
  var text = input;
  const named = {
    '&amp;': '&',
    '&quot;': '"',
    '&#39;': "'",
    '&apos;': "'",
    '&lt;': '<',
    '&gt;': '>',
    '&nbsp;': ' ',
  };
  named.forEach((entity, value) {
    text = text.replaceAll(entity, value);
  });
  return text.replaceAllMapped(RegExp(r'&#(x[0-9a-fA-F]+|\d+);'), (match) {
    final raw = match[1]!;
    final code = raw.startsWith('x')
        ? int.tryParse(raw.substring(1), radix: 16)
        : int.tryParse(raw);
    return code != null && code > 0 && code <= 0x10ffff && (code < 0xd800 || code > 0xdfff)
        ? String.fromCharCode(code)
        : match[0]!;
  });
}

String _stripPresentationNoise(String raw) {
  var text = _decodeEntities(raw).trim();
  text = text.replaceAll(_hashtagTailRe, '');
  text = text.replaceAll(_bracketLabelRe, ' ');
  text = text.replaceAll(_trailingLabelRe, '');
  text = text.replaceAll(_unbracketedMvRe, '');
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<String> _artistCredits(String artist) => artist
    .split(RegExp(r'\s*(?:,|&|\bfeat(?:uring)?\.?\s+|\bft\.?\s+)\s*', caseSensitive: false))
    .map((v) => v.trim())
    .where((v) => v.isNotEmpty)
    .toList();

String cleanArtist(String artist) {
  return _decodeEntities(artist)
      .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
      .replaceAll(RegExp(r'-Topic$', caseSensitive: false), '')
      .replaceAll(RegExp(r'VEVO$', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+Official$', caseSensitive: false), '')
      .trim();
}

({String title, String artist}) resolveLyricsQuery(String rawTitle, String rawArtist) {
  var title = _stripPresentationNoise(rawTitle);
  var artist = cleanArtist(rawArtist);
  final split = RegExp(r'^(.+?)\s[-–—]\s(.+)$').firstMatch(title);
  if (split != null) {
    artist = cleanArtist(split.group(1)!);
    title = split.group(2)!.trim();
  } else {
    final quoted = _quotedMvRe.firstMatch(title);
    final extractedArtist = quoted == null
        ? ''
        : quoted.group(1)!.replaceAll(RegExp(r'\s*\([^)]*\)\s*'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (quoted != null && extractedArtist.isNotEmpty) {
      artist = cleanArtist(extractedArtist);
      title = quoted.group(2)!.trim();
    } else {
      artist = artist.replaceAll(RegExp(r'\s+/\s+.+$'), '').trim();
    }
  }
  final feat = _featuredRe.firstMatch(title);
  if (feat != null) {
    final featured = (feat.group(1) ?? feat.group(2) ?? '').trim();
    title = title.substring(0, feat.start).trim();
    if (featured.isNotEmpty) {
      final combined = <String>{..._artistCredits(artist), ..._artistCredits(featured)};
      artist = combined.join(', ');
    }
  }
  return (title: title, artist: artist);
}

String cleanSongTitle(String title) => resolveLyricsQuery(title, '').title;

String? _canonicalPointerSongId(String trackId) {
  if (trackId.startsWith('source_')) return null;
  if (trackId.startsWith('youtube_')) {
    final id = trackId.substring(8);
    return _songIdRe.hasMatch(id) ? id : null;
  }
  if (trackId.startsWith('soundcloud_')) {
    final id = 'sc_${trackId.substring(11)}';
    return _songIdRe.hasMatch(id) ? id : null;
  }
  return _songIdRe.hasMatch(trackId) ? trackId : null;
}

List<LyricLine> parseLrc(String? lrc) {
  if (lrc == null || lrc.trim().isEmpty) return const [];
  final lines = <LyricLine>[];
  final regex = RegExp(r'^\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');

  for (final raw in lrc.split(RegExp(r'\r?\n')).take(1500)) {
    var remaining = raw.trim();
    final stamps = <int>[];
    Match? match;
    while ((match = regex.firstMatch(remaining)) != null) {
      final min = int.tryParse(match!.group(1)!) ?? 0;
      final sec = int.tryParse(match.group(2)!) ?? 0;
      final millisStr = match.group(3) ?? '0';
      final millis = (double.tryParse('0.$millisStr') ?? 0.0) * 1000;
      final totalMs = (min * 60 + sec) * 1000 + millis.round();
      stamps.add(totalMs);
      remaining = remaining.substring(match.group(0)!.length).trim();
    }
    for (final ms in stamps) {
      lines.add(LyricLine(timeMs: ms, text: remaining));
    }
  }

  lines.sort((a, b) => a.timeMs.compareTo(b.timeMs));
  return lines;
}

int activeLyricIndex(List<LyricLine> lines, int positionMs) {
  if (lines.isEmpty || positionMs < lines.first.timeMs) return -1;
  var low = 0;
  var high = lines.length - 1;
  while (low <= high) {
    final mid = (low + high) ~/ 2;
    if (lines[mid].timeMs <= positionMs) {
      low = mid + 1;
    } else {
      high = mid - 1;
    }
  }
  return high;
}

String _normalizeKey(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

LyricsData _parseLrclibRecord(Map<String, dynamic> json, int durationSeconds) {
  if (json['instrumental'] == true) {
    return const LyricsData(status: 'instrumental', source: 'LRCLIB');
  }
  final synced = json['syncedLyrics'] as String?;
  final plain = (json['plainLyrics'] as String?)?.trim() ?? '';
  final parsed = parseLrc(synced);
  final recordDuration = (json['duration'] as num?)?.toDouble();
  final diff = durationSeconds > 0 && recordDuration != null
      ? (recordDuration - durationSeconds).abs()
      : double.infinity;
  final durationOk = diff <= 3 || (parsed.length > 1 && diff <= 90);
  final lines = durationOk ? parsed : const <LyricLine>[];
  final fallbackPlain = plain.isNotEmpty
      ? plain
      : parsed.map((line) => line.text).join('\n').trim();
  return LyricsData(
    status: lines.isNotEmpty
        ? 'synced'
        : (fallbackPlain.isNotEmpty ? 'plain' : 'unavailable'),
    source: 'LRCLIB',
    plainLyrics: fallbackPlain,
    lines: lines,
  );
}

LyricsData selectLrclibLyrics(
  List<Map<String, dynamic>> records, {
  required String title,
  required String artist,
  required int durationSeconds,
}) {
  final expectedTitle = _normalizeKey(title);
  final leadArtist = _normalizeKey(_artistCredits(artist).firstOrNull ?? artist);
  final candidates = <({
    LyricsData data,
    bool exactDur,
    double diff,
  })>[];
  for (final row in records) {
    final candTitle = _normalizeKey((row['trackName'] as String?) ?? '');
    final candArtist = _normalizeKey((row['artistName'] as String?) ?? '');
    if (candTitle != expectedTitle || !candArtist.contains(leadArtist)) continue;
    final data = _parseLrclibRecord(row, durationSeconds);
    if (!data.hasLyrics && !data.isInstrumental) continue;
    final recDur = (row['duration'] as num?)?.toDouble();
    final diff = durationSeconds > 0 && recDur != null
        ? (recDur - durationSeconds).abs()
        : double.infinity;
    candidates.add((data: data, exactDur: diff <= 3, diff: diff));
  }
  if (candidates.isEmpty) return LyricsData.empty;
  candidates.sort((a, b) {
    if (a.exactDur != b.exactDur) return a.exactDur ? -1 : 1;
    if (a.data.isSynced != b.data.isSynced) return a.data.isSynced ? -1 : 1;
    if (a.diff != b.diff) return a.diff.compareTo(b.diff);
    return b.data.lines.length.compareTo(a.data.lines.length);
  });
  return candidates.first.data;
}

class LyricsRepository {
  LyricsRepository({this.platform});

  final _client = JsonClient(const Duration(seconds: 10));
  final MusicPlatform? platform;
  final Map<String, LyricsData> _memoryCache = {};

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
    final host = backendHost ?? BCMusicConfig.websiteHost;
    final isManual = (customTitle != null && customTitle.trim().isNotEmpty) ||
        (customArtist != null && customArtist.trim().isNotEmpty);

    if (!forceRefresh && !isManual) {
      if (_memoryCache.containsKey(trackId)) {
        return _memoryCache[trackId]!;
      }

      if (platform != null) {
        try {
          final cached = await platform!.getLyrics(trackId);
          if (cached != null && cached.isNotEmpty) {
            final map = jsonDecode(cached) as Map<String, dynamic>;
            final data = LyricsData.fromMap(map);
            _memoryCache[trackId] = data;
            return data;
          }
        } catch (_) {}
      }

      final cached = await LyricsStore.load(trackId);
      if (cached != null) {
        _memoryCache[trackId] = cached;
        return cached;
      }
    }

    final resolved = isManual
        ? (
            title: (customTitle ?? '').trim(),
            artist: (customArtist ?? '').trim(),
          )
        : resolveLyricsQuery(rawTitle, rawArtist);
    final title = resolved.title;
    final artist = resolved.artist;
    if (title.isEmpty || artist.isEmpty) return LyricsData.empty;

    final durationSeconds = (durationMs / 1000).round();
    final pointerSongId = isManual ? null : _canonicalPointerSongId(trackId);
    LyricsData result = LyricsData.empty;

    // 1. Gọi backend BCMusic Next.js (/api/lyrics)
    try {
      final uri = Uri.https(host, '/api/lyrics', {
        'title': title,
        'artist': artist,
        if (durationSeconds > 0) 'duration': durationSeconds.toString(),
        'songId': ?pointerSongId,
      });
      final json = await _client.get(
        uri,
        responseTimeout: const Duration(seconds: 8),
        maxBytes: 1024 * 1024,
      );
      if (json != null) {
        final status = json['status'] as String? ?? 'unavailable';
        if (status != 'unavailable') {
          final lines = ((json['lines'] as List?) ?? [])
              .whereType<Map>()
              .map((row) => LyricLine(
                    timeMs: (((row['time'] as num?)?.toDouble() ?? 0.0) * 1000).round(),
                    text: (row['text'] as String?)?.trim() ?? '',
                  ))
              .toList();
          result = LyricsData(
            status: status,
            source: json['source'] as String? ?? 'BCMusic',
            plainLyrics: (json['plainLyrics'] as String?)?.trim() ?? '',
            lines: lines,
          );
        }
      }
    } catch (_) {
      // Backend có thể không khả dụng hoặc offline
    }

    // 2. Dự phòng trực tiếp từ LRCLIB (/api/get rồi /api/search) nếu backend chưa có kết quả
    if (!result.hasLyrics && !result.isInstrumental) {
      try {
        final uri = Uri.https('lrclib.net', '/api/get', {
          'track_name': title,
          'artist_name': artist,
          if (durationSeconds > 0) 'duration': durationSeconds.toString(),
        });
        final json = await _client.get(
          uri,
          responseTimeout: const Duration(seconds: 4),
          maxBytes: 1024 * 1024,
          headers: const {'Lrclib-Client': BCMusicConfig.userAgent},
        );
        if (json != null) {
          result = _parseLrclibRecord(json, durationSeconds);
        }
      } catch (_) {}
    }

    if (!result.isSynced && !result.isInstrumental) {
      try {
        final leadArtist = _artistCredits(artist).firstOrNull ?? artist;
        final uri = Uri.https('lrclib.net', '/api/search', {
          'track_name': title,
          'artist_name': leadArtist,
        });
        final rows = await _client.getList(
          uri,
          responseTimeout: const Duration(seconds: 4),
          maxBytes: 1024 * 1024,
          headers: const {'Lrclib-Client': BCMusicConfig.userAgent},
        );
        if (rows != null) {
          final parsedRows = rows
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
          final matched = selectLrclibLyrics(
            parsedRows,
            title: title,
            artist: artist,
            durationSeconds: durationSeconds,
          );
          if (matched.isSynced || (!result.hasLyrics && (matched.hasLyrics || matched.isInstrumental))) {
            result = matched;
          }
        }
      } catch (_) {}
    }

    if (result.hasLyrics || result.isInstrumental) {
      _memoryCache[trackId] = result;
      if (durationSeconds > 0 || result.isSynced || result.isInstrumental || result.source == 'lyrics.ovh' || isManual) {
        if (platform != null) {
          unawaited(platform!.saveLyrics(trackId, jsonEncode(result.toMap())));
        }
        unawaited(LyricsStore.save(trackId, result));
      }
    }

    return result;
  }

  void dispose() {
    _client.close();
  }
}

class LyricsStore {
  static final Map<String, LyricsData> _fileStore = {};

  static Future<void> save(String trackId, LyricsData data) async {
    _fileStore[trackId] = data;
    try {
      await writeLyricsFile(trackId, jsonEncode(data.toMap()));
    } catch (_) {}
  }

  static Future<LyricsData?> load(String trackId) async {
    if (_fileStore.containsKey(trackId)) return _fileStore[trackId];
    try {
      final text = await readLyricsFile(trackId);
      if (text != null) {
        final map = jsonDecode(text) as Map<String, dynamic>;
        final data = LyricsData.fromMap(map);
        _fileStore[trackId] = data;
        return data;
      }
    } catch (_) {}
    return null;
  }
}
