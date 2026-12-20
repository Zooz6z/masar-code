import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YtVideoItem {
  final String videoId;
  final String title;
  final String author;
  final Duration? duration;
  final String thumbnailUrl;
  final int? episodeNumber;

  const YtVideoItem({
    required this.videoId,
    required this.title,
    required this.author,
    required this.duration,
    required this.thumbnailUrl,
    this.episodeNumber,
  });

  String get durationLabel {
    final d = duration;
    if (d == null) return 'فيديو';
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$mins:$secs';
    return '$mins:$secs';
  }
}

class YtQualityOption {
  final String label;
  final int height;
  final String url;
  final Map<String, String> headers;

  const YtQualityOption({
    required this.label,
    required this.height,
    required this.url,
    this.headers = const {},
  });
}

class YtResolvedStreams {
  final String videoId;
  final List<YtQualityOption> qualities;

  const YtResolvedStreams({
    required this.videoId,
    required this.qualities,
  });

  bool get isEmpty => qualities.isEmpty;
}

/// Live paginated YouTube search session supporting unlimited infinite scroll.
class YtSearchSession {
  final String query;
  final bool beginnerOrder;
  YoutubeExplode? _yt;
  VideoSearchList? _currentPage;
  final List<YtVideoItem> items = [];
  final Set<String> _seenIds = {};
  bool hasMore = true;
  bool _loading = false;

  YtSearchSession({
    required this.query,
    this.beginnerOrder = true,
  });

  Future<List<YtVideoItem>> loadInitial() async {
    if (_loading) return items;
    _loading = true;
    try {
      _yt?.close();
      _yt = YoutubeExplode();
      final page = await _yt!.search.search(query);
      _currentPage = page;
      _appendPage(page);
      if (beginnerOrder) {
        YoutubeEngineService.sortFromZero(items);
      }
      hasMore = page.isNotEmpty;
    } catch (_) {
      hasMore = false;
    } finally {
      _loading = false;
    }
    return List.unmodifiable(items);
  }

  Future<List<YtVideoItem>> loadMore() async {
    if (_loading || !hasMore || _currentPage == null) {
      return List.unmodifiable(items);
    }
    _loading = true;
    try {
      final next = await _currentPage!.nextPage();
      if (next == null || next.isEmpty) {
        hasMore = false;
      } else {
        _currentPage = next;
        _appendPage(next);
        if (beginnerOrder) {
          YoutubeEngineService.sortFromZero(items);
        }
      }
    } catch (_) {
      hasMore = false;
    } finally {
      _loading = false;
    }
    return List.unmodifiable(items);
  }

  void _appendPage(VideoSearchList page) {
    for (final v in page) {
      final id = v.id.value;
      if (_seenIds.add(id)) {
        items.add(
          YtVideoItem(
            videoId: id,
            title: v.title,
            author: v.author,
            duration: v.duration,
            thumbnailUrl: v.thumbnails.highResUrl,
            episodeNumber: YoutubeEngineService.extractEpisodeNumber(v.title),
          ),
        );
      }
    }
  }

  void dispose() {
    _yt?.close();
    _yt = null;
  }
}

/// Fast Native YouTube Engine:
/// 1) Direct YouTube Innertube API (IOS + ANDROID_VR) in <500ms with full HLS multi-quality parsing (1080p/720p/480p/360p/Auto)
/// 2) Open-source youtube_explode_dart backup extractor
/// Zero YouTube WebView, zero YouTube logo, zero API key required.
class YoutubeEngineService {
  YoutubeEngineService._();
  static final YoutubeEngineService instance = YoutubeEngineService._();

  final Map<String, YtResolvedStreams> _streamCache = {};

  static const _iosUa =
      'com.google.ios.youtube/20.42.3 (iPhone16,2; U; CPU iOS 18_5 like Mac OS X)';
  static const _vrUa =
      'com.google.android.apps.youtube.vr.oculus/1.71.26 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip';

  static int? extractEpisodeNumber(String title) {
    final patterns = [
      RegExp(r'#\s*0*(\d{1,3})\b'),
      RegExp(r'(?:الدرس|الحلقة|حلقة|درس|محاضرة|فيديو)\s*#?\s*0*(\d{1,3})'),
      RegExp(
        r'\b(?:ep|episode|part|lesson|lecture|session|vid|video|ch|chapter)\s*#?\s*0*(\d{1,3})\b',
        caseSensitive: false,
      ),
      RegExp(r'^\s*0*(\d{1,3})\s*[-–|:.]'),
      RegExp(r'\[\s*#?0*(\d{1,3})\s*\]'),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(title);
      if (m != null) {
        final numVal = int.tryParse(m.group(1) ?? '');
        if (numVal != null && numVal >= 0 && numVal <= 500) {
          return numVal;
        }
      }
    }
    return null;
  }

