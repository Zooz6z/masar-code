import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'models/track_models.dart';
import 'screens/home_shell.dart';
import 'services/notification_service.dart';
import 'services/roadmap_sync_service.dart';
import 'services/track_repository.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();
  await SmartNotificationService.instance.initialize();

  runApp(
    LiquidGlassWidgets.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      adaptiveQuality: true,
      theme: const GlassThemeData.ios27(),
      child: const MasarCodeApp(),
    ),
  );
}

class MasarCodeApp extends StatefulWidget {
  const MasarCodeApp({super.key});

  @override
  State<MasarCodeApp> createState() => _MasarCodeAppState();
}

class _MasarCodeAppState extends State<MasarCodeApp> {
  final TrackRepository _repo = TrackRepository();
  final RoadmapSyncService _roadmapSync = RoadmapSyncService();

  bool _loading = true;
  bool _isDark = false; // Light Mode is the primary default in v3.0
  List<LearningTrack> _tracks = const [];
  String _activeTrackId = 'ecpc_2027';
  Set<String> _completedLessons = {};
  int _streak = 1;
  AiProviderSettings _aiSettings = const AiProviderSettings();
  SmartNotificationSettings _notifSettings = const SmartNotificationSettings();
  final Map<String, List<TrackResource>> _customResources = {};
  final Map<String, List<String>> _syncedRoadmapTopics = {};

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final tracks = await _repo.loadTracks();
    final activeId = await _repo.loadActiveTrackId();
    final completed = await _repo.loadCompletedLessons();
    final streak = await _repo.loadStreak();
    final isDark = await _repo.loadDarkMode();
    final ai = await _repo.loadAiSettings();
    final notif = await _repo.loadNotificationSettings();
    final cachedTopics = await _roadmapSync.loadCachedTopics(tracks);

    final customMap = <String, List<TrackResource>>{};
    for (final t in tracks) {
      customMap[t.id] = await _repo.loadCustomResources(t.id);
    }

    if (!mounted) return;
    setState(() {
      _tracks = tracks;
      _activeTrackId = tracks.any((t) => t.id == activeId)
          ? activeId
          : (tracks.isNotEmpty ? tracks.first.id : 'ecpc_2027');
      _completedLessons = completed;
      _streak = streak;
      _isDark = isDark;
      _aiSettings = ai;
      _notifSettings = notif;
      _customResources
        ..clear()
        ..addAll(customMap);
      _syncedRoadmapTopics
        ..clear()
        ..addAll(cachedTopics);
      _loading = false;
    });

    if (_tracks.isNotEmpty) {
      unawaited(_syncSmartNotification());
      unawaited(_syncRoadmapsInBackground(tracks));
    }
  }

  Future<void> _syncRoadmapsInBackground(List<LearningTrack> tracks) async {
    final fresh = await _roadmapSync.syncAllSilently(tracks);
    if (!mounted || fresh.isEmpty) return;
    setState(() {
      _syncedRoadmapTopics
        ..clear()
        ..addAll(fresh);
    });
  }

  LearningTrack get _activeTrack => _tracks.firstWhere(
        (t) => t.id == _activeTrackId,
        orElse: () => _tracks.first,
      );

  TrackLesson? _nextLessonFor(LearningTrack track) {
    for (final lesson in track.allLessons) {
      if (!_completedLessons.contains(lesson.id)) return lesson;
    }
    return null;
  }

  Future<void> _syncSmartNotification() async {
    if (_tracks.isEmpty) return;
    final track = _activeTrack;
    await SmartNotificationService.instance.scheduleDailySmartReminder(
      settings: _notifSettings,
      activeTrack: track,
      nextLesson: _nextLessonFor(track),
    );
  }

  Future<void> _selectTrack(String id) async {
    setState(() => _activeTrackId = id);
    await _repo.saveActiveTrackId(id);
    await _syncSmartNotification();
  }

  Future<void> _toggleLesson(String lessonId) async {
    final updated = Set<String>.from(_completedLessons);
    if (updated.contains(lessonId)) {
      updated.remove(lessonId);
    } else {
      updated.add(lessonId);
    }
    setState(() => _completedLessons = updated);
    await _repo.saveCompletedLessons(updated);
    final newStreak = await _repo.loadStreak();
    if (mounted) setState(() => _streak = newStreak);
    await _syncSmartNotification();
  }

  Future<void> _addCustomResource(String trackId, TrackResource res) async {
    final list = List<TrackResource>.from(_customResources[trackId] ?? const [])
      ..insert(0, res);
    setState(() => _customResources[trackId] = list);
    await _repo.saveCustomResources(trackId, list);
  }

  Future<void> _removeCustomResource(String trackId, String resId) async {
    final list = List<TrackResource>.from(_customResources[trackId] ?? const [])
      ..removeWhere((r) => r.id == resId);
    setState(() => _customResources[trackId] = list);
    await _repo.saveCustomResources(trackId, list);
  }

  Future<void> _toggleDarkMode(bool value) async {
    setState(() => _isDark = value);
    await _repo.saveDarkMode(value);
  }

  Future<void> _updateAiSettings(AiProviderSettings next) async {
    setState(() => _aiSettings = next);
    await _repo.saveAiSettings(next);
  }

  Future<void> _updateNotifSettings(SmartNotificationSettings next) async {
    setState(() => _notifSettings = next);
    await _repo.saveNotificationSettings(next);
    await _syncSmartNotification();
  }

  @override
  Widget build(BuildContext context) {
    final accent = _tracks.isNotEmpty
        ? _activeTrack.accentColor
        : const Color(0xFF10B981);

    return MaterialApp(
      title: 'مسار كود — Masar Code',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.buildTheme(brightness: Brightness.light, accent: accent),
      darkTheme: AppTheme.buildTheme(brightness: Brightness.dark, accent: accent),
      builder: (context, child) => Material(
        type: MaterialType.transparency,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: _loading || _tracks.isEmpty
          ? const Scaffold(
              backgroundColor: AppTheme.lightCanvas,
              body: Center(child: CircularProgressIndicator()),
            )
          : HomeShell(
              tracks: _tracks,
              activeTrack: _activeTrack,
              completedLessons: _completedLessons,
              streak: _streak,
              isDark: _isDark,
              aiSettings: _aiSettings,
              notifSettings: _notifSettings,
              customResourcesByTrack: _customResources,
              syncedTopicsByTrack: _syncedRoadmapTopics,
              onSelectTrack: _selectTrack,
              onToggleLesson: _toggleLesson,
              onAddResource: (res) => _addCustomResource(_activeTrack.id, res),
              onRemoveResource: (id) =>
                  _removeCustomResource(_activeTrack.id, id),
              onToggleDarkMode: _toggleDarkMode,
              onUpdateAiSettings: _updateAiSettings,
              onUpdateNotifSettings: _updateNotifSettings,
            ),
    );
  }
}
