import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YtVideoItem {
  final String videoId;
  final String title;
  final String author;
  final Duration? duration;
  final String thumbnailUrl;

  const YtVideoItem({
    required this.videoId,
    required this.title,
    required this.author,
    required this.duration,
    required this.thumbnailUrl,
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

/// Native YouTube search & direct stream extractor using youtube_explode_dart.
/// Zero YouTube API key required, zero quota limits.
class YoutubeEngineService {
  YoutubeEngineService._();
  static final YoutubeEngineService instance = YoutubeEngineService._();

  final Map<String, List<YtVideoItem>> _searchCache = {};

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

  Future<List<YtVideoItem>> searchVideos(String query, {int limit = 14}) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];
    if (_searchCache.containsKey(clean)) {
      return _searchCache[clean]!;
    }

    final yt = YoutubeExplode();
    try {
      final results = await yt.search.search(clean);
      final items = <YtVideoItem>[];
      for (final v in results) {
        items.add(
          YtVideoItem(
            videoId: v.id.value,
            title: v.title,
            author: v.author,
            duration: v.duration,
            thumbnailUrl: v.thumbnails.highResUrl,
          ),
        );
        if (items.length >= limit) break;
      }
      if (items.isNotEmpty) {
        _searchCache[clean] = items;
      }
      return items;
    } catch (_) {
      return const [];
    } finally {
      yt.close();
    }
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
      // Official 3.1.0 fast clients: androidVr (direct MP4 muxed) + safari (clean HLS)
      final manifest = await yt.videos.streams
          .getManifest(
            videoId,
            ytClients: [
              YoutubeApiClient.androidVr,
              YoutubeApiClient.safari,
            ],
          )
          .timeout(const Duration(seconds: 7));

      // Prefer direct muxed MP4 first for instant ExoPlayer startup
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
      // Fallback handled cleanly inside NativeVideoPlayerScreen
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
