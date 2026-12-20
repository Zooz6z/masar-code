import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/live_api_service.dart';
import '../theme/app_theme.dart';
import 'ai_mentor_screen.dart';
import 'resources_screen.dart';
import 'settings_screen.dart';
import 'tracks_hub_screen.dart';

class HomeShell extends StatefulWidget {
  final List<LearningTrack> tracks;
  final Set<String> myTrackIds;
  final LearningTrack activeTrack;
  final Set<String> completedLessons;
  final int streak;
  final bool isDark;
  final AiProviderSettings aiSettings;
  final SmartNotificationSettings notifSettings;
  final Map<String, List<TrackResource>> customResourcesByTrack;
  final Map<String, List<String>> syncedTopicsByTrack;
  final List<LiveContest> upcomingContests;
  final List<LiveRoadmapMeta> liveCatalog;
  final ValueChanged<String> onSelectTrack;
  final ValueChanged<String> onToggleMyTrack;
  final Future<void> Function(LiveRoadmapMeta) onAddLiveRoadmap;
  final ValueChanged<String> onToggleLesson;
  final ValueChanged<TrackResource> onAddResource;
  final ValueChanged<String> onRemoveResource;
  final ValueChanged<bool> onToggleDarkMode;
  final ValueChanged<AiProviderSettings> onUpdateAiSettings;
  final ValueChanged<SmartNotificationSettings> onUpdateNotifSettings;

  const HomeShell({
    super.key,
    required this.tracks,
    required this.myTrackIds,
    required this.activeTrack,
    required this.completedLessons,
    required this.streak,
    required this.isDark,
    required this.aiSettings,
    required this.notifSettings,
    required this.customResourcesByTrack,
    required this.syncedTopicsByTrack,
    required this.upcomingContests,
    required this.liveCatalog,
    required this.onSelectTrack,
    required this.onToggleMyTrack,
    required this.onAddLiveRoadmap,
    required this.onToggleLesson,
    required this.onAddResource,
    required this.onRemoveResource,
    required this.onToggleDarkMode,
    required this.onUpdateAiSettings,
    required this.onUpdateNotifSettings,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedTab = 0;
  TrackLesson? _focusedLessonForAi;

  late final List<ScrollController> _scrollControllers = List.generate(
    4,
    (_) => ScrollController(),
  );
  late final GlassTabBarMinimizeController _minimizeController =
      GlassTabBarMinimizeController(
    behavior: GlassBarMinimizeBehavior.onScrollDown,
  );

  @override
  void dispose() {
    _minimizeController.dispose();
    for (final c in _scrollControllers) {
      c.dispose();
    }
    super.dispose();
  }

  String get _appBarTitle => switch (_selectedTab) {
        0 => 'مسار كود',
        1 => 'مكتبة الفيديوهات',
        2 => 'المدرب الذكي AI',
        _ => 'الإعدادات',
      };

  void _openLessonInAi(TrackLesson lesson) {
    Haptics.light();
    _minimizeController.expand();
    setState(() {
      _focusedLessonForAi = lesson;
      _selectedTab = 2;
    });
  }

  Widget _buildActivePage() => switch (_selectedTab) {
        0 => TracksHubScreen(
            key: const ValueKey('tab_tracks'),
            scrollController: _scrollControllers[0],
            tracks: widget.tracks,
            myTrackIds: widget.myTrackIds,
            activeTrack: widget.activeTrack,
            completedLessons: widget.completedLessons,
            streak: widget.streak,
            examMode: widget.notifSettings.examMode,
            isDark: widget.isDark,
            customResourcesByTrack: widget.customResourcesByTrack,
            syncedTopicsByTrack: widget.syncedTopicsByTrack,
            upcomingContests: widget.upcomingContests,
            liveCatalog: widget.liveCatalog,
            onSelectTrack: widget.onSelectTrack,
            onToggleMyTrack: widget.onToggleMyTrack,
            onAddLiveRoadmap: widget.onAddLiveRoadmap,
            onToggleLesson: widget.onToggleLesson,
            onAskAiAboutLesson: _openLessonInAi,
          ),
        1 => ResourcesScreen(
            key: const ValueKey('tab_resources'),
            scrollController: _scrollControllers[1],
            tracks: widget.tracks,
            activeTrack: widget.activeTrack,
            customResources:
                widget.customResourcesByTrack[widget.activeTrack.id] ??
                    const [],
            onAddResource: widget.onAddResource,
            onRemoveResource: widget.onRemoveResource,
          ),
        2 => AiMentorScreen(
            key: const ValueKey('tab_ai'),
            activeTrack: widget.activeTrack,
            aiSettings: widget.aiSettings,
            focusedLesson: _focusedLessonForAi,
            onClearFocusedLesson: () =>
                setState(() => _focusedLessonForAi = null),
          ),
        _ => SettingsScreen(
            key: const ValueKey('tab_settings'),
            scrollController: _scrollControllers[3],
            activeTrack: widget.activeTrack,
            completedLessons: widget.completedLessons,
            isDark: widget.isDark,
            aiSettings: widget.aiSettings,
            notifSettings: widget.notifSettings,
            onToggleDarkMode: widget.onToggleDarkMode,
            onUpdateAiSettings: widget.onUpdateAiSettings,
            onUpdateNotifSettings: widget.onUpdateNotifSettings,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 40;

    return GlassScaffold(
      background: AmbientTrackBackdrop(
        accent: widget.activeTrack.accentColor,
        secondary: widget.activeTrack.secondaryColor,
        isDark: widget.isDark,
      ),
      statusBarStyle:
          widget.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        title: Text(
          _appBarTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          GlassIconButton(
            onPressed: () {
              Haptics.tap();
              widget.onToggleDarkMode(!widget.isDark);
            },
            icon: Icon(
              widget.isDark
                  ? CupertinoIcons.sun_max_fill
                  : CupertinoIcons.moon_fill,
              size: 18,
            ),
          ),
        ],
      ),
      bottomBar: keyboardOpen
          ? null
          : GlassTabBar.minimizable(
              selectedIndex: _selectedTab,
              onTabSelected: (index) {
                if (index == _selectedTab) return;
                Haptics.tap();
                FocusScope.of(context).unfocus();
                _minimizeController.expand();
                setState(() => _selectedTab = index);
              },
              minimizeController: _minimizeController,
              scrollController: _scrollControllers[_selectedTab],
              onMinimizedTabTap: () {
                Haptics.tap();
                _minimizeController.expand();
              },
              tabs: [
                GlassTab(
                  icon: Icon(_selectedTab == 0
                      ? CupertinoIcons.compass_fill
                      : CupertinoIcons.compass),
                  label: 'المسارات',
                ),
                GlassTab(
                  icon: Icon(_selectedTab == 1
                      ? CupertinoIcons.play_rectangle_fill
                      : CupertinoIcons.play_rectangle),
                  label: 'الفيديوهات',
                ),
                const GlassTab(
                  icon: Icon(CupertinoIcons.sparkles),
                  label: 'المدرب AI',
                ),
                GlassTab(
                  icon: Icon(_selectedTab == 3
                      ? CupertinoIcons.gear_alt_fill
                      : CupertinoIcons.gear_alt),
                  label: 'الإعدادات',
                ),
              ],
            ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: child,
        ),
        child: _buildActivePage(),
      ),
    );
  }
}
