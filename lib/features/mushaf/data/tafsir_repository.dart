import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/accounts/account_preferences.dart';
import '../../../core/quran/quran_metadata.dart';

/// Upstream API provider used to fetch a tafsir edition on demand.
enum TafsirProvider {
  alQuranCloud,
  quranCom,
}

/// Metadata describing an online Arabic tafsir edition.
@immutable
class TafsirSource {
  final String id;
  final String nameAr;
  final String authorAr;
  final TafsirProvider provider;
  final String remoteKey;

  const TafsirSource({
    required this.id,
    required this.nameAr,
    required this.authorAr,
    required this.provider,
    required this.remoteKey,
  });

  String get providerLabel => switch (provider) {
        TafsirProvider.alQuranCloud => 'Al Quran Cloud',
        TafsirProvider.quranCom => 'Quran.com',
      };

  Uri buildUri(int surah, int verse) => switch (provider) {
        TafsirProvider.alQuranCloud => Uri.parse(
            'https://api.alquran.cloud/v1/ayah/$surah:$verse/$remoteKey',
          ),
        TafsirProvider.quranCom => Uri.parse(
            'https://api.quran.com/api/v4/tafsirs/$remoteKey/by_ayah/$surah:$verse',
          ),
      };
}

/// Curated list of Arabic tafsir editions fetched on demand from public APIs.
const List<TafsirSource> kTafsirSources = [
  TafsirSource(
    id: 'muyassar',
    nameAr: 'التفسير الميسر',
    authorAr: 'مجمع الملك فهد لطباعة المصحف الشريف',
    provider: TafsirProvider.alQuranCloud,
    remoteKey: 'ar.muyassar',
  ),
  TafsirSource(
    id: 'sadi',
    nameAr: 'تفسير السعدي',
    authorAr: 'عبد الرحمن بن ناصر السعدي',
    provider: TafsirProvider.quranCom,
    remoteKey: '91',
  ),
  TafsirSource(
    id: 'ibn_kathir',
    nameAr: 'تفسير ابن كثير',
    authorAr: 'إسماعيل بن عمر بن كثير',
    provider: TafsirProvider.quranCom,
    remoteKey: '14',
  ),
  TafsirSource(
    id: 'tabari',
    nameAr: 'تفسير الطبري (جامع البيان)',
    authorAr: 'محمد بن جرير الطبري',
    provider: TafsirProvider.quranCom,
    remoteKey: '15',
  ),
  TafsirSource(
    id: 'qurtubi',
    nameAr: 'تفسير القرطبي',
    authorAr: 'محمد بن أحمد القرطبي',
    provider: TafsirProvider.quranCom,
    remoteKey: '90',
  ),
  TafsirSource(
    id: 'baghawi',
    nameAr: 'تفسير البغوي',
    authorAr: 'الحسين بن مسعود البغوي',
    provider: TafsirProvider.quranCom,
    remoteKey: '94',
  ),
  TafsirSource(
    id: 'waseet',
    nameAr: 'التفسير الوسيط',
    authorAr: 'محمد سيد طنطاوي',
    provider: TafsirProvider.quranCom,
    remoteKey: '93',
  ),
  TafsirSource(
    id: 'jalalayn',
    nameAr: 'تفسير الجلالين',
    authorAr: 'جلال الدين المحلي وجلال الدين السيوطي',
    provider: TafsirProvider.alQuranCloud,
    remoteKey: 'ar.jalalayn',
  ),
];

/// Finds a [TafsirSource] by [id], falling back to the default (التفسير الميسر).
TafsirSource tafsirSourceById(String? id) {
  if (id != null) {
    for (final source in kTafsirSources) {
      if (source.id == id) return source;
    }
  }
  return kTafsirSources.first;
}

/// Resolved tafsir text for a single ayah and edition.
@immutable
class TafsirEntry {
  final String sourceId;
  final int globalAyah;
  final String text;

  const TafsirEntry({
    required this.sourceId,
    required this.globalAyah,
    required this.text,
  });
}

/// Exception thrown when fetching tafsir from the network fails.
class TafsirFetchException implements Exception {
  final String message;
  final bool isNetworkError;

  const TafsirFetchException(this.message, {this.isNetworkError = false});

  @override
  String toString() => message;
}

typedef TafsirHttpGet = Future<String> Function(Uri uri);

/// Repository that fetches Arabic tafsir on demand over the internet without
/// storing tafsir text locally.
class TafsirRepository {
  static const String _selectedSourcePrefsKey =
      AccountPreferences.selectedTafsirSourceKey;
  static const Duration _requestTimeout = Duration(seconds: 10);

