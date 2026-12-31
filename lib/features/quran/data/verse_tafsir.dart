import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Only the chosen verse is requested. No account data or auth headers.
class VerseTafsir {
  VerseTafsir({this.client});
  final http.Client? client;
  static const editions = {
    'saadi': 'ar-tafseer-al-saddi',
    'katheer': 'ar-tafsir-ibn-kathir',
  };
  static const revision = '3dc9adbd08e899343a55ae1883fb32dc6fa2e480';
  static const maxBytes = 768 * 1024;
  final _recent = <(String, int, int), String>{};
  Future<String> read(String book, int surah, int ayah) async {
    final edition = editions[book];
    if (edition == null || surah < 1 || surah > 114 || ayah < 1 || ayah > 286) {
      throw const FormatException('Invalid verse selection');
    }
    final key = (book, surah, ayah);
    final saved = _recent.remove(key);
    if (saved != null) return _recent[key] = saved;
    final uri = Uri.https(
      'cdn.jsdelivr.net',
      '/gh/spa5k/tafsir_api@$revision/tafsir/$edition/$surah/$ayah.json',
    );
    final transport = client ?? http.Client();
    try {
      final text = await _request(
        transport,
        uri,
        surah,
        ayah,
      ).timeout(const Duration(seconds: 14));
      if (_recent.length >= 8) _recent.remove(_recent.keys.first);
      return _recent[key] = text;
    } finally {
      if (client == null) transport.close();
    }
  }

  Future<String> _request(
    http.Client transport,
    Uri uri,
    int surah,
    int ayah,
  ) async {
    final response = await transport.send(http.Request('GET', uri));
    if (response.statusCode != 200 ||
        (response.contentLength ?? 0) > maxBytes) {
      throw const FormatException('Unavailable commentary');
    }
    final body = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (body.length + chunk.length > maxBytes) {
        throw const FormatException('Oversized response');
      }
      body.add(chunk);
    }
    final data = jsonDecode(utf8.decode(body.takeBytes()));
    if (data is! Map ||
        data['surah']?.toString() != surah.toString() ||
        data['ayah']?.toString() != ayah.toString() ||
        data['text'] is! String) {
      throw const FormatException('Mismatched verse');
    }
    final text = (data['text'] as String).trim();
    if (!RegExp('[ء-ي]').hasMatch(text) || text.contains('\u0000')) {
      throw const FormatException('Missing Arabic text');
    }
    return text;
  }
}
