import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track_models.dart';

class TrackRepository {
  static const _kCompletedLessons = 'completed_lessons_v1';
  static const _kActiveTrackId = 'active_track_id_v1';
  static const _kStreakCount = 'streak_count_v1';
  static const _kLastActiveDay = 'last_active_day_v1';
  static const _kCustomResourcesPrefix = 'custom_resources_v1_';
  static const _kDarkMode = 'dark_mode_v1';
  static const _kAiProviderType = 'ai_provider_type_v1';
  static const _kAiApiKey = 'ai_api_key_v1';
  static const _kAiBaseUrl = 'ai_base_url_v1';
  static const _kAiModel = 'ai_model_v1';
  static const _kNotifEnabled = 'notif_enabled_v1';
  static const _kNotifExamMode = 'notif_exam_mode_v1';
  static const _kNotifHour = 'notif_hour_v1';
  static const _kNotifMinute = 'notif_minute_v1';
  static const _kMyTrackIds = 'my_track_ids_v32';
  static const _kLiveAddedTracks = 'live_added_tracks_v32';

  Future<List<LearningTrack>> loadTracks() async {
    final raw = await rootBundle.loadString('assets/data/tracks.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = decoded['tracks'] as List<dynamic>? ?? const [];
    return list
        .map((e) => LearningTrack.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Set<String>> loadCompletedLessons() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_kCompletedLessons) ?? const []).toSet();
  }

  Future<void> saveCompletedLessons(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kCompletedLessons, ids.toList());
    await _touchStreak(prefs);
  }

  Future<int> loadStreak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kStreakCount) ?? 1;
  }

  Future<void> _touchStreak(SharedPreferences prefs) async {
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}';
    final lastKey = prefs.getString(_kLastActiveDay);
    if (lastKey == todayKey) return;

    final yesterday = now.subtract(const Duration(days: 1));
    final yesterdayKey = '${yesterday.year}-${yesterday.month}-${yesterday.day}';
    final current = prefs.getInt(_kStreakCount) ?? 0;
    final next = (lastKey == yesterdayKey) ? current + 1 : (current == 0 ? 1 : current + 1);
    await prefs.setInt(_kStreakCount, next);
    await prefs.setString(_kLastActiveDay, todayKey);
  }

  Future<String> loadActiveTrackId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kActiveTrackId) ?? 'ecpc_2027';
  }

  Future<void> saveActiveTrackId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveTrackId, id);
  }

  Future<List<TrackResource>> loadCustomResources(String trackId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_kCustomResourcesPrefix$trackId');
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => TrackResource.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveCustomResources(
    String trackId,
    List<TrackResource> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_kCustomResourcesPrefix$trackId',
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kDarkMode) ?? false;
  }

  Future<void> saveDarkMode(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDarkMode, isDark);
  }

  Future<AiProviderSettings> loadAiSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return AiProviderSettings(
      providerType: prefs.getString(_kAiProviderType) ?? 'gemini',
      apiKey: prefs.getString(_kAiApiKey) ?? '',
      baseUrl: prefs.getString(_kAiBaseUrl) ??
          'https://generativelanguage.googleapis.com/v1beta',
      model: prefs.getString(_kAiModel) ?? 'gemini-3.5-flash-lite',
    );
  }

  Future<void> saveAiSettings(AiProviderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAiProviderType, settings.providerType);
    await prefs.setString(_kAiApiKey, settings.apiKey.trim());
    await prefs.setString(_kAiBaseUrl, settings.baseUrl.trim());
    await prefs.setString(_kAiModel, settings.model.trim());
  }

  Future<SmartNotificationSettings> loadNotificationSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return SmartNotificationSettings(
      enabled: prefs.getBool(_kNotifEnabled) ?? true,
      examMode: prefs.getBool(_kNotifExamMode) ?? false,
      hour: prefs.getInt(_kNotifHour) ?? 20,
      minute: prefs.getInt(_kNotifMinute) ?? 0,
    );
  }

  Future<Set<String>> loadMyTrackIds() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_kMyTrackIds);
    if (saved == null) return {'ecpc_2027', 'cpp_lang'};
    return saved.toSet();
  }

  Future<void> saveMyTrackIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kMyTrackIds, ids.toList());
  }

  Future<List<LearningTrack>> loadLiveAddedTracks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLiveAddedTracks);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => LearningTrack.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLiveAddedTracks(List<LearningTrack> tracks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kLiveAddedTracks,
      jsonEncode(tracks.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> saveNotificationSettings(
    SmartNotificationSettings settings,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifEnabled, settings.enabled);
    await prefs.setBool(_kNotifExamMode, settings.examMode);
    await prefs.setInt(_kNotifHour, settings.hour);
    await prefs.setInt(_kNotifMinute, settings.minute);
  }
}
