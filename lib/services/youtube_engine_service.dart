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

class YtPlaylistItem {
  final String playlistId;
  final String title;
  final String author;
  final String videoCountLabel;
  final String thumbnailUrl;

  const YtPlaylistItem({
    required this.playlistId,
    required this.title,
    required this.author,
    required this.videoCountLabel,
    required this.thumbnailUrl,
  });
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

/// Ultra-reliable paginated YouTube search session:
/// Primary: Direct YouTube Innertube Search API (fast, works on 4G/Wi-Fi, supports continuation tokens)
/// Backup: youtube_explode_dart VideoSearchList if Innertube returns empty.
class YtSearchSession {
  final String query;
  final bool beginnerOrder;
  YoutubeExplode? _yt;
  VideoSearchList? _explodePage;
  String? _continuationToken;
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
      // 1. Primary: Direct Innertube Search API (fast & resilient on mobile 4G)
      final page1 = await YoutubeEngineService._innertubeSearchPage(
        query: query,
      );
      _appendItems(page1.items);
      _continuationToken = page1.continuation;

      // Auto-load second page so user immediately gets ~35-40 rich videos
      if (_continuationToken != null && items.length < 30) {
        final page2 = await YoutubeEngineService._innertubeSearchPage(
          query: query,
          continuation: _continuationToken,
        );
        _appendItems(page2.items);
        _continuationToken = page2.continuation;
      }

      // 2. Fallback to youtube_explode_dart if Innertube yielded nothing
      if (items.isEmpty) {
        _yt?.close();
        _yt = YoutubeExplode();
        final page = await _yt!.search
            .search(query)
            .timeout(const Duration(seconds: 10));
        _explodePage = page;
        _appendExplodePage(page);
      }

