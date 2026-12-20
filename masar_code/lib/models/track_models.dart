import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class TrackResource {
  final String id;
  final String title;
  final String type; // youtube, sheet, article
  final String author;
  final String duration;
  final String url;
  final bool isCustom;

  const TrackResource({
    required this.id,
    required this.title,
    required this.type,
    required this.author,
    this.duration = '',
    required this.url,
    this.isCustom = false,
  });

  factory TrackResource.fromJson(Map<String, dynamic> json) => TrackResource(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        type: json['type'] as String? ?? 'youtube',
        author: json['author'] as String? ?? '',
        duration: json['duration'] as String? ?? '',
        url: json['url'] as String? ?? '',
        isCustom: json['isCustom'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'author': author,
        'duration': duration,
        'url': url,
        'isCustom': isCustom,
      };
}

class TrackLesson {
  final String id;
  final String title;
  final String duration;
  final String summary;
  final List<String> keyPoints;
  final String codePreview;
  final String videoUrl;
  final String practiceUrl;

  const TrackLesson({
    required this.id,
    required this.title,
    required this.duration,
    required this.summary,
    this.keyPoints = const [],
    this.codePreview = '',
    required this.videoUrl,
    required this.practiceUrl,
  });

  factory TrackLesson.fromJson(Map<String, dynamic> json) => TrackLesson(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        duration: json['duration'] as String? ?? '',
        summary: json['summary'] as String? ?? '',
        keyPoints: (json['keyPoints'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        codePreview: json['codePreview'] as String? ?? '',
        videoUrl: json['videoUrl'] as String? ?? '',
        practiceUrl: json['practiceUrl'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'duration': duration,
        'summary': summary,
        'keyPoints': keyPoints,
        'codePreview': codePreview,
        'videoUrl': videoUrl,
        'practiceUrl': practiceUrl,
      };
}

class TrackModule {
  final String id;
  final String title;
  final String subtitle;
  final List<TrackLesson> lessons;

  const TrackModule({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.lessons,
  });

  factory TrackModule.fromJson(Map<String, dynamic> json) => TrackModule(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        subtitle: json['subtitle'] as String? ?? '',
        lessons: (json['lessons'] as List<dynamic>? ?? const [])
            .map((e) => TrackLesson.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'lessons': lessons.map((e) => e.toJson()).toList(),
      };
}

class LearningTrack {
  final String id;
  final String name;
  final String shortName;
  final String category; // competitive, language, web
  final String level;
  final String durationWeeks;
  final String accentHex;
  final String secondaryHex;
  final String icon;
  final String roadmapSlug;
  final String tagline;
  final String overview;
  final List<String> outcomes;
  final String aiRole;
  final List<TrackResource> resources;
  final List<TrackModule> modules;

  const LearningTrack({
    required this.id,
    required this.name,
    required this.shortName,
    required this.category,
    required this.level,
    required this.durationWeeks,
    required this.accentHex,
    required this.secondaryHex,
    required this.icon,
    this.roadmapSlug = '',
    required this.tagline,
    required this.overview,
    required this.outcomes,
    required this.aiRole,
    required this.resources,
    required this.modules,
  });

  Color get accentColor {
    final cleaned = accentHex.replaceAll('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16) ?? 0xFF10B981;
    return Color(value);
  }

  Color get secondaryColor {
    final cleaned = secondaryHex.replaceAll('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16) ?? 0xFF059669;
    return Color(value);
  }

  IconData get iconData => switch (icon) {
        'trophy' => CupertinoIcons.rosette,
        'globe' => CupertinoIcons.globe,
        'star' => CupertinoIcons.star_circle_fill,
        'chart' => CupertinoIcons.graph_square_fill,
        'briefcase' => CupertinoIcons.briefcase_fill,
        'medal' => CupertinoIcons.flame_fill,
        'code' => CupertinoIcons.chevron_left_slash_chevron_right,
        'cpu' => CupertinoIcons.gear_alt_fill,
        'coffee' => CupertinoIcons.cube_box_fill,
        'layers' => CupertinoIcons.layers_alt_fill,
        'terminal' => CupertinoIcons.command,
        'layout' => CupertinoIcons.doc_richtext,
        'palette' => CupertinoIcons.paintbrush_fill,
        'bolt' => CupertinoIcons.bolt_fill,
        'atom' => CupertinoIcons.sparkles,
        'phone' => CupertinoIcons.device_phone_portrait,
        'database' => CupertinoIcons.tray_full_fill,
        'brain' => CupertinoIcons.wand_stars,
        _ => CupertinoIcons.chevron_left_slash_chevron_right,
      };

  String get categoryLabel => switch (category) {
        'competitive' => 'مسابقات',
        'language' => 'لغة وتخصص',
        'web' => 'ويب وموبايل',
        _ => 'مسار',
      };

  List<TrackLesson> get allLessons =>
      modules.expand((m) => m.lessons).toList(growable: false);

  factory LearningTrack.fromJson(Map<String, dynamic> json) => LearningTrack(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        shortName:
            json['shortName'] as String? ?? (json['name'] as String? ?? ''),
        category: json['category'] as String? ?? 'language',
        level: json['level'] as String? ?? '',
        durationWeeks: json['durationWeeks'] as String? ?? '',
        accentHex: json['accentHex'] as String? ?? '10B981',
        secondaryHex: json['secondaryHex'] as String? ?? '059669',
        icon: json['icon'] as String? ?? 'code',
        roadmapSlug: json['roadmapSlug'] as String? ?? '',
        tagline: json['tagline'] as String? ?? '',
        overview:
            json['overview'] as String? ?? (json['tagline'] as String? ?? ''),
        outcomes: (json['outcomes'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        aiRole: json['aiRole'] as String? ??
            'مدرب برمجة صبور يشرح للمبتدئ من الصفر بأسلوب مصري بسيط.',
        resources: (json['resources'] as List<dynamic>? ?? const [])
            .map((e) => TrackResource.fromJson(e as Map<String, dynamic>))
            .toList(),
        modules: (json['modules'] as List<dynamic>? ?? const [])
            .map((e) => TrackModule.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shortName': shortName,
        'category': category,
        'level': level,
        'durationWeeks': durationWeeks,
        'accentHex': accentHex,
        'secondaryHex': secondaryHex,
        'icon': icon,
        'roadmapSlug': roadmapSlug,
        'tagline': tagline,
        'overview': overview,
        'outcomes': outcomes,
        'aiRole': aiRole,
        'resources': resources.map((e) => e.toJson()).toList(),
        'modules': modules.map((e) => e.toJson()).toList(),
      };
}

class ChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;

  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
  });
}

class AiProviderSettings {
  final String providerType;
  final String apiKey;
  final String baseUrl;
  final String model;

  const AiProviderSettings({
    this.providerType = 'gemini',
    this.apiKey = '',
    this.baseUrl = 'https://generativelanguage.googleapis.com/v1beta',
    this.model = 'gemini-3.5-flash-lite',
  });
}

class SmartNotificationSettings {
  final bool enabled;
  final bool examMode;
  final int hour;
  final int minute;

  const SmartNotificationSettings({
    this.enabled = true,
    this.examMode = false,
    this.hour = 20,
    this.minute = 0,
  });

  SmartNotificationSettings copyWith({
    bool? enabled,
    bool? examMode,
    int? hour,
    int? minute,
  }) =>
      SmartNotificationSettings(
        enabled: enabled ?? this.enabled,
        examMode: examMode ?? this.examMode,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );
}
