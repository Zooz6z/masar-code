import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';

class RoadmapScreen extends StatefulWidget {
  final List<LearningTrack> tracks;
  final LearningTrack activeTrack;
  final Set<String> completedLessons;
  final int streak;
  final bool examMode;
  final ValueChanged<String> onSelectTrack;
  final ValueChanged<String> onToggleLesson;
  final ValueChanged<TrackLesson> onAskAiAboutLesson;

  const RoadmapScreen({
    super.key,
    required this.tracks,
    required this.activeTrack,
    required this.completedLessons,
    required this.streak,
    required this.examMode,
    required this.onSelectTrack,
    required this.onToggleLesson,
    required this.onAskAiAboutLesson,
  });

  @override
  State<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends State<RoadmapScreen> {
  String _selectedCategory = 'all';

  Future<void> _launchExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = widget.activeTrack.accentColor;
    final filteredTracks = _selectedCategory == 'all'
        ? widget.tracks
        : widget.tracks.where((t) => t.category == _selectedCategory).toList();

    final allLessons = widget.activeTrack.allLessons;
    final doneCount =
        allLessons.where((l) => widget.completedLessons.contains(l.id)).length;
    final progress =
        allLessons.isEmpty ? 0.0 : doneCount / allLessons.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 108, 16, 110),
      children: [
        // Category Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _categoryChip('all', 'الكل (${widget.tracks.length})', accent),
              const SizedBox(width: 8),
              _categoryChip('competitive', 'مسابقات ECPC / ACPC / ICPC', accent),
              const SizedBox(width: 8),
              _categoryChip('language', 'لغات البرمجة', accent),
              const SizedBox(width: 8),
              _categoryChip('web', 'الويب و React', accent),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Horizontal Track Switcher
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: filteredTracks.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final track = filteredTracks[index];
              final isSelected = track.id == widget.activeTrack.id;
              return ChoiceChip(
                label: Text(
                  track.name,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? Colors.white
                        : theme.textTheme.bodyMedium?.color,
                  ),
                ),
                selected: isSelected,
                selectedColor: track.accentColor,
                backgroundColor: theme.cardColor.withValues(alpha: 0.85),
                side: BorderSide(
                  color: isSelected
                      ? track.accentColor
                      : theme.dividerColor,
                ),
                onSelected: (_) => widget.onSelectTrack(track.id),
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        // Hero Progress Card (solid surface inside scrollable list per Liquid Glass rules)
        GlassContainer.card(
          surfaceStyle: GlassSurfaceStyle.solid,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        widget.activeTrack.level,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      CupertinoIcons.flame_fill,
                      color: const Color(0xFFF59E0B),
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${widget.streak} يوم التزام',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.activeTrack.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.activeTrack.tagline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: accent.withValues(alpha: 0.16),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'أنجزت $doneCount من ${allLessons.length} دروس (${(progress * 100).round()}%)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      widget.examMode ? 'وضع الامتحانات: 20 د/يوم' : 'الهدف: 2–3 س/يوم',
                      style: TextStyle(
                        fontSize: 12,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Modules & Lessons
        for (final module in widget.activeTrack.modules) ...[
          Padding(
            padding: const EdgeInsets.only(right: 4, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  module.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  module.subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.textTheme.bodySmall?.color
                        ?.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          GlassGroupedSection(
            surfaceStyle: GlassSurfaceStyle.solid,
            children: [
              for (final lesson in module.lessons)
                _buildLessonTile(context, lesson, accent),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _categoryChip(String key, String label, Color accent) {
    final selected = _selectedCategory == key;
    return FilterChip(
      label: Text(label),
      selected: selected,
      selectedColor: accent.withValues(alpha: 0.2),
      checkmarkColor: accent,
      onSelected: (_) => setState(() => _selectedCategory = key),
    );
  }

  Widget _buildLessonTile(
    BuildContext context,
    TrackLesson lesson,
    Color accent,
  ) {
    final isDone = widget.completedLessons.contains(lesson.id);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => widget.onToggleLesson(lesson.id),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.only(top: 2, left: 10),
                  child: Icon(
                    isDone
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.circle,
                    color: isDone ? accent : theme.disabledColor,
                    size: 24,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        decoration:
                            isDone ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lesson.summary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.4,
                        color: theme.textTheme.bodySmall?.color
                            ?.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.dividerColor.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  lesson.duration,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => _launchExternal(lesson.videoUrl),
                icon: const Icon(CupertinoIcons.play_fill, size: 14),
                label: const Text('فيديو الشرح', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _launchExternal(lesson.practiceUrl),
                icon: const Icon(CupertinoIcons.chevron_left_slash_chevron_right,
                    size: 14),
                label: const Text('تطبيق / شيت', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => widget.onAskAiAboutLesson(lesson),
                icon: const Icon(CupertinoIcons.sparkles, size: 14),
                label: const Text('اسأل الـ AI', style: TextStyle(fontSize: 12)),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
