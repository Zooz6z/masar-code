import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track_models.dart';

class LiveContest {
  final int id;
  final String name;
  final int startTimeSeconds;
  final int durationSeconds;

  const LiveContest({
    required this.id,
    required this.name,
    required this.startTimeSeconds,
    required this.durationSeconds,
  });

  String get url => 'https://codeforces.com/contest/$id';

  String get countdownLabel {
    final start = DateTime.fromMillisecondsSinceEpoch(startTimeSeconds * 1000);
    final diff = start.difference(DateTime.now());
    if (diff.isNegative) return 'جارية الآن';
    if (diff.inDays > 0) {
      return 'بعد ${diff.inDays} يوم و ${diff.inHours % 24} ساعة';
    }
    if (diff.inHours > 0) {
      return 'بعد ${diff.inHours} ساعة و ${diff.inMinutes % 60} د';
    }
    return 'بعد ${diff.inMinutes} دقيقة';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startTimeSeconds': startTimeSeconds,
        'durationSeconds': durationSeconds,
      };

  factory LiveContest.fromJson(Map<String, dynamic> json) => LiveContest(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name'] as String? ?? '',
        startTimeSeconds: (json['startTimeSeconds'] as num?)?.toInt() ?? 0,
        durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 7200,
      );
}

class LiveRoadmapMeta {
  final String slug;
  final String title;
  final String description;

  const LiveRoadmapMeta({
    required this.slug,
    required this.title,
    required this.description,
  });
}

/// Live API engine connecting Masar Code to:
/// 1) roadmap.sh JSON API (live topics per track)
/// 2) GitHub developer-roadmap live catalog (discover & add any real roadmap)
/// 3) Codeforces public API (real upcoming competitive programming contests)
class LiveApiService {
  static const _kRoadmapPrefix = 'roadmap_topics_v3_';
  static const _kRoadmapTimePrefix = 'roadmap_time_v3_';
  static const _kCatalogCache = 'roadmap_catalog_v32';
  static const _kCatalogTime = 'roadmap_catalog_time_v32';
  static const _kContestsCache = 'cf_contests_v32';
  static const _kContestsTime = 'cf_contests_time_v32';

  static const Map<String, String> _knownArabicDescriptions = {
    'backend': 'بناء السيرفرات وقواعد البيانات والـ APIs والأمان من الصفر حتى الاحتراف.',
    'devops': 'إدارة السيرفرات و Docker و Kubernetes و CI/CD والنشر السحابي.',
    'cyber-security': 'أساسيات أمن المعلومات، الشبكات، اختبار الاختراق، والدفاع السيبراني.',
    'android': 'تطوير تطبيقات أندرويد الاحترافية باستخدام Kotlin و Jetpack Compose.',
    'ios': 'تطوير تطبيقات الآيفون والآيباد باستخدام Swift و SwiftUI.',
    'docker': 'حاويات التطبيقات (Containers) وبناء الصور ونشرها باحترافية.',
    'kubernetes': 'إدارة وتشغيل الحاويات على نطاق واسع (Container Orchestration).',
    'typescript': 'إتقان TypeScript لكتابة كود جافاسكربت قوي وآمن للمشاريع الكبيرة.',
    'golang': 'لغة Go السريعة لبناء الأنظمة الموزعة والخدمات الخلفية عالية الأداء.',
    'rust': 'لغة Rust الحديثة للأنظمة السريعة والآمنة بدون أخطاء ذاكرة.',
    'system-design': 'تصميم الأنظمة العملاقة القابلة للتوسع (Scalability, Caching, Load Balancing).',
    'computer-science': 'أساسيات علوم الحاسب: هياكل البيانات، الخوارزميات، أنظمة التشغيل، والشبكات.',
    'nodejs': 'بناء تطبيقات ويب و APIs سريعة باستخدام Node.js و Express.',
    'nextjs': 'إطار عمل Next.js الاحترافي لبناء تطبيقات React كاملة وسريعة.',
    'linux': 'إتقان نظام لينكس وسطر الأوامر وإدارة السيرفرات.',
    'git-github': 'إدارة الأكواد والعمل الجماعي باستخدام Git و GitHub.',
    'mongodb': 'قواعد البيانات غير العلائقية NoSQL وتصميم المجموعات في MongoDB.',
    'postgresql': 'إتقان قواعد بيانات PostgreSQL والاستعلامات المتقدمة والأداء.',
    'machine-learning': 'تعلم الآلة والنماذج التنبؤية والرياضيات التطبيقية للذكاء الاصطناعي.',
    'data-analyst': 'تحليل البيانات وتنظيفها واستخراج الرؤى باستخدام Python و SQL.',
    'game-developer': 'صناعة وتطوير الألعاب ومحركات الألعاب والرسوميات.',
    'qa': 'اختبار البرمجيات وضمان الجودة والأتمتة (Software Testing & QA).',
  };

