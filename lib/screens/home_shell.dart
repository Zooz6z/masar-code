import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/live_api_service.dart';
import '../theme/app_theme.dart';
import 'ai_mentor_screen.dart';
import 'ecpc_master_plan_screen.dart';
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
  int _aiAutoSendNonce = 0;
  bool _compactBar = false;

  late final List<ScrollController> _scrollControllers = List.generate(
    5,
    (index) {
      final ctrl = ScrollController();
      ctrl.addListener(() => _handleScroll(index, ctrl));
      return ctrl;
    },
  );

  void _handleScroll(int tabIndex, ScrollController ctrl) {
    if (tabIndex != _selectedTab || !ctrl.hasClients) return;
    final pos = ctrl.position;
    if (pos.pixels <= 16 && _compactBar) {
      setState(() => _compactBar = false);
      return;
    }
    if (pos.userScrollDirection == ScrollDirection.reverse &&
        pos.pixels > 28 &&
        !_compactBar) {
      setState(() => _compactBar = true);
    } else if (pos.userScrollDirection == ScrollDirection.forward &&
        _compactBar) {
      setState(() => _compactBar = false);
    }
  }

  @override
  void dispose() {
    for (final c in _scrollControllers) {
      c.dispose();
    }
    super.dispose();
  }

  String get _appBarTitle => switch (_selectedTab) {
        0 => 'مسار كود',
        1 => 'خطة ECPC 2027',
        2 => 'مكتبة الفيديوهات والكورسات',
        3 => 'المدرس الذكي AI',
        _ => 'الإعدادات',
      };

  /// Opens AI Mentor tab and triggers an automatic immediate explanation message for [lesson].
  void _openLessonInAi(TrackLesson lesson) {
    Haptics.medium();
    setState(() {
      _focusedLessonForAi = lesson;
      _aiAutoSendNonce++;
      _selectedTab = 3;
      _compactBar = false;
    });
  }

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
          bidiSafe(_appBarTitle),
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
      bottomBar: AnimatedSlide(
        offset: keyboardOpen
            ? const Offset(0, 1.5)
            : (_compactBar ? const Offset(0, 0.14) : Offset.zero),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: _compactBar ? 0.86 : 1.0,
          alignment: Alignment.bottomCenter,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: keyboardOpen ? 0.0 : (_compactBar ? 0.94 : 1.0),
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: keyboardOpen,
              child: GlassTabBar.bottom(
                selectedIndex: _selectedTab,
                onTabSelected: (index) {
                  if (index == _selectedTab) {
                    if (_compactBar) setState(() => _compactBar = false);
                    return;
                  }
                  Haptics.tap();
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _selectedTab = index;
                    _compactBar = false;
                  });
                },
                tabs: const [
                  GlassTab(
                    icon: Icon(CupertinoIcons.compass_fill),
                    label: 'المسارات',
                  ),
                  GlassTab(
                    icon: Icon(CupertinoIcons.flag_fill),
                    label: 'خطة ECPC',
                  ),
                  GlassTab(
                    icon: Icon(CupertinoIcons.play_rectangle_fill),
                    label: 'الفيديوهات',
                  ),
                  GlassTab(
                    icon: Icon(CupertinoIcons.sparkles),
                    label: 'المدرس AI',
                  ),
                  GlassTab(
                    icon: Icon(CupertinoIcons.gear_alt_fill),
                    label: 'الإعدادات',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          TracksHubScreen(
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
          EcpcMasterPlanScreen(
            scrollController: _scrollControllers[1],
            accent: widget.activeTrack.accentColor,
            isDark: widget.isDark,
          ),
          ResourcesScreen(
            scrollController: _scrollControllers[2],
            tracks: widget.tracks,
            activeTrack: widget.activeTrack,
            customResources:
                widget.customResourcesByTrack[widget.activeTrack.id] ??
                    const [],
            onAddResource: widget.onAddResource,
            onRemoveResource: widget.onRemoveResource,
          ),
          AiMentorScreen(
            scrollController: _scrollControllers[3],
            activeTrack: widget.activeTrack,
            aiSettings: widget.aiSettings,
            focusedLesson: _focusedLessonForAi,
            autoSendNonce: _aiAutoSendNonce,
            onClearFocusedLesson: () =>
                setState(() => _focusedLessonForAi = null),
          ),
          SettingsScreen(
            scrollController: _scrollControllers[4],
            activeTrack: widget.activeTrack,
            completedLessons: widget.completedLessons,
            isDark: widget.isDark,
            aiSettings: widget.aiSettings,
            notifSettings: widget.notifSettings,
            onToggleDarkMode: widget.onToggleDarkMode,
            onUpdateAiSettings: widget.onUpdateAiSettings,
            onUpdateNotifSettings: widget.onUpdateNotifSettings,
          ),
        ],
      ),
    );
  }
}
