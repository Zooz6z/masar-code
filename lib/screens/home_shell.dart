import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/track_models.dart';
import '../theme/app_theme.dart';
import 'ai_mentor_screen.dart';
import 'resources_screen.dart';
import 'roadmap_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  final List<LearningTrack> tracks;
  final LearningTrack activeTrack;
  final Set<String> completedLessons;
  final int streak;
  final bool isDark;
  final AiProviderSettings aiSettings;
  final SmartNotificationSettings notifSettings;
  final List<TrackResource> customResources;
  final ValueChanged<String> onSelectTrack;
  final ValueChanged<String> onToggleLesson;
  final ValueChanged<TrackResource> onAddResource;
  final ValueChanged<String> onRemoveResource;
  final ValueChanged<bool> onToggleDarkMode;
  final ValueChanged<AiProviderSettings> onUpdateAiSettings;
  final ValueChanged<SmartNotificationSettings> onUpdateNotifSettings;

  const HomeShell({
    super.key,
    required this.tracks,
    required this.activeTrack,
    required this.completedLessons,
    required this.streak,
    required this.isDark,
    required this.aiSettings,
    required this.notifSettings,
    required this.customResources,
    required this.onSelectTrack,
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

  String get _appBarTitle => switch (_selectedTab) {
        0 => 'مسار كود • ${widget.activeTrack.name}',
        1 => 'مصادر ${widget.activeTrack.name}',
        2 => 'المدرب الذكي AI',
        _ => 'الإعدادات والإشعارات',
      };

  void _openLessonInAi(TrackLesson lesson) {
    setState(() {
      _focusedLessonForAi = lesson;
      _selectedTab = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      RoadmapScreen(
        tracks: widget.tracks,
        activeTrack: widget.activeTrack,
        completedLessons: widget.completedLessons,
        streak: widget.streak,
        examMode: widget.notifSettings.examMode,
        onSelectTrack: widget.onSelectTrack,
        onToggleLesson: widget.onToggleLesson,
        onAskAiAboutLesson: _openLessonInAi,
      ),
      ResourcesScreen(
        activeTrack: widget.activeTrack,
        customResources: widget.customResources,
        onAddResource: widget.onAddResource,
        onRemoveResource: widget.onRemoveResource,
      ),
      AiMentorScreen(
        activeTrack: widget.activeTrack,
        aiSettings: widget.aiSettings,
        focusedLesson: _focusedLessonForAi,
        onClearFocusedLesson: () => setState(() => _focusedLessonForAi = null),
      ),
      SettingsScreen(
        activeTrack: widget.activeTrack,
        completedLessons: widget.completedLessons,
        isDark: widget.isDark,
        aiSettings: widget.aiSettings,
        notifSettings: widget.notifSettings,
        onToggleDarkMode: widget.onToggleDarkMode,
        onUpdateAiSettings: widget.onUpdateAiSettings,
        onUpdateNotifSettings: widget.onUpdateNotifSettings,
      ),
    ];

    return GlassScaffold(
      background: AmbientTrackBackdrop(
        accent: widget.activeTrack.accentColor,
        isDark: widget.isDark,
      ),
      statusBarStyle:
          widget.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        title: Text(
          _appBarTitle,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          GlassIconButton(
            onPressed: () => widget.onToggleDarkMode(!widget.isDark),
            icon: Icon(
              widget.isDark
                  ? CupertinoIcons.sun_max_fill
                  : CupertinoIcons.moon_fill,
              size: 18,
            ),
          ),
        ],
      ),
      bottomBar: GlassTabBar.bottom(
        selectedIndex: _selectedTab,
        onTabSelected: (index) => setState(() => _selectedTab = index),
        tabs: const [
          GlassTab(icon: Icon(CupertinoIcons.map), label: 'المسار'),
          GlassTab(icon: Icon(CupertinoIcons.play_rectangle), label: 'المصادر'),
          GlassTab(icon: Icon(CupertinoIcons.sparkles), label: 'المدرب AI'),
          GlassTab(icon: Icon(CupertinoIcons.slider_horizontal_3), label: 'الإعدادات'),
        ],
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: pages,
      ),
    );
  }
}