  Future<Map<String, List<String>>> loadCachedTopics(
    List<LearningTrack> tracks,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final result = <String, List<String>>{};
    for (final track in tracks) {
      if (track.roadmapSlug.isEmpty) continue;
      final cached = prefs.getStringList('$_kRoadmapPrefix${track.roadmapSlug}');
      if (cached != null && cached.isNotEmpty) {
        result[track.id] = cached;
      }
    }
    return result;
  }

  Future<Map<String, List<String>>> syncAllRoadmapsSilently(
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

      final lastSyncMs = prefs.getInt('$_kRoadmapTimePrefix$slug') ?? 0;
      final cached = prefs.getStringList('$_kRoadmapPrefix$slug');
      final ageHours = (nowMs - lastSyncMs) / (1000 * 60 * 60);

      if (cached != null && cached.isNotEmpty && ageHours < 24) {
        slugCache[slug] = cached;
        synced[track.id] = cached;
        continue;
      }

      final fetched = await fetchSingleRoadmapTopics(slug);
      if (fetched.isNotEmpty) {
        slugCache[slug] = fetched;
        synced[track.id] = fetched;
        await prefs.setStringList('$_kRoadmapPrefix$slug', fetched);
        await prefs.setInt('$_kRoadmapTimePrefix$slug', nowMs);
      } else if (cached != null && cached.isNotEmpty) {
        slugCache[slug] = cached;
        synced[track.id] = cached;
      }
    }
    return synced;
  }

  Future<List<String>> fetchSingleRoadmapTopics(String slug) async {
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

      final entries = <_NodePos>[];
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
        entries.add(_NodePos(label: label, y: y, x: x));
      }

      entries.sort((a, b) {
        final dy = a.y.compareTo(b.y);
        return dy != 0 ? dy : a.x.compareTo(b.x);
      });

      final seen = <String>{};
      final topics = <String>[];
      for (final e in entries) {
        if (seen.add(e.label.toLowerCase())) {
          topics.add(e.label);
          if (topics.length >= 28) break;
        }
      }
      return topics;
    } catch (_) {
      return const [];
    }
  }

  /// Fetches the live official list of roadmaps from roadmap.sh GitHub repo API.
  Future<List<LiveRoadmapMeta>> fetchLiveRoadmapCatalog() async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = prefs.getInt(_kCatalogTime) ?? 0;
    final cachedSlugs = prefs.getStringList(_kCatalogCache);

    List<String> slugs = cachedSlugs ?? const [];
    if (slugs.isEmpty || (nowMs - lastMs) > 24 * 60 * 60 * 1000) {
      try {
        final uri = Uri.parse(
          'https://api.github.com/repos/kamranahmedse/developer-roadmap/contents/src/data/roadmaps',
        );
        final res = await http
            .get(uri, headers: const {'Accept': 'application/vnd.github+json'})
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final list = jsonDecode(res.body);
          if (list is List) {
            final fetched = <String>[];
            for (final item in list) {
              if (item is Map<String, dynamic> && item['type'] == 'dir') {
                final name = (item['name'] as String? ?? '').trim();
                if (name.isNotEmpty) fetched.add(name);
              }
            }
            if (fetched.isNotEmpty) {
              slugs = fetched;
              await prefs.setStringList(_kCatalogCache, slugs);
              await prefs.setInt(_kCatalogTime, nowMs);
            }
          }
        }
      } catch (_) {
        // Silent fallback to cached list or curated known slugs
      }
    }

    if (slugs.isEmpty) {
      slugs = _knownArabicDescriptions.keys.toList();
    }

    return slugs.map((slug) {
      final title = slug
          .split('-')
          .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');
      final desc = _knownArabicDescriptions[slug] ??
          'مسار عالمي مباشر من roadmap.sh يغطي خطوات تعلم $title بالترتيب المعتمد.';
      return LiveRoadmapMeta(slug: slug, title: title, description: desc);
    }).toList();
  }

  /// Builds a real LearningTrack dynamically from a live roadmap.sh slug!
  Future<LearningTrack> buildLiveTrackFromSlug(LiveRoadmapMeta meta) async {
    final topics = await fetchSingleRoadmapTopics(meta.slug);
    final effectiveTopics = topics.isNotEmpty
        ? topics
        : ['أساسيات ${meta.title}', 'المفاهيم المتوسطة', 'مشاريع عملية'];

    final lessons = <TrackLesson>[];
    for (int i = 0; i < effectiveTopics.length && i < 12; i++) {
      final topic = effectiveTopics[i];
      final encoded = Uri.encodeQueryComponent('${meta.title} $topic Arabic');
      lessons.add(
        TrackLesson(
          id: 'live_${meta.slug}_$i',
          title: '${i + 1}. $topic',
          duration: '25 د',
          summary:
              'شرح عملي لموضوع "$topic" ضمن خريطة ${meta.title} الحية من roadmap.sh.',
          keyPoints: [
            'فهم دور $topic داخل مسار ${meta.title}',
            'التطبيق العملي بمثال حقيقي قابل للتنفيذ',
            'اسأل المدرب الذكي AI لشرح تفصيلي أو اختبار سريع',
          ],
          videoUrl: 'https://www.youtube.com/results?search_query=$encoded',
          practiceUrl: 'https://roadmap.sh/${meta.slug}',
        ),
      );
    }

    return LearningTrack(
      id: 'live_${meta.slug}',
      name: 'مسار ${meta.title}',
      shortName: meta.title,
      category: 'language',
      level: 'خريطة حية (API)',
      durationWeeks: '${(lessons.length / 2).ceil()} أسابيع',
      accentHex: '0EA5E9',
      secondaryHex: '0284C7',
      icon: 'globe',
      roadmapSlug: meta.slug,
      tagline: meta.description,
      overview:
          '${meta.description} تم توليد هذا المسار مباشرة من خريطة roadmap.sh الرسمية (${effectiveTopics.length} موضوع محدث).',
      outcomes: effectiveTopics.take(5).toList(),
      aiRole: 'مدرب متخصص في ${meta.title} يشرح خطوة بخطوة باللهجة المصرية.',
      resources: [
        TrackResource(
          id: 'res_live_${meta.slug}_yt',
          title: 'كورس شرح ${meta.title} كامل (يوتيوب)',
          type: 'youtube',
          author: 'YouTube Courses',
          duration: 'شروحات مباشرة',
          url:
              'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent("${meta.title} full course Arabic")}',
        ),
        TrackResource(
          id: 'res_live_${meta.slug}_map',
          title: 'الخريطة التفاعلية الرسمية (${meta.title})',
          type: 'article',
          author: 'roadmap.sh',
          duration: 'مرجع حي',
          url: 'https://roadmap.sh/${meta.slug}',
        ),
      ],
      modules: [
        TrackModule(
          id: 'mod_live_${meta.slug}',
          title: 'خريطة التعلم الحية (${meta.title})',
          subtitle: 'مرتّبة تلقائيًا من roadmap.sh API',
          lessons: lessons,
        ),
      ],
    );
  }

  /// Fetches real upcoming competitive programming contests from Codeforces API.
  Future<List<LiveContest>> fetchUpcomingContests() async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = prefs.getInt(_kContestsTime) ?? 0;
    final cachedRaw = prefs.getString(_kContestsCache);

    if (cachedRaw != null && (nowMs - lastMs) < 30 * 60 * 1000) {
      try {
        final list = jsonDecode(cachedRaw) as List<dynamic>;
        return list
            .map((e) => LiveContest.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    try {
      final uri = Uri.parse('https://codeforces.com/api/contest.list?gym=false');
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        if (decoded['status'] == 'OK') {
          final rawList = decoded['result'] as List<dynamic>? ?? const [];
          final upcoming = <LiveContest>[];
          for (final item in rawList) {
            if (item is! Map<String, dynamic>) continue;
            if (item['phase'] != 'BEFORE') continue;
            upcoming.add(LiveContest.fromJson(item));
          }
          upcoming.sort(
            (a, b) => a.startTimeSeconds.compareTo(b.startTimeSeconds),
          );
          final top = upcoming.take(5).toList();
          if (top.isNotEmpty) {
            await prefs.setString(
              _kContestsCache,
              jsonEncode(top.map((e) => e.toJson()).toList()),
            );
            await prefs.setInt(_kContestsTime, nowMs);
          }
          return top;
        }
      }
    } catch (_) {}

    if (cachedRaw != null) {
      try {
        final list = jsonDecode(cachedRaw) as List<dynamic>;
        return list
            .map((e) => LiveContest.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    return const [];
  }
}

class _NodePos {
  final String label;
  final double y;
  final double x;

  const _NodePos({required this.label, required this.y, required this.x});
}