  static bool _isIntroTitle(String title) {
    final lower = title.toLowerCase();
    return lower.contains('مقدمة') ||
        lower.contains('من الصفر') ||
        lower.contains('ما هي') ||
        lower.contains('ما هو') ||
        lower.contains('التعريف') ||
        lower.contains('دليلك الشامل') ||
        lower.contains('ازاي تبدأ') ||
        lower.contains('كيف تبدأ') ||
        lower.contains('intro') ||
        lower.contains('roadmap') ||
        lower.contains('level 0') ||
        lower.contains('newcomers');
  }

  static void sortFromZero(List<YtVideoItem> list) {
    final indexMap = {
      for (int i = 0; i < list.length; i++) list[i].videoId: i,
    };

    int rankOf(YtVideoItem v) {
      final ep = v.episodeNumber;
      if (ep != null) {
        if (ep <= 5) return ep;
        return 100 + ep;
      }
      if (_isIntroTitle(v.title)) return 10;
      return 50;
    }

    list.sort((a, b) {
      final ra = rankOf(a);
      final rb = rankOf(b);
      if (ra != rb) return ra.compareTo(rb);
      return (indexMap[a.videoId] ?? 0).compareTo(indexMap[b.videoId] ?? 0);
    });
  }

  String? extractVideoId(String rawUrlOrId) {
    final trimmed = rawUrlOrId.trim();
    if (trimmed.isEmpty) return null;
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(trimmed)) return trimmed;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.first;
    }
    if (uri.queryParameters.containsKey('v')) {
      return uri.queryParameters['v'];
    }
    if (uri.pathSegments.length >= 2 &&
        (uri.pathSegments.first == 'embed' ||
            uri.pathSegments.first == 'shorts')) {
      return uri.pathSegments[1];
    }
    return null;
  }

  String extractSearchQuery(String rawUrlOrQuery, String fallbackTitle) {
    final uri = Uri.tryParse(rawUrlOrQuery.trim());
    if (uri != null && uri.queryParameters.containsKey('search_query')) {
      final q = uri.queryParameters['search_query']?.trim() ?? '';
      if (q.isNotEmpty) return q;
    }
    if (!rawUrlOrQuery.startsWith('http')) {
      return rawUrlOrQuery.trim().isEmpty ? fallbackTitle : rawUrlOrQuery.trim();
    }
    return fallbackTitle;
  }

  YtSearchSession createSearchSession(
    String query, {
    bool beginnerOrder = true,
  }) {
    return YtSearchSession(query: query.trim(), beginnerOrder: beginnerOrder);
  }

  Future<YtVideoItem?> getVideoDetails(String videoId) async {
    final yt = YoutubeExplode();
    try {
      final v = await yt.videos.get(videoId);
      return YtVideoItem(
        videoId: v.id.value,
        title: v.title,
        author: v.author,
        duration: v.duration,
        thumbnailUrl: v.thumbnails.highResUrl,
        episodeNumber: extractEpisodeNumber(v.title),
      );
    } catch (_) {
      return null;
    } finally {
      yt.close();
    }
  }

  /// Resolves ALL playable video qualities (Auto HLS + 1080p + 720p + 480p + 360p)
  /// directly for native Android ExoPlayer with zero YouTube WebView.
  Future<YtResolvedStreams> resolveAllStreams(String videoId) async {
    if (_streamCache.containsKey(videoId)) {
      return _streamCache[videoId]!;
    }

    // 1. Race direct Innertube IOS (multi-quality HLS) & ANDROID_VR (direct MP4 + HLS) in parallel!
    final results = await Future.wait([
      _fetchInnertubeStreams(videoId, useIos: true),
      _fetchInnertubeStreams(videoId, useIos: false),
    ]);

    final combined = <YtQualityOption>[];
    final seenLabels = <String>{};
    for (final list in results) {
      for (final q in list) {
        if (seenLabels.add(q.label)) {
          combined.add(q);
        }
      }
    }

    // 2. If direct Innertube returned nothing, fall back to youtube_explode_dart androidVr + safari
    if (combined.isEmpty) {
      final explodeStreams = await _fetchViaYoutubeExplode(videoId);
      for (final q in explodeStreams) {
        if (seenLabels.add(q.label)) {
          combined.add(q);
        }
      }
    }

    // Sort: Auto first, then highest resolution descending (1080p -> 720p -> 480p -> 360p)
    combined.sort((a, b) {
      if (a.label.startsWith('Auto')) return -1;
      if (b.label.startsWith('Auto')) return 1;
      return b.height.compareTo(a.height);
    });

    final resolved = YtResolvedStreams(videoId: videoId, qualities: combined);
    if (combined.isNotEmpty) {
      _streamCache[videoId] = resolved;
    }
    return resolved;
  }

  Future<List<YtQualityOption>> _fetchInnertubeStreams(
    String videoId, {
    required bool useIos,
  }) async {
    try {
      final uri = Uri.parse(
        'https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false',
      );
      final ua = useIos ? _iosUa : _vrUa;
      final client = useIos
          ? {
              'clientName': 'IOS',
              'clientVersion': '20.42.3',
              'deviceMake': 'Apple',
              'deviceModel': 'iPhone16,2',
              'osName': 'iPhone',
              'osVersion': '18.5.0.22F76',
              'hl': 'en',
              'gl': 'US',
            }
          : {
              'clientName': 'ANDROID_VR',
              'clientVersion': '1.71.26',
              'deviceMake': 'Oculus',
              'deviceModel': 'Quest 3',
              'osName': 'Android',
              'osVersion': '12L',
              'androidSdkVersion': 32,
              'hl': 'en',
              'gl': 'US',
            };

      final res = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': ua,
              'X-YouTube-Client-Name': useIos ? '5' : '28',
              'X-YouTube-Client-Version': useIos ? '20.42.3' : '1.71.26',
            },
            body: jsonEncode({
              'videoId': videoId,
              'context': {'client': client},
              'contentCheckOk': true,
              'racyCheckOk': true,
            }),
          )
          .timeout(const Duration(seconds: 5));

      if (res.statusCode != 200) return const [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final streaming = data['streamingData'] as Map<String, dynamic>?;
      if (streaming == null) return const [];

      final out = <YtQualityOption>[];
      final headers = {'User-Agent': ua};

      // A. Parse HLS master manifest (gives 1080p, 720p, 480p, 360p WITH audio!)
      final hlsUrl = streaming['hlsManifestUrl'] as String?;
      if (hlsUrl != null && hlsUrl.isNotEmpty) {
        out.add(
          YtQualityOption(
            label: 'Auto HD',
            height: 9999,
            url: hlsUrl,
            headers: headers,
          ),
        );
        final variants = await _parseHlsVariants(hlsUrl, headers);
        out.addAll(variants);
      }

      // B. Also collect direct muxed MP4 formats (360p / 720p instant start)
      final formats = streaming['formats'] as List<dynamic>? ?? const [];
      for (final f in formats) {
        if (f is! Map<String, dynamic>) continue;
        final url = f['url'] as String?;
        if (url == null || url.isEmpty) continue;
        final height = (f['height'] as num?)?.toInt() ?? 360;
        final label = (f['qualityLabel'] as String?) ?? '${height}p';
        out.add(
          YtQualityOption(
            label: label,
            height: height,
            url: url,
            headers: headers,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<YtQualityOption>> _parseHlsVariants(
    String masterUrl,
    Map<String, String> headers,
  ) async {
    try {
      final res = await http
          .get(Uri.parse(masterUrl), headers: headers)
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return const [];

      final lines = const LineSplitter().convert(res.body);
      final variants = <YtQualityOption>[];
      final seenHeights = <int>{};

      for (int i = 0; i < lines.length - 1; i++) {
        final line = lines[i].trim();
        if (!line.startsWith('#EXT-X-STREAM-INF:')) continue;
        final resMatch = RegExp(r'RESOLUTION=\d+x(\d+)').firstMatch(line);
        final height = int.tryParse(resMatch?.group(1) ?? '') ?? 0;
        final nextUrl = lines[i + 1].trim();
        if (height >= 144 &&
            nextUrl.startsWith('http') &&
            seenHeights.add(height)) {
          variants.add(
            YtQualityOption(
              label: '${height}p',
              height: height,
              url: nextUrl,
              headers: headers,
            ),
          );
        }
      }
      return variants;
    } catch (_) {
      return const [];
    }
  }

  Future<List<YtQualityOption>> _fetchViaYoutubeExplode(String videoId) async {
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streams
          .getManifest(
            videoId,
            ytClients: [
              YoutubeApiClient.androidVr,
              YoutubeApiClient.safari,
            ],
          )
          .timeout(const Duration(seconds: 6));

      final out = <YtQualityOption>[];
      for (final h in manifest.hls.whereType<HlsMuxedStreamInfo>()) {
        final height = h.videoResolution.height;
        out.add(
          YtQualityOption(
            label: h.qualityLabel.isNotEmpty ? h.qualityLabel : '${height}p',
            height: height,
            url: h.url.toString(),
          ),
        );
      }
      for (final m in manifest.muxed) {
        final height = m.videoResolution.height;
        out.add(
          YtQualityOption(
            label: m.qualityLabel.isNotEmpty ? m.qualityLabel : '${height}p',
            height: height,
            url: m.url.toString(),
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    } finally {
      yt.close();
    }
  }
}
