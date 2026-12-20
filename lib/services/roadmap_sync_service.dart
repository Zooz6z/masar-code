import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track_models.dart';

/// Silently syncs live roadmap topics from roadmap.sh JSON API in the background
/// with 24-hour local SharedPreferences caching. Never blocks UI or shows errors.
class RoadmapSyncService {
  static const _kCachePrefix = 'roadmap_topics_v3_';
  static const _kCacheTimePrefix = 'roadmap_time_v3_';
  static const _cacheTtlHours = 24;

  Future<Map<String, List<String>>> loadCachedTopics(
    List<LearningTrack> tracks,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final result = <String, List<String>>{};
    for (final track in tracks) {
      if (track.roadmapSlug.isEmpty) continue;
      final cached = prefs.getStringList('$_kCachePrefix${track.roadmapSlug}');
      if (cached != null && cached.isNotEmpty) {
        result[track.id] = cached;
      }
    }
    return result;
  }

  Future<Map<String, List<String>>> syncAllSilently(
    List<LearningTrack> tracks,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final synced = <String, List<String>>{};
    final slugCache = <String, List<String>>{};

    for (final track in tracks) {
      final slug = track.roadmapSlug.trim();
      if (slug.isEmpty) continue;

      if (slugCache.containsKey(slug)) {
        synced[track.id] = slugCache[slug]!;
        continue;
      }

      final lastSyncMs = prefs.getInt('$_kCacheTimePrefix$slug') ?? 0;
      final cached = prefs.getStringList('$_kCachePrefix$slug');
      final ageHours = (nowMs - lastSyncMs) / (1000 * 60 * 60);

      if (cached != null && cached.isNotEmpty && ageHours < _cacheTtlHours) {
        slugCache[slug] = cached;
        synced[track.id] = cached;
        continue;
      }

      final fetched = await _fetchSlugTopics(slug);
      if (fetched.isNotEmpty) {
        slugCache[slug] = fetched;
        synced[track.id] = fetched;
        await prefs.setStringList('$_kCachePrefix$slug', fetched);
        await prefs.setInt('$_kCacheTimePrefix$slug', nowMs);
      } else if (cached != null && cached.isNotEmpty) {
        slugCache[slug] = cached;
        synced[track.id] = cached;
      }
    }

    return synced;
  }

  Future<List<String>> _fetchSlugTopics(String slug) async {
    try {
      final uri = Uri.parse('https://roadmap.sh/$slug.json');
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return const [];

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const [];
      final rawNodes = decoded['nodes'];
      if (rawNodes is! List) return const [];

      final entries = <_RoadmapNodeEntry>[];
      for (final item in rawNodes) {
        if (item is! Map<String, dynamic>) continue;
        final type = (item['type'] as String? ?? '').toLowerCase();
        if (type != 'topic' && type != 'subtopic') continue;

        final data = item['data'];
        if (data is! Map<String, dynamic>) continue;
        final label = (data['label'] as String? ?? '').trim();
        if (label.length < 2 || label.length > 64) continue;

        final pos = item['position'];
        double y = 0;
        double x = 0;
        if (pos is Map<String, dynamic>) {
          y = (pos['y'] as num?)?.toDouble() ?? 0;
          x = (pos['x'] as num?)?.toDouble() ?? 0;
        }
        entries.add(_RoadmapNodeEntry(label: label, y: y, x: x));
      }

      entries.sort((a, b) {
        final dy = a.y.compareTo(b.y);
        if (dy != 0) return dy;
        return a.x.compareTo(b.x);
      });

      final seen = <String>{};
      final topics = <String>[];
      for (final e in entries) {
        final key = e.label.toLowerCase();
        if (seen.add(key)) {
          topics.add(e.label);
          if (topics.length >= 24) break;
        }
      }
      return topics;
    } catch (_) {
      return const [];
    }
  }
}

class _RoadmapNodeEntry {
  final String label;
  final double y;
  final double x;

  const _RoadmapNodeEntry({
    required this.label,
    required this.y,
    required this.x,
  });
}
