import 'package:flutter/material.dart';

class JsonClient {
  JsonClient(Duration connectionTimeout);

  Future<Map<String, dynamic>?> get(
    Uri uri, {
    required Duration responseTimeout,
    Duration? bodyTimeout,
    required int maxBytes,
    Map<String, String> headers = const {},
  }) async => null;

  Future<List<dynamic>?> getList(
    Uri uri, {
    required Duration responseTimeout,
    Duration? bodyTimeout,
    required int maxBytes,
    Map<String, String> headers = const {},
  }) async => null;

  void close() {}
}

Future<String?> readLyricsFile(String trackId) async => null;
Future<void> writeLyricsFile(String trackId, String data) async {}

Widget? localArtwork(
  String? path, {
  double? size,
  int? cacheWidth,
  bool gaplessPlayback = false,
  FilterQuality filterQuality = FilterQuality.low,
  bool isAntiAlias = false,
  required ImageErrorWidgetBuilder errorBuilder,
}) => null;
