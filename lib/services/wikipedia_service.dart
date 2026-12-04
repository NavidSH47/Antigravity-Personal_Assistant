import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/media_item.dart';

class WikipediaLookupResult {
  final String url;
  final String title;

  const WikipediaLookupResult({
    required this.url,
    required this.title,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WikipediaLookupResult &&
          url == other.url &&
          title == other.title;

  @override
  int get hashCode => Object.hash(url, title);
}

class WikipediaService {
  static const String _host = 'en.wikipedia.org';
  static const Duration _timeout = Duration(seconds: 10);

  static const Map<String, String> _requestHeaders = {
    'User-Agent':
        'NSHPulse/1.0 (Android; Mobile; +https://github.com/NavidSH47/pulse-assistant)',
    'Accept': 'application/json, text/plain, */*',
  };

  static const Map<MediaType, List<String>> _typeKeywords = {
    MediaType.book: [
      'novel',
      'book',
      'novella',
      'memoir',
      'autobiography',
      'biography',
      'manga',
      'comic',
      'graphic novel',
      'light novel',
      'poem',
      'poetry',
      'treatise',
      'anthology',
      'literature',
      'literary',
      'written by',
      'short story',
      'short stories',
      'story collection',
    ],
    MediaType.tvShow: [
      'television',
      'tv series',
      'tv show',
      'miniseries',
      'mini-series',
      'sitcom',
      'animated series',
      'anime series',
      'anime',
      'drama series',
      'comedy series',
      'docuseries',
      'soap opera',
      'telenovela',
      'web series',
    ],
    MediaType.movie: [
      'film',
      'movie',
      'motion picture',
      'feature film',
      'documentary',
      'animated feature',
      'directed by',
    ],
    MediaType.videoGame: [
      'video game',
      'computer game',
      'mobile game',
      'arcade game',
      'indie game',
      'action game',
      'adventure game',
      'action-adventure game',
      'role-playing game',
      'strategy game',
      'puzzle game',
      'simulation game',
      'racing game',
      'fighting game',
      'horror game',
      'survival horror',
      'platformer',
      'first-person shooter',
      'third-person shooter',
      'metroidvania',
      'roguelike',
      'roguelite',
      'soulslike',
      'sandbox game',
      'rhythm game',
      'stealth game',
      'battle royale',
      'visual novel',
      'mmorpg',
    ],
  };

  static const List<String> _auxiliaryPrefixes = [
    'list of ',
    'characters of ',
    'music of ',
    'soundtrack of ',
    'development of ',
    'gameplay of ',
    'episodes of ',
  ];

  static const Set<String> _stopWords = {
    'the',
    'a',
    'an',
    'and',
    'of',
    'in',
    'to',
  };

  static final Map<String, WikipediaLookupResult> _cache = {};

  /// Clears the in-memory Wikipedia URL lookup cache.
  @visibleForTesting
  static void clearCache() => _cache.clear();

  /// Resolves the canonical Wikipedia article URL for a media item if one exists,
  /// or returns null when no matching article is found.
  static Future<WikipediaLookupResult?> findArticle({
    required String title,
    required MediaType type,
    int? releaseYear,
    http.Client? client,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return null;

    final cacheKey = '${type.name}|${releaseYear ?? ''}|${trimmed.toLowerCase()}';
    if (client == null && _cache.containsKey(cacheKey)) {
      return _cache[cacheKey];
    }

    final httpClient = client ?? http.Client();
    try {
      // 1. Fast direct REST summary check for exact title hits & redirects.
      final direct = await _tryDirectSummary(
        query: trimmed,
        type: type,
        releaseYear: releaseYear,
        client: httpClient,
      );
      if (direct != null) {
        if (client == null) {
          _cache[cacheKey] = direct;
        }
        return direct;
      }

      // 2. Disambiguated MediaWiki search (type-qualified first, then plain title).
      final hint = _searchHint(type);
      final queries = <String>[
        '$trimmed $hint',
        trimmed,
      ];
      final romanized = _toRomanNumerals(trimmed);
      if (romanized != trimmed) {
        queries.add(romanized);
      }

      for (final searchQuery in queries) {
        final candidate = await _searchMediaWiki(
          searchQuery: searchQuery,
          originalTitle: trimmed,
          type: type,
          releaseYear: releaseYear,
          client: httpClient,
        );
        if (candidate != null) {
          if (client == null) {
            _cache[cacheKey] = candidate;
          }
          return candidate;
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  static Future<WikipediaLookupResult?> _tryDirectSummary({
    required String query,
    required MediaType type,
    int? releaseYear,
    required http.Client client,
  }) async {
    try {
      final uri = Uri.parse(
        'https://$_host/api/rest_v1/page/summary/${Uri.encodeComponent(query)}',
      );
      final resp =
          await client.get(uri, headers: _requestHeaders).timeout(_timeout);
      if (resp.statusCode != 200) return null;

      final decoded = json.decode(resp.body);
      if (decoded is! Map<String, dynamic>) return null;

      final pageType = decoded['type']?.toString() ?? '';
      if (pageType == 'disambiguation' || pageType == 'not_found') {
        return null;
      }

      final pageTitle = (decoded['title']?.toString() ?? query).trim();
      if (pageTitle.isEmpty) return null;

      final url = _extractRestSummaryUrl(decoded, pageTitle);
      if (url == null) return null;

      final desc = decoded['description']?.toString() ?? '';
      final extract = decoded['extract']?.toString() ?? '';

      // If no metadata was supplied in a minimal response, trust the exact hit.
      if (desc.trim().isEmpty && extract.trim().isEmpty) {
        return WikipediaLookupResult(url: url, title: pageTitle);
      }

      final titleAndDesc = '$pageTitle $desc';
      if (_matchesMediaType(type, titleAndDesc)) {
        return WikipediaLookupResult(url: url, title: pageTitle);
      }

      // If the short description explicitly identifies a different media type
      // (e.g., novel instead of film), defer to type-qualified search.
      if (desc.trim().isNotEmpty && _matchesDifferentMediaType(type, titleAndDesc)) {
        return null;
      }

      final fullContext = '$titleAndDesc $extract';
      if (_matchesMediaType(type, fullContext)) {
        return WikipediaLookupResult(url: url, title: pageTitle);
      }

      if (releaseYear != null &&
          fullContext.contains('$releaseYear') &&
          !_matchesDifferentMediaType(type, fullContext)) {
        return WikipediaLookupResult(url: url, title: pageTitle);
      }
    } catch (_) {}
    return null;
  }

  static Future<WikipediaLookupResult?> _searchMediaWiki({
    required String searchQuery,
    required String originalTitle,
    required MediaType type,
    int? releaseYear,
    required http.Client client,
  }) async {
    try {
      final uri = Uri.parse(
        'https://$_host/w/api.php?action=query&format=json&formatversion=2'
        '&generator=search&gsrsearch=${Uri.encodeComponent(searchQuery)}'
        '&gsrlimit=6&prop=info|description|pageprops&inprop=url&origin=*',
      );
      final resp =
          await client.get(uri, headers: _requestHeaders).timeout(_timeout);
      if (resp.statusCode != 200) return null;

      final decoded = json.decode(resp.body);
      if (decoded is! Map<String, dynamic>) return null;

      final pagesRaw = decoded['query']?['pages'];
      if (pagesRaw is! List || pagesRaw.isEmpty) return null;

      final pages = pagesRaw.whereType<Map<String, dynamic>>().toList()
        ..sort((a, b) {
          final idxA = (a['index'] as num?)?.toInt() ?? 999;
          final idxB = (b['index'] as num?)?.toInt() ?? 999;
          return idxA.compareTo(idxB);
        });

      final lowerOriginal = originalTitle.toLowerCase();
      _ScoredWikiCandidate? best;

      for (final page in pages) {
        final props = page['pageprops'];
        if (props is Map && props.containsKey('disambiguation')) {
          continue;
        }

        final pageTitle = (page['title']?.toString() ?? '').trim();
        if (pageTitle.isEmpty) continue;

        final lowerTitle = pageTitle.toLowerCase();
        if (_auxiliaryPrefixes.any(
          (p) => lowerTitle.startsWith(p) && !lowerOriginal.startsWith(p),
        )) {
          continue;
        }

        final url = _extractQueryPageUrl(page, pageTitle);
        if (url == null) continue;

        final titleScore = _scoreTitleMatch(pageTitle, originalTitle);
        if (titleScore < 0.80) continue;

        final desc = (page['description']?.toString() ?? '').trim();
        final combined = '$pageTitle $desc';
        final matchesType = _matchesMediaType(type, combined);
        final matchesOther = _matchesDifferentMediaType(type, combined);
        final matchesYear =
            releaseYear != null && combined.contains('$releaseYear');

        if (!matchesType) {
          if (matchesOther) continue;
          if (desc.isNotEmpty && !matchesYear) continue;
          if (desc.isEmpty && titleScore < 0.95) continue;
        }

        double totalScore = titleScore;
        if (matchesType) totalScore += 0.35;
        if (matchesYear) {
          totalScore += 0.15;
        } else if (releaseYear != null &&
            RegExp(r'\((19\d\d|20\d\d)\b').hasMatch(pageTitle)) {
          totalScore -= 0.10;
        }

        final idx = (page['index'] as num?)?.toInt() ?? 1;
        totalScore -= idx * 0.005;

        if (best == null || totalScore > best.score) {
          best = _ScoredWikiCandidate(
            result: WikipediaLookupResult(url: url, title: pageTitle),
            score: totalScore,
          );
        }
      }

      if (best != null && best.score >= 0.85) {
        return best.result;
      }
    } catch (_) {}
    return null;
  }

  static String? _extractRestSummaryUrl(
    Map<String, dynamic> data,
    String pageTitle,
  ) {
    final contentUrls = data['content_urls'];
    if (contentUrls is Map) {
      final desktop = contentUrls['desktop']?['page']?.toString();
      final mobile = contentUrls['mobile']?['page']?.toString();
      final raw = (desktop != null && desktop.isNotEmpty) ? desktop : mobile;
      if (raw != null && raw.isNotEmpty) {
        return _normalizeHttpUrl(raw);
      }
    }
    return _fallbackWikiUrl(pageTitle);
  }

  static String? _extractQueryPageUrl(
    Map<String, dynamic> page,
    String pageTitle,
  ) {
    final raw =
        page['canonicalurl']?.toString() ?? page['fullurl']?.toString();
    if (raw != null && raw.isNotEmpty) {
      return _normalizeHttpUrl(raw);
    }
    return _fallbackWikiUrl(pageTitle);
  }

  static String _fallbackWikiUrl(String pageTitle) {
    final slug = pageTitle.trim().replaceAll(' ', '_');
    return 'https://$_host/wiki/${Uri.encodeComponent(slug)}';
  }

  static String? _normalizeHttpUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.startsWith('http://')) {
      trimmed = trimmed.replaceFirst('http://', 'https://');
    }
    if (!trimmed.startsWith('https://')) return null;
    return trimmed;
  }

  static String _searchHint(MediaType type) {
    switch (type) {
      case MediaType.book:
        return 'book';
      case MediaType.tvShow:
        return 'TV series';
      case MediaType.movie:
        return 'film';
      case MediaType.videoGame:
        return 'video game';
    }
  }

  static bool _matchesMediaType(MediaType type, String text) {
    var lower = text.toLowerCase();
    // Avoid mistaking "visual novel" (a video game genre) for a book.
    if (type == MediaType.book) {
      lower = lower.replaceAll('visual novel', '');
    }
    final keywords = _typeKeywords[type] ?? const [];
    for (final kw in keywords) {
      if (lower.contains(kw)) return true;
    }
    return false;
  }

  static bool _matchesDifferentMediaType(MediaType target, String text) {
    for (final other in MediaType.values) {
      if (other == target) continue;
      if (_matchesMediaType(other, text)) return true;
    }
    return false;
  }

  static double _scoreTitleMatch(String pageTitle, String query) {
    final baseTitle = pageTitle.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim();
    final qNorm = _normalize(query);
    final bNorm = _normalize(baseTitle);
    final pNorm = _normalize(pageTitle);

    if (qNorm.isEmpty || bNorm.isEmpty) return 0.0;
    if (bNorm == qNorm || pNorm == qNorm) return 1.0;

    final qArabic = _toArabicNumerals(qNorm);
    final bArabic = _toArabicNumerals(bNorm);
    if (bArabic == qArabic) return 0.98;

    // Compact comparison handles hyphen/spacing variations (e.g. "Spiderman" vs "Spider-Man").
    if (bArabic.replaceAll(' ', '') == qArabic.replaceAll(' ', '')) {
      return 0.96;
    }

    // Leading article differences ("The Hobbit" vs "Hobbit").
    for (final article in const ['the ', 'a ', 'an ']) {
      if (bArabic == '$article$qArabic' || qArabic == '$article$bArabic') {
        return 0.90;
      }
    }

    // Token containment while disallowing unrelated extra words.
    final qTokens = qArabic.split(' ').where((w) => w.isNotEmpty).toList();
    final bTokens = bArabic.split(' ').where((w) => w.isNotEmpty).toList();
    if (qTokens.isEmpty || bTokens.isEmpty) return 0.0;

    final qSig = qTokens.where((w) => !_stopWords.contains(w)).toSet();
    final bSig = bTokens.where((w) => !_stopWords.contains(w)).toSet();
    final qCheck = qSig.isNotEmpty ? qSig : qTokens.toSet();
    final bCheck = bSig.isNotEmpty ? bSig : bTokens.toSet();

    if (qCheck.every(bCheck.contains) && bCheck.every(qCheck.contains)) {
      return 0.90;
    }

    return 0.0;
  }

  static String _normalize(String s) {
    return _foldAccents(s)
        .replaceAll('\u200C', ' ')
        .replaceAll('&', ' and ')
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _foldAccents(String s) {
    return s
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[ÉÈÊË]'), 'e')
        .replaceAll(RegExp(r'[áàâäã]'), 'a')
        .replaceAll(RegExp(r'[ÁÀÂÄÃ]'), 'a')
        .replaceAll(RegExp(r'[íìîï]'), 'i')
        .replaceAll(RegExp(r'[ÍÌÎÏ]'), 'i')
        .replaceAll(RegExp(r'[óòôöõ]'), 'o')
        .replaceAll(RegExp(r'[ÓÒÔÖÕ]'), 'o')
        .replaceAll(RegExp(r'[úùûü]'), 'u')
        .replaceAll(RegExp(r'[ÚÙÛÜ]'), 'u')
        .replaceAll(RegExp(r'[ñÑ]'), 'n')
        .replaceAll(RegExp(r'[çÇ]'), 'c');
  }

  static String _toArabicNumerals(String s) {
    return s
        .replaceAll(RegExp(r'\bviii\b'), '8')
        .replaceAll(RegExp(r'\bvii\b'), '7')
        .replaceAll(RegExp(r'\bvi\b'), '6')
        .replaceAll(RegExp(r'\biv\b'), '4')
        .replaceAll(RegExp(r'\bv\b'), '5')
        .replaceAll(RegExp(r'\bix\b'), '9')
        .replaceAll(RegExp(r'\bx\b'), '10')
        .replaceAll(RegExp(r'\biii\b'), '3')
        .replaceAll(RegExp(r'\bii\b'), '2')
        .replaceAll(RegExp(r'\bi$'), '1');
  }

  static String _toRomanNumerals(String s) {
    return s
        .replaceAll(RegExp(r'\b10\b'), 'X')
        .replaceAll(RegExp(r'\b9\b'), 'IX')
        .replaceAll(RegExp(r'\b8\b'), 'VIII')
        .replaceAll(RegExp(r'\b7\b'), 'VII')
        .replaceAll(RegExp(r'\b6\b'), 'VI')
        .replaceAll(RegExp(r'\b5\b'), 'V')
        .replaceAll(RegExp(r'\b4\b'), 'IV')
        .replaceAll(RegExp(r'\b3\b'), 'III')
        .replaceAll(RegExp(r'\b2\b'), 'II')
        .replaceAll(RegExp(r'\b1$'), 'I');
  }
}

class _ScoredWikiCandidate {
  final WikipediaLookupResult result;
  final double score;

  const _ScoredWikiCandidate({
    required this.result,
    required this.score,
  });
}
