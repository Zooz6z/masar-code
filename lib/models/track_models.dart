import 'package:flutter/material.dart';

class TrackResource {
  final String id;
  final String title;
  final String type; // youtube, sheet, article
  final String author;
  final String url;
  final bool isCustom;

  const TrackResource({
    required this.id,
    required this.title,
    required this.type,
    required this.author,
    required this.url,
    this.isCustom = false,
  });

  factory TrackResource.fromJson(Map<String, dynamic> json) => TrackResource(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        type: json['type'] as String? ?? 'youtube',
        author: json['author'] as String? ?? '',
        url: json['url'] as String? ?? '',
        isCustom: json['isCustom'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'author': author,
        'url': url,
        'isCustom': isCustom,
      };
}

class TrackLesson {
  final String id;
  final String title;
  final String duration;
  final String summary;
  final String videoUrl;
  final String practiceUrl;

  const TrackLesson({
    required this.id,
    required this.title,
    required this.duration,
    required this.summary,
    required this.videoUrl,
    required this.practiceUrl,
  });

  factory TrackLesson.fromJson(Map<String, dynamic> json) => TrackLesson(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        duration: json['duration'] as String? ?? '',
        summary: json['summary'] as String? ?? '',
        videoUrl: json['videoUrl'] as String? ?? '',
        practiceUrl: json['practiceUrl'] as String? ?? '',
      );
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
}

class LearningTrack {
  final String id;
  final String name;
  final String category; // competitive, language, web
  final String level;
  final String accentHex;
  final String icon;
  final String tagline;
  final String aiRole;
  final List<TrackResource> resources;
  final List<TrackModule> modules;

  const LearningTrack({
    required this.id,
    required this.name,
    required this.category,
    required this.level,
    required this.accentHex,
    required this.icon,
    required this.tagline,
    required this.aiRole,
    required this.resources,
    required this.modules,
  });

  Color get accentColor {
    final cleaned = accentHex.replaceAll('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16) ?? 0xFF10B981;
    return Color(value);
  }

  List<TrackLesson> get allLessons =>
      modules.expand((m) => m.lessons).toList(growable: false);

  factory LearningTrack.fromJson(Map<String, dynamic> json) => LearningTrack(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        category: json['category'] as String? ?? 'language',
        level: json['level'] as String? ?? '',
        accentHex: json['accentHex'] as String? ?? '10B981',
        icon: json['icon'] as String? ?? 'code',
        tagline: json['tagline'] as String? ?? '',
        aiRole: json['aiRole'] as String? ?? '',
        resources: (json['resources'] as List<dynamic>? ?? const [])
            .map((e) => TrackResource.fromJson(e as Map<String, dynamic>))
            .toList(),
        modules: (json['modules'] as List<dynamic>? ?? const [])
            .map((e) => TrackModule.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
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
  final String providerType; // gemini | openai_compatible
  final String apiKey;
  final String baseUrl;
  final String model;

  const AiProviderSettings({
    this.providerType = 'gemini',
    this.apiKey = '',
    this.baseUrl = 'https://generativelanguage.googleapis.com/v1beta',
    this.model = 'gemini-2.5-flash',
  });

  AiProviderSettings copyWith({
    String? providerType,
    String? apiKey,
    String? baseUrl,
    String? model,
  }) =>
      AiProviderSettings(
        providerType: providerType ?? this.providerType,
        apiKey: apiKey ?? this.apiKey,
        baseUrl: baseUrl ?? this.baseUrl,
        model: model ?? this.model,
      );
}

class SmartNotificationSettings {
  final bool enabled;
  final bool examMode; // true = 20 min light mode, false = 2-3h full mode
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