      if (beginnerOrder) {
        YoutubeEngineService.sortFromZero(items);
      }
      hasMore = _continuationToken != null ||
          (_explodePage != null && _explodePage!.isNotEmpty);
    } catch (_) {
      // Last-chance fallback if primary threw
      if (items.isEmpty) {
        try {
          _yt?.close();
          _yt = YoutubeExplode();
          final page = await _yt!.search
              .search(query)
              .timeout(const Duration(seconds: 10));
          _explodePage = page;
          _appendExplodePage(page);
          if (beginnerOrder) {
            YoutubeEngineService.sortFromZero(items);
          }
          hasMore = page.isNotEmpty;
        } catch (_) {
          hasMore = false;
        }
      } else {
        hasMore = false;
      }
    } finally {
      _loading = false;
    }
    return List.unmodifiable(items);
  }

  Future<List<YtVideoItem>> loadMore() async {
    if (_loading || !hasMore) return List.unmodifiable(items);
    _loading = true;
    try {
      if (_continuationToken != null) {
        final next = await YoutubeEngineService._innertubeSearchPage(
          query: query,
          continuation: _continuationToken,
        );
        _appendItems(next.items);
        _continuationToken = next.continuation;
        hasMore = _continuationToken != null && next.items.isNotEmpty;
      } else if (_explodePage != null) {
        final next = await _explodePage!.nextPage();
        if (next == null || next.isEmpty) {
          hasMore = false;
        } else {
          _explodePage = next;
          _appendExplodePage(next);
        }
      } else {
        hasMore = false;
      }
      if (beginnerOrder) {
        YoutubeEngineService.sortFromZero(items);
      }
    } catch (_) {
      hasMore = false;
    } finally {
      _loading = false;
    }
    return List.unmodifiable(items);
  }

  void _appendItems(List<YtVideoItem> incoming) {
    for (final v in incoming) {
      if (_seenIds.add(v.videoId)) {
        items.add(v);
      }
    }
  }

  void _appendExplodePage(VideoSearchList page) {
    for (final v in page) {
      final id = v.id.value;
      if (_seenIds.add(id)) {
        items.add(
          YtVideoItem(
            videoId: id,
            title: v.title,
            author: v.author,
            duration: v.duration,
            thumbnailUrl: v.thumbnails.mediumResUrl.isNotEmpty
                ? v.thumbnails.mediumResUrl
                : 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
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

class _InnertubeSearchPage {
  final List<YtVideoItem> items;
  final String? continuation;
  const _InnertubeSearchPage(this.items, this.continuation);
}

/// Direct YouTube Innertube + ExoPlayer stream engine (Zero YouTube WebView / Zero Logo).
class YoutubeEngineService {
  static final YoutubeEngineService instance = YoutubeEngineService();
  static final Map<String, YtResolvedStreams> _streamCache = {};

  YtSearchSession createSearchSession(
    String query, {
    bool beginnerOrder = true,
  }) =>
      YtSearchSession(query: query, beginnerOrder: beginnerOrder);

  /// Alias for compatibility
  YtSearchSession startSearch(
    String query, {
    bool beginnerOrder = true,
  }) =>
      createSearchSession(query, beginnerOrder: beginnerOrder);

  static int? extractEpisodeNumber(String title) {
    final patterns = [
      RegExp(r'#\s*(\d{1,3})\b'),
      RegExp(r'(?:درس|حلقة|محاضرة|فيديو|الدرس|الحلقة)\s*(?:رقم\s*)?(\d{1,3})'),
      RegExp(r'\b(?:ep|episode|part|lesson|lec|session|vid)\s*[#:\-]?\s*(\d{1,3})\b',
          caseSensitive: false),
      RegExp(r'^[\[\(]?\s*(\d{1,3})\s*[\]\)\-\|:]'),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(title);
      if (m != null) {
        final n = int.tryParse(m.group(1) ?? '');
        if (n != null && n >= 0 && n <= 500) return n;
      }
    }
    return null;
  }

  static void sortFromZero(List<YtVideoItem> list) {
    final introWords = RegExp(
      r'مقدمة|من الصفر|البداية|تعريف|تأسيس|دليلك|intro|beginner|roadmap|overview|setup|0\b|#0|#1\b',
      caseSensitive: false,
    );
    int score(YtVideoItem v) {
      if (v.episodeNumber != null) return v.episodeNumber!;
      if (introWords.hasMatch(v.title)) return 0;
      return 10000;
    }

    list.sort((a, b) => score(a).compareTo(score(b)));
  }

  String? extractVideoId(String input) {
    final raw = input.trim();
    if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(raw)) return raw;
    final uri = Uri.tryParse(raw);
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

  String extractSearchQuery(String urlOrQuery, String fallbackTitle) {
    final raw = urlOrQuery.trim();
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.queryParameters.containsKey('search_query')) {
      final q = uri.queryParameters['search_query']?.trim() ?? '';
      if (q.isNotEmpty) return q;
    }
    if (!raw.startsWith('http://') && !raw.startsWith('https://') && raw.isNotEmpty) {
      return raw;
    }
    return fallbackTitle
        .replaceAll(RegExp(r'الخطوة\s*#\d+\s*:?'), '')
        .replaceAll(RegExp(r'الدرس\s*#\d+\s*:?'), '')
        .trim();
  }

  Future<YtVideoItem?> getVideoDetails(String videoId) async {
    final yt = YoutubeExplode();
    try {
      final v = await yt.videos.get(videoId).timeout(const Duration(seconds: 7));
      return YtVideoItem(
        videoId: v.id.value,
        title: v.title,
        author: v.author,
        duration: v.duration,
        thumbnailUrl: v.thumbnails.mediumResUrl.isNotEmpty
            ? v.thumbnails.mediumResUrl
            : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
        episodeNumber: extractEpisodeNumber(v.title),
      );
    } catch (_) {
      return null;
    } finally {
      yt.close();
    }
  }

  /// Resolves direct playable video streams (HLS + MP4) across 4 parallel Innertube clients
  /// + youtube_explode_dart backup so playback succeeds reliably on any network.
  Future<YtResolvedStreams> resolveAllStreams(String videoId) => resolveStreams(videoId);

  Future<YtResolvedStreams> resolveStreams(String videoId) async {
    final cached = _streamCache[videoId];
    if (cached != null && !cached.isEmpty) return cached;

    final results = await Future.wait<List<YtQualityOption>>([
      _fetchInnertubeClient(
        videoId: videoId,
        clientName: 'IOS',
        clientId: '5',
        clientVersion: '20.42.3',
        userAgent:
            'com.google.ios.youtube/20.42.3 (iPhone16,2; U; CPU iOS 18_3 like Mac OS X;)',
        extraClient: const {
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'osName': 'iPhone',
          'osVersion': '18.3.0.22D63',
        },
      ),
      _fetchInnertubeClient(
        videoId: videoId,
        clientName: 'ANDROID_VR',
        clientId: '28',
        clientVersion: '1.71.26',
        userAgent:
            'com.google.android.apps.youtube.vr.oculus/1.71.26 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip',
        extraClient: const {
          'deviceMake': 'Oculus',
          'deviceModel': 'Quest 3',
          'osName': 'Android',
          'osVersion': '12L',
          'androidSdkVersion': 32,
        },
      ),
      _fetchInnertubeClient(
        videoId: videoId,
        clientName: 'ANDROID',
        clientId: '3',
        clientVersion: '20.10.38',
        userAgent:
            'com.google.android.youtube/20.10.38 (Linux; U; Android 15) gzip',
        extraClient: const {
          'osName': 'Android',
          'osVersion': '15',
          'androidSdkVersion': 35,
        },
      ),
      _fetchInnertubeClient(
        videoId: videoId,
        clientName: 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
        clientId: '85',
        clientVersion: '2.0',
        userAgent:
            'Mozilla/5.0 (SMART-TV; Linux; Tizen 7.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 TV Safari/537.36',
        extraClient: const {},
        thirdPartyEmbedUrl: 'https://www.youtube.com/',
      ),
    ]);

    var merged = <YtQualityOption>[
      for (final list in results) ...list,
    ];

    if (merged.isEmpty) {
      merged = await _fetchViaYoutubeExplode(videoId);
    }

    // Deduplicate by height keeping highest priority / HLS first
    final byHeight = <int, YtQualityOption>{};
    for (final q in merged) {
      if (q.url.isEmpty) continue;
      if (!byHeight.containsKey(q.height)) {
        byHeight[q.height] = q;
      }
    }

    final sorted = byHeight.values.toList()
      ..sort((a, b) => b.height.compareTo(a.height));

    final resolved = YtResolvedStreams(videoId: videoId, qualities: sorted);
    if (!resolved.isEmpty) {
      _streamCache[videoId] = resolved;
    }
    return resolved;
  }

  Future<List<YtQualityOption>> _fetchInnertubeClient({
    required String videoId,
    required String clientName,
    required String clientId,
    required String clientVersion,
    required String userAgent,
    required Map<String, dynamic> extraClient,
    String? thirdPartyEmbedUrl,
  }) async {
    try {
      final contextMap = <String, dynamic>{
        'client': {
          'clientName': clientName,
          'clientVersion': clientVersion,
          'hl': 'ar',
          'gl': 'EG',
          ...extraClient,
        },
      };
      if (thirdPartyEmbedUrl != null) {
        contextMap['thirdParty'] = {'embedUrl': thirdPartyEmbedUrl};
      }

      final res = await http
          .post(
            Uri.parse(
                'https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false'),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': userAgent,
              'X-YouTube-Client-Name': clientId,
              'X-YouTube-Client-Version': clientVersion,
            },
            body: jsonEncode({
              'videoId': videoId,
              'context': contextMap,
              'contentCheckOk': true,
              'racyCheckOk': true,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode != 200) return const [];
      final data = jsonDecode(res.body);
      if (data is! Map<String, dynamic>) return const [];

      final streaming = data['streamingData'];
      if (streaming is! Map<String, dynamic>) return const [];

      final out = <YtQualityOption>[];
      final streamHeaders = {'User-Agent': userAgent};

      final hlsUrl = streaming['hlsManifestUrl']?.toString() ?? '';
      if (hlsUrl.isNotEmpty) {
        out.add(
          YtQualityOption(
            label: 'Auto HD',
            height: 9999,
            url: hlsUrl,
            headers: streamHeaders,
          ),
        );
        final variants = await _parseHlsVariants(hlsUrl, streamHeaders);
        out.addAll(variants);
      }

      final formats = streaming['formats'];
      if (formats is List) {
        for (final f in formats) {
          if (f is! Map) continue;
          final url = f['url']?.toString() ?? '';
          if (url.isEmpty) continue;
          final height = (f['height'] as num?)?.toInt() ?? 360;
          final label = (f['qualityLabel'] as String?) ?? '${height}p';
          out.add(
            YtQualityOption(
              label: label,
              height: height,
              url: url,
              headers: streamHeaders,
            ),
          );
        }
      }

      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<YtQualityOption>> _parseHlsVariants(
    String manifestUrl,
    Map<String, String> headers,
  ) async {
    try {
      final res = await http
          .get(Uri.parse(manifestUrl), headers: headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      final lines = const LineSplitter().convert(res.body);
      final variants = <YtQualityOption>[];
      for (int i = 0; i < lines.length - 1; i++) {
        final line = lines[i].trim();
        if (!line.startsWith('#EXT-X-STREAM-INF')) continue;
        final resMatch = RegExp(r'RESOLUTION=\d+x(\d+)').firstMatch(line);
        final height = int.tryParse(resMatch?.group(1) ?? '') ?? 0;
        final nextUrl = lines[i + 1].trim();
        if (height > 0 && nextUrl.startsWith('http')) {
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
          .timeout(const Duration(seconds: 7));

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

  /// Direct Innertube Video Search API (supports pagination via continuation token).
  static Future<_InnertubeSearchPage> _innertubeSearchPage({
    required String query,
    String? continuation,
  }) async {
    final payload = <String, dynamic>{
      'context': {
        'client': {
          'clientName': 'WEB',
          'clientVersion': '2.20260301.00.00',
          'hl': 'ar',
          'gl': 'EG',
        },
      },
    };
    if (continuation != null && continuation.isNotEmpty) {
      payload['continuation'] = continuation;
    } else {
      payload['query'] = query;
    }

    final res = await http
        .post(
          Uri.parse(
              'https://www.youtube.com/youtubei/v1/search?prettyPrint=false'),
          headers: const {
            'Content-Type': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) return const _InnertubeSearchPage([], null);
    final root = jsonDecode(res.body);
    final items = <YtVideoItem>[];
    final seen = <String>{};
    String? nextToken;

    void walk(dynamic node) {
      if (node == null) return;
      if (node is List) {
        for (final el in node) {
          walk(el);
        }
        return;
      }
      if (node is! Map) return;

      final vr = node['videoRenderer'];
      if (vr is Map) {
        final vid = vr['videoId']?.toString() ?? '';
        if (vid.isNotEmpty && seen.add(vid)) {
          final title = _staticExtractText(vr['title']);
          final author = _staticExtractText(vr['ownerText']).isNotEmpty
              ? _staticExtractText(vr['ownerText'])
              : _staticExtractText(vr['shortBylineText']);
          final lenText = _staticExtractText(vr['lengthText']);
          String thumb = 'https://i.ytimg.com/vi/$vid/hqdefault.jpg';
          final thumbs = vr['thumbnail']?['thumbnails'];
          if (thumbs is List && thumbs.isNotEmpty && thumbs.last is Map) {
            final u = thumbs.last['url']?.toString() ?? '';
            if (u.isNotEmpty) thumb = u;
          }
          if (title.isNotEmpty) {
            items.add(
              YtVideoItem(
                videoId: vid,
                title: title,
                author: author.isNotEmpty ? author : 'YouTube',
                duration: _parseDurationText(lenText),
                thumbnailUrl: thumb,
                episodeNumber: extractEpisodeNumber(title),
              ),
            );
          }
        }
      }

      if (nextToken == null) {
        final cont = node['continuationCommand']?['token']?.toString();
        if (cont != null && cont.isNotEmpty) {
          nextToken = cont;
        }
      }

      for (final v in node.values) {
        walk(v);
      }
    }

    walk(root);
    return _InnertubeSearchPage(items, nextToken);
  }

  static Duration? _parseDurationText(String text) {
    final parts = text
        .trim()
        .split(':')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .toList();
    if (parts.length == 2) {
      return Duration(minutes: parts[0], seconds: parts[1]);
    }
    if (parts.length == 3) {
      return Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]);
    }
    return null;
  }

  static String _staticExtractText(dynamic obj) {
    if (obj is Map) {
      if (obj['simpleText'] != null) return obj['simpleText'].toString();
      if (obj['runs'] is List) {
        return (obj['runs'] as List)
            .map((e) => e is Map ? (e['text']?.toString() ?? '') : '')
            .join();
      }
    }
    return '';
  }

  /// Searches YouTube for full course Playlists via Innertube Search API (filter EgIQAw%3D%3D).
  Future<List<YtPlaylistItem>> searchPlaylists(
    String query, {
    int limit = 28,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse(
                'https://www.youtube.com/youtubei/v1/search?prettyPrint=false'),
            headers: const {
              'Content-Type': 'application/json',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36',
            },
            body: jsonEncode({
              'query': query,
              'params': 'EgIQAw%3D%3D',
              'context': {
                'client': {
                  'clientName': 'WEB',
                  'clientVersion': '2.20260301.00.00',
                  'hl': 'ar',
                  'gl': 'EG',
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode != 200) return const [];
      final root = jsonDecode(res.body);
      final found = <YtPlaylistItem>[];
      final seen = <String>{};

      void walk(dynamic node) {
        if (found.length >= limit || node == null) return;
        if (node is List) {
          for (final item in node) {
            walk(item);
          }
          return;
        }
        if (node is! Map) return;

        final pr = node['playlistRenderer'];
        if (pr is Map) {
          final pid = pr['playlistId']?.toString() ?? '';
          if (pid.isNotEmpty && seen.add(pid)) {
            final title = _staticExtractText(pr['title']);
            final author = _staticExtractText(pr['shortBylineText']).isNotEmpty
                ? _staticExtractText(pr['shortBylineText'])
                : _staticExtractText(pr['longBylineText']);
            final count = pr['videoCount']?.toString() ?? '';
            String thumb = '';
            final thumbs = pr['thumbnails'];
            if (thumbs is List && thumbs.isNotEmpty) {
              final first = thumbs.first;
              if (first is Map && first['thumbnails'] is List) {
                final arr = first['thumbnails'] as List;
                if (arr.isNotEmpty && arr.last is Map) {
                  thumb = arr.last['url']?.toString() ?? '';
                }
              }
            }
            if (title.isNotEmpty) {
              found.add(
                YtPlaylistItem(
                  playlistId: pid,
                  title: title,
                  author: author.isNotEmpty ? author : 'YouTube Playlist',
                  videoCountLabel:
                      count.isNotEmpty ? '$count فيديو' : 'قائمة تشغيل',
                  thumbnailUrl: thumb,
                ),
              );
            }
          }
        }

        final lvm = node['lockupViewModel'];
        if (lvm is Map) {
          final contentType = lvm['contentType']?.toString() ?? '';
          final pid = lvm['contentId']?.toString() ?? '';
          if (contentType.contains('PLAYLIST') &&
              pid.isNotEmpty &&
              seen.add(pid)) {
            final meta = lvm['metadata']?['lockupMetadataViewModel'];
            final title = meta?['title']?['content']?.toString() ?? '';
            String author = 'YouTube Playlist';
            final rows = meta?['metadata']?['contentMetadataViewModel']
                ?['metadataRows'];
            if (rows is List && rows.isNotEmpty) {
              final parts = rows.first['metadataParts'];
              if (parts is List && parts.isNotEmpty) {
                author = parts.first['text']?['content']?.toString() ?? author;
              }
            }
            String thumb = '';
            final sources = lvm['contentImage']
                ?['collectionThumbnailViewModel']?['primaryThumbnail']
                ?['thumbnailViewModel']?['image']?['sources'];
            if (sources is List && sources.isNotEmpty && sources.last is Map) {
              thumb = sources.last['url']?.toString() ?? '';
            }
            String countLabel = 'كورس كامل';
            final overlays = lvm['contentImage']
                ?['collectionThumbnailViewModel']?['primaryThumbnail']
                ?['thumbnailViewModel']?['overlays'];
            if (overlays is List) {
              for (final ov in overlays) {
                final badges = ov?['thumbnailOverlayBadgeViewModel']
                    ?['thumbnailBadges'];
                if (badges is List && badges.isNotEmpty) {
                  final txt = badges.first?['thumbnailBadgeViewModel']?['text']
                          ?.toString() ??
                      '';
                  if (txt.isNotEmpty) {
                    countLabel = txt;
                    break;
                  }
                }
              }
            }
            if (title.isNotEmpty) {
              found.add(
                YtPlaylistItem(
                  playlistId: pid,
                  title: title,
                  author: author,
                  videoCountLabel: countLabel,
                  thumbnailUrl: thumb,
                ),
              );
            }
          }
        }

        for (final v in node.values) {
          walk(v);
        }
      }

      walk(root);
      return found;
    } catch (_) {
      return const [];
    }
  }

  /// Fetches all episodes inside a YouTube Playlist in exact course order (#1 -> end).
  Future<List<YtVideoItem>> fetchPlaylistVideos(
    String playlistId, {
    int maxVideos = 100,
  }) async {
    final yt = YoutubeExplode();
    try {
      final list = <YtVideoItem>[];
      var index = 1;
      await for (final v
          in yt.playlists.getVideos(playlistId).take(maxVideos)) {
        final id = v.id.value;
        list.add(
          YtVideoItem(
            videoId: id,
            title: v.title,
            author: v.author,
            duration: v.duration,
            thumbnailUrl: v.thumbnails.mediumResUrl.isNotEmpty
                ? v.thumbnails.mediumResUrl
                : 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
            episodeNumber: extractEpisodeNumber(v.title) ?? index,
          ),
        );
        index++;
      }
      return list;
    } catch (_) {
      return const [];
    } finally {
      yt.close();
    }
  }
}