  final TafsirHttpGet? _customHttpGet;

  const TafsirRepository._([this._customHttpGet]);

  static const TafsirRepository instance = TafsirRepository._();

  factory TafsirRepository.withHttpGet(TafsirHttpGet httpGet) =>
      TafsirRepository._(httpGet);

  Future<TafsirSource> getSelectedSource() async {
    final prefs = await SharedPreferences.getInstance();
    return tafsirSourceById(
      prefs.getString(AccountPreferences.scopedKey(_selectedSourcePrefsKey)),
    );
  }

  Future<void> setSelectedSourceId(String sourceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AccountPreferences.scopedKey(_selectedSourcePrefsKey),
      sourceId,
    );
  }

  /// Fetches tafsir for `(surah, verse)` from the remote API and returns the
  /// cleaned Arabic text.
  Future<TafsirEntry> getTafsir({
    required TafsirSource source,
    required int surah,
    required int verse,
  }) async {
    final ayahId = globalAyahId(surah, verse);
    final uri = source.buildUri(surah, verse);
    final rawBody = await (_customHttpGet ?? _defaultHttpGet)(uri);
    final text = _parseAndCleanResponse(source.provider, rawBody);

    if (text.isEmpty) {
      throw const TafsirFetchException(
        'لم يتم العثور على نص التفسير لهذه الآية.',
      );
    }

    return TafsirEntry(
      sourceId: source.id,
      globalAyah: ayahId,
      text: text,
    );
  }

  static Future<String> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = _requestTimeout;
    try {
      final request = await client.getUrl(uri).timeout(_requestTimeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_requestTimeout);
      if (response.statusCode != HttpStatus.ok) {
        throw TafsirFetchException(
          'تعذر تحميل التفسير من الخادم (${response.statusCode}).',
        );
      }
      return await response
          .transform(utf8.decoder)
          .join()
          .timeout(_requestTimeout);
    } on SocketException {
      throw const TafsirFetchException(
        'تعذر الاتصال بالإنترنت. يرجى التحقق من الاتصال والمحاولة مرة أخرى.',
        isNetworkError: true,
      );
    } on TlsException {
      throw const TafsirFetchException(
        'تعذر الاتصال بالخادم بشكل آمن. يرجى المحاولة مرة أخرى.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const TafsirFetchException(
        'انتهت مهلة الاتصال بالخادم. يرجى المحاولة مرة أخرى.',
        isNetworkError: true,
      );
    } on IOException {
      throw const TafsirFetchException(
        'تعذر الاتصال بالإنترنت. يرجى التحقق من الاتصال والمحاولة مرة أخرى.',
        isNetworkError: true,
      );
    } finally {
      client.close(force: true);
    }
  }

  static String _parseAndCleanResponse(
    TafsirProvider provider,
    String rawBody,
  ) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException {
      throw const TafsirFetchException('استجابة غير صالحة من الخادم.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const TafsirFetchException('استجابة غير صالحة من الخادم.');
    }

    String rawText = '';
    switch (provider) {
      case TafsirProvider.alQuranCloud:
        final data = decoded['data'];
        if (data is Map<String, dynamic>) {
          rawText = data['text'] as String? ?? '';
        }
      case TafsirProvider.quranCom:
        final tafsir = decoded['tafsir'];
        if (tafsir is Map<String, dynamic>) {
          rawText = tafsir['text'] as String? ?? '';
        }
    }

    return cleanTafsirHtml(rawText);
  }
}

/// Converts HTML-formatted tafsir text (as returned by Quran.com) into clean,
/// readable Arabic plain text with preserved paragraph breaks.
String cleanTafsirHtml(String raw) {
  if (raw.isEmpty) return '';

  var text = raw;
  // Normalize block & line-break tags to newlines before stripping tags.
  text = text.replaceAll(
    RegExp(r'<br\s*/?>', caseSensitive: false),
    '\n',
  );
  text = text.replaceAll(
    RegExp(r'</(p|div|h[1-6]|li|blockquote)>', caseSensitive: false),
    '\n\n',
  );
  // Strip all remaining HTML tags.
  text = text.replaceAll(RegExp(r'<[^>]+>'), '');
  // Decode common HTML entities.
  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'");
  text = text.replaceAllMapped(
    RegExp(r'&#x([0-9a-fA-F]+);'),
    (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
  );
  text = text.replaceAllMapped(
    RegExp(r'&#([0-9]+);'),
    (m) => String.fromCharCode(int.parse(m.group(1)!)),
  );

  // Clean up whitespace per line while preserving paragraph breaks.
  final lines = text
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
      .toList();
  text = lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  return text;
}
