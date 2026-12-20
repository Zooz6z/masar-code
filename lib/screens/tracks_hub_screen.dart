import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/track_models.dart';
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
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => TrackDetailScreen(
          track: track,
          isActiveTrack: track.id == widget.activeTrack.id,
          isDark: widget.isDark,
          completedLessons: widget.completedLessons,
          customResources: widget.customResourcesByTrack[track.id] ?? const [],
          onSetActive: () => widget.onSelectTrack(track.id),
          onToggleLesson: widget.onToggleLesson,
          onAskAiAboutLesson: widget.onAskAiAboutLesson,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.activeTrack;
    final accent = active.accentColor;
    final activeLessons = active.allLessons;
    final activeDone = activeLessons
        .where((l) => widget.completedLessons.contains(l.id))
        .length;
    final activeProgress =
        activeLessons.isEmpty ? 0.0 : activeDone / activeLessons.length;

    final filtered = _category == 'all'
        ? widget.tracks
        : widget.tracks.where((t) => t.category == _category).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 114, 16, 118),
      children: [
        // Active Track Spotlight Hero Card
        CleanCard(
          borderColor: accent.withValues(alpha: 0.4),
          onTap: () => _openTrackPage(active),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(active.iconData, size: 14, color: accent),
                        const SizedBox(width: 6),
                        Text(
                          'مسارك النشط الآن',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Icon(CupertinoIcons.flame_fill,
                      color: Color(0xFFF59E0B), size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '${widget.streak} يوم',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                active.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                active.tagline,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.color
                      ?.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: activeProgress,
                  minHeight: 8,
                  backgroundColor: accent.withValues(alpha: 0.16),
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    '$activeDone / ${activeLessons.length} دروس (${(activeProgress * 100).round()}%)',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => _openTrackPage(active),
                    icon: const Icon(CupertinoIcons.play_fill, size: 14),
                    label: const Text('افتح المسار'),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Category Filter Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterPill('all', 'كل المسارات (${widget.tracks.length})', accent),
              const SizedBox(width: 8),
              _filterPill('competitive', 'ECPC • ACPC • ICPC', accent),
              const SizedBox(width: 8),
              _filterPill('language', 'لغات البرمجة', accent),
              const SizedBox(width: 8),
              _filterPill('web', 'تطوير الويب و React', accent),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Rich Track Cards (Each opens its own dedicated page!)
        for (final track in filtered) ...[
          _buildTrackCard(track),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _filterPill(String key, String label, Color accent) {
    final selected = _category == key;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected
              ? Colors.white
              : Theme.of(context).textTheme.bodyMedium?.color,
        ),
      ),
      selected: selected,
      selectedColor: accent,
      onSelected: (_) => setState(() => _category = key),
    );
  }

  Widget _buildTrackCard(LearningTrack track) {
    final lessons = track.allLessons;
    final done =
        lessons.where((l) => widget.completedLessons.contains(l.id)).length;
    final progress = lessons.isEmpty ? 0.0 : done / lessons.length;
    final c = track.accentColor;

    return CleanCard(
      padding: const EdgeInsets.all(16),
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
                    colors: [c, track.secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(track.iconData, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            track.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: c.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            track.categoryLabel,
                            style: TextStyle(
                              color: c,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${track.level} • ${track.durationWeeks}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.chevron_left, size: 17),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            track.tagline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(CupertinoIcons.book, size: 13, color: c),
              const SizedBox(width: 4),
              Text('${lessons.length} دروس',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 14),
              Icon(CupertinoIcons.play_rectangle, size: 13, color: c),
              const SizedBox(width: 4),
              Text('${track.resources.length} مصادر فيديو/شيت',
                  style: const TextStyle(fontSize: 12)),
              const Spacer(),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: c,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: c.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(c),
            ),
          ),
        ],
      ),
    );
  }
}
