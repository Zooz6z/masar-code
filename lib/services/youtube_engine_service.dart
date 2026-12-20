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

class YtResolvedStream {
  final String? directUrl;
  final String qualityLabel;
  final String videoId;

  const YtResolvedStream({
    required this.directUrl,
    required this.qualityLabel,
    required this.videoId,
  });
}

/// Live paginated YouTube search session supporting unlimited infinite scroll
/// via youtube_explode_dart's VideoSearchList.nextPage().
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

/// Native YouTube search, episode-order sorter, and direct stream extractor
/// powered by open-source youtube_explode_dart (zero API key, zero quota).
class YoutubeEngineService {
  YoutubeEngineService._();
  static final YoutubeEngineService instance = YoutubeEngineService._();

  /// Extracts episode/lesson number from titles like "#01", "#39", "الدرس 1", "الحلقة 02", "Session 0", "Part 1".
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

  /// Prioritizes intro videos and early episodes (#0, #1, #2, #3...)
  /// so beginners never jump randomly into #39 or #45 before #1.
  static void sortFromZero(List<YtVideoItem> list) {
    final indexMap = {
      for (int i = 0; i < list.length; i++) list[i].videoId: i,
    };

    int rankOf(YtVideoItem v) {
      final ep = v.episodeNumber;
      if (ep != null) {
        if (ep <= 5) return ep; // #0..#5 right at the very top!
        return 100 + ep; // #6..#39..#45 strictly ascending after basics
      }
      if (_isIntroTitle(v.title)) return 10; // Intro/overview videos right near top
      return 50; // General unnumbered explanations before late episodes (#39+)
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

  Future<YtResolvedStream> resolvePlayableStream(String videoId) async {
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streams
          .getManifest(
            videoId,
            ytClients: [
              YoutubeApiClient.androidVr,
              YoutubeApiClient.safari,
              YoutubeApiClient.ios,
            ],
          )
          .timeout(const Duration(seconds: 7));

      if (manifest.muxed.isNotEmpty) {
        final best = manifest.muxed.withHighestBitrate();
        return YtResolvedStream(
          directUrl: best.url.toString(),
          qualityLabel:
              best.qualityLabel.isNotEmpty ? best.qualityLabel : 'HD',
          videoId: videoId,
        );
      }

      final hlsMuxed = manifest.hls.whereType<HlsMuxedStreamInfo>().toList();
      if (hlsMuxed.isNotEmpty) {
        final bestHls = hlsMuxed.withHighestBitrate();
        final label = bestHls.qualityLabel.isNotEmpty
            ? '${bestHls.qualityLabel} HLS'
            : 'HD HLS';
        return YtResolvedStream(
          directUrl: bestHls.url.toString(),
          qualityLabel: label,
          videoId: videoId,
        );
      }
    } catch (_) {
      // Chromeless iPhone Liquid Glass bridge handles fallback seamlessly
    } finally {
      yt.close();
    }
    return YtResolvedStream(
      directUrl: null,
      qualityLabel: 'HD',
      videoId: videoId,
    );
  }
}
