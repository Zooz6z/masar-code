import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'models/track_models.dart';
import 'screens/home_shell.dart';
import 'services/live_api_service.dart';
import 'services/notification_service.dart';
import 'services/track_repository.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) => true;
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
  final LiveApiService _liveApi = LiveApiService();

  bool _loading = true;
  bool _isDark = false;
  List<LearningTrack> _tracks = const [];
  List<LearningTrack> _liveAddedTracks = const [];
  Set<String> _myTrackIds = {'ecpc_2027', 'cpp_lang'};
  String _activeTrackId = 'ecpc_2027';
  Set<String> _completedLessons = {};
  int _streak = 1;
  AiProviderSettings _aiSettings = const AiProviderSettings();
  SmartNotificationSettings _notifSettings = const SmartNotificationSettings();
  final Map<String, List<TrackResource>> _customResources = {};
  final Map<String, List<String>> _syncedRoadmapTopics = {};
  List<LiveContest> _upcomingContests = const [];
  List<LiveRoadmapMeta> _liveCatalog = const [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  List<LearningTrack> get _allTracks => [..._liveAddedTracks, ..._tracks];

  Future<void> _bootstrap() async {
    final baseTracks = await _repo.loadTracks();
    final addedTracks = await _repo.loadLiveAddedTracks();
    final all = [...addedTracks, ...baseTracks];

    final myIds = await _repo.loadMyTrackIds();
    final activeId = await _repo.loadActiveTrackId();
    final completed = await _repo.loadCompletedLessons();
    final streak = await _repo.loadStreak();
    final isDark = await _repo.loadDarkMode();
    final ai = await _repo.loadAiSettings();
    final notif = await _repo.loadNotificationSettings();
    final cachedTopics = await _liveApi.loadCachedTopics(all);

    final customMap = <String, List<TrackResource>>{};
    for (final t in all) {
      customMap[t.id] = await _repo.loadCustomResources(t.id);
    }

    if (!mounted) return;
    setState(() {
      _tracks = baseTracks;
      _liveAddedTracks = addedTracks;
      _myTrackIds = myIds;
      _activeTrackId = all.any((t) => t.id == activeId)
          ? activeId
          : (all.isNotEmpty ? all.first.id : 'ecpc_2027');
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

    if (all.isNotEmpty) {
      unawaited(_syncSmartNotification());
      unawaited(_syncAllLiveDataInBackground(all));
    }
  }

  Future<void> _syncAllLiveDataInBackground(List<LearningTrack> all) async {
    final results = await Future.wait([
      _liveApi.syncAllRoadmapsSilently(all),
      _liveApi.fetchUpcomingContests(),
      _liveApi.fetchLiveRoadmapCatalog(),
    ]);
    if (!mounted) return;
    final freshTopics = results[0] as Map<String, List<String>>;
    final contests = results[1] as List<LiveContest>;
    final catalog = results[2] as List<LiveRoadmapMeta>;

    setState(() {
      if (freshTopics.isNotEmpty) {
        _syncedRoadmapTopics
          ..clear()
          ..addAll(freshTopics);
      }
      _upcomingContests = contests;
      _liveCatalog = catalog;
    });
  }

  LearningTrack get _activeTrack => _allTracks.firstWhere(
        (t) => t.id == _activeTrackId,
        orElse: () => _allTracks.first,
      );

  TrackLesson? _nextLessonFor(LearningTrack track) {
    for (final lesson in track.allLessons) {
      if (!_completedLessons.contains(lesson.id)) return lesson;
    }
    return null;
  }

  Future<void> _syncSmartNotification() async {
    if (_allTracks.isEmpty) return;
    final track = _activeTrack;
    await SmartNotificationService.instance.scheduleDailySmartReminder(
      settings: _notifSettings,
      activeTrack: track,
      nextLesson: _nextLessonFor(track),
    );
  }

  Future<void> _selectTrack(String id) async {
    final updatedMy = Set<String>.from(_myTrackIds)..add(id);
    setState(() {
      _activeTrackId = id;
      _myTrackIds = updatedMy;
    });
    await _repo.saveActiveTrackId(id);
    await _repo.saveMyTrackIds(updatedMy);
    await _syncSmartNotification();
  }

  Future<void> _toggleMyTrack(String id) async {
    final updated = Set<String>.from(_myTrackIds);
    if (updated.contains(id)) {
      updated.remove(id);
    } else {
      updated.add(id);
    }
    setState(() => _myTrackIds = updated);
    await _repo.saveMyTrackIds(updated);
  }

  Future<void> _addLiveRoadmapTrack(LiveRoadmapMeta meta) async {
    final existingId = 'live_${meta.slug}';
    if (_allTracks.any((t) => t.id == existingId)) {
      await _selectTrack(existingId);
      return;
    }
    final built = await _liveApi.buildLiveTrackFromSlug(meta);
    final updatedAdded = [built, ..._liveAddedTracks];
    final updatedMy = Set<String>.from(_myTrackIds)..add(built.id);
    final liveTopics = await _liveApi.fetchSingleRoadmapTopics(meta.slug);

    if (!mounted) return;
    setState(() {
      _liveAddedTracks = updatedAdded;
      _myTrackIds = updatedMy;
      _activeTrackId = built.id;
      if (liveTopics.isNotEmpty) {
        _syncedRoadmapTopics[built.id] = liveTopics;
      }
    });
    await _repo.saveLiveAddedTracks(updatedAdded);
    await _repo.saveMyTrackIds(updatedMy);
    await _repo.saveActiveTrackId(built.id);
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
    final all = _allTracks;
    final accent =
        all.isNotEmpty ? _activeTrack.accentColor : const Color(0xFF10B981);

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
      home: _loading || all.isEmpty
          ? const Scaffold(
              backgroundColor: AppTheme.lightCanvas,
              body: Center(child: CircularProgressIndicator()),
            )
          : HomeShell(
              tracks: all,
              myTrackIds: _myTrackIds,
              activeTrack: _activeTrack,
              completedLessons: _completedLessons,
              streak: _streak,
              isDark: _isDark,
              aiSettings: _aiSettings,
              notifSettings: _notifSettings,
              customResourcesByTrack: _customResources,
              syncedTopicsByTrack: _syncedRoadmapTopics,
              upcomingContests: _upcomingContests,
              liveCatalog: _liveCatalog,
              onSelectTrack: _selectTrack,
              onToggleMyTrack: _toggleMyTrack,
              onAddLiveRoadmap: _addLiveRoadmapTrack,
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
