import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../theme/app_theme.dart';
import 'track_detail_screen.dart';

class TracksHubScreen extends StatefulWidget {
  final List<LearningTrack> tracks;
  final LearningTrack activeTrack;
  final Set<String> completedLessons;
  final int streak;
  final bool examMode;
  final bool isDark;
  final Map<String, List<TrackResource>> customResourcesByTrack;
  final Map<String, List<String>> syncedTopicsByTrack;
  final ValueChanged<String> onSelectTrack;
  final ValueChanged<String> onToggleLesson;
  final ValueChanged<TrackLesson> onAskAiAboutLesson;

  const TracksHubScreen({
    super.key,
    required this.tracks,
    required this.activeTrack,
    required this.completedLessons,
    required this.streak,
    required this.examMode,
    required this.isDark,
    required this.customResourcesByTrack,
    required this.syncedTopicsByTrack,
    required this.onSelectTrack,
    required this.onToggleLesson,
    required this.onAskAiAboutLesson,
  });

  @override
  State<TracksHubScreen> createState() => _TracksHubScreenState();
}

class _TracksHubScreenState extends State<TracksHubScreen> {
  String _category = 'all';

  void _openTrackPage(LearningTrack track) {
    Haptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => TrackDetailScreen(
          track: track,
          isActiveTrack: track.id == widget.activeTrack.id,
          isDark: widget.isDark,
          completedLessons: widget.completedLessons,
          customResources: widget.customResourcesByTrack[track.id] ?? const [],
          syncedTopics: widget.syncedTopicsByTrack[track.id] ?? const [],
          onSetActive: () => widget.onSelectTrack(track.id),
          onToggleLesson: widget.onToggleLesson,
          onAskAiAboutLesson: (lesson) {
            Navigator.of(context).pop();
            widget.onAskAiAboutLesson(lesson);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = widget.activeTrack;
    final activeLessons = active.allLessons;
    final activeDone = activeLessons
        .where((l) => widget.completedLessons.contains(l.id))
        .length;
    final activeProgress =
        activeLessons.isEmpty ? 0.0 : activeDone / activeLessons.length;
    final nextLesson = activeLessons.cast<TrackLesson?>().firstWhere(
          (l) => l != null && !widget.completedLessons.contains(l.id),
          orElse: () => null,
        );

    final filteredTracks = _category == 'all'
        ? widget.tracks
        : widget.tracks.where((t) => t.category == _category).toList();

    final compCount =
        widget.tracks.where((t) => t.category == 'competitive').length;
    final langCount =
        widget.tracks.where((t) => t.category == 'language').length;
    final webCount = widget.tracks.where((t) => t.category == 'web').length;

    return ListView(
      physics: AppTheme.smoothPhysics,
      padding: const EdgeInsets.fromLTRB(16, 118, 16, 128),
      children: [
        // Active Track Hero Card
        CleanCard(
          borderColor: active.accentColor.withValues(alpha: 0.45),
          onTap: () => _openTrackPage(active),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [active.accentColor, active.secondaryColor],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(active.iconData, color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color:
                                    active.accentColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'مسارك النشط',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: active.accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(CupertinoIcons.flame_fill,
                                      size: 11, color: Colors.amber),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${widget.streak} يوم',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.amber,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          active.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_left,
                    size: 18,
                    color: active.accentColor,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                active.tagline,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'التقدم: $activeDone من ${activeLessons.length} درس',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${(activeProgress * 100).round()}%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: active.accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: activeProgress,
                  minHeight: 8,
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.07),
                  valueColor: AlwaysStoppedAnimation(active.accentColor),
                ),
              ),
              if (nextLesson != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: active.accentColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: active.accentColor.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.play_circle_fill,
                          size: 18, color: active.accentColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'الدرس التالي: ${nextLesson.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        widget.examMode ? '20 د' : nextLesson.duration,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Category Filter Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'كل المسارات (${widget.tracks.length})',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'اختر مسار لفتح صفحته',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.white54 : Colors.black45,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _FilterChipPill(
                label: 'الكل (${widget.tracks.length})',
                selected: _category == 'all',
                accent: active.accentColor,
                onTap: () {
                  Haptics.tap();
                  setState(() => _category = 'all');
                },
              ),
              const SizedBox(width: 8),
              _FilterChipPill(
                label: 'المسابقات ($compCount)',
                selected: _category == 'competitive',
                accent: active.accentColor,
                onTap: () {
                  Haptics.tap();
                  setState(() => _category = 'competitive');
                },
              ),
              const SizedBox(width: 8),
              _FilterChipPill(
                label: 'لغات و AI ($langCount)',
                selected: _category == 'language',
                accent: active.accentColor,
                onTap: () {
                  Haptics.tap();
                  setState(() => _category = 'language');
                },
              ),
              const SizedBox(width: 8),
              _FilterChipPill(
                label: 'ويب وموبايل ($webCount)',
                selected: _category == 'web',
                accent: active.accentColor,
                onTap: () {
                  Haptics.tap();
                  setState(() => _category = 'web');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Track Cards List
        ...filteredTracks.map((track) {
          final total = track.allLessons.length;
          final done = track.allLessons
              .where((l) => widget.completedLessons.contains(l.id))
              .length;
          final ratio = total == 0 ? 0.0 : done / total;
          final isCurrent = track.id == active.id;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CleanCard(
              borderColor: isCurrent
                  ? track.accentColor.withValues(alpha: 0.55)
                  : null,
              onTap: () => _openTrackPage(track),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [track.accentColor, track.secondaryColor],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(track.iconData,
                            color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    track.name,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: track.accentColor
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    track.categoryLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: track.accentColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${track.level} • ${track.durationWeeks} • ${track.resources.length} مصدر',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    track.tagline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.8,
                      height: 1.45,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 6,
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.07),
                            valueColor:
                                AlwaysStoppedAnimation(track.accentColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$done/$total',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: track.accentColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        CupertinoIcons.chevron_left,
                        size: 16,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? accent
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.82)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accent
                : (isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.07)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
    );
  }
}
