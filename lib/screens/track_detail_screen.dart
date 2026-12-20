import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../theme/app_theme.dart';

class TrackDetailScreen extends StatefulWidget {
  final LearningTrack track;
  final bool isActiveTrack;
  final bool isDark;
  final Set<String> completedLessons;
  final List<TrackResource> customResources;
  final VoidCallback onSetActive;
  final ValueChanged<String> onToggleLesson;
  final ValueChanged<TrackLesson> onAskAiAboutLesson;

  const TrackDetailScreen({
    super.key,
    required this.track,
    required this.isActiveTrack,
    required this.isDark,
    required this.completedLessons,
    required this.customResources,
    required this.onSetActive,
    required this.onToggleLesson,
    required this.onAskAiAboutLesson,
  });

  @override
  State<TrackDetailScreen> createState() => _TrackDetailScreenState();
}

class _TrackDetailScreenState extends State<TrackDetailScreen> {
  int _sectionIndex = 0; // 0: Roadmap, 1: Videos & Sheets, 2: About Track
  late Set<String> _localCompleted;
  late bool _localIsActive;

  @override
  void initState() {
    super.initState();
    _localCompleted = Set<String>.from(widget.completedLessons);
    _localIsActive = widget.isActiveTrack;
  }

  Future<void> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _toggle(String lessonId) {
    setState(() {
      if (_localCompleted.contains(lessonId)) {
        _localCompleted.remove(lessonId);
      } else {
        _localCompleted.add(lessonId);
      }
    });
    widget.onToggleLesson(lessonId);
  }

  void _openLessonSheet(TrackLesson lesson) {
    final accent = widget.track.accentColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDone = _localCompleted.contains(lesson.id);
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.85,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          lesson.duration,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        onPressed: () {
                          _toggle(lesson.id);
                          setSheetState(() {});
                        },
                        icon: Icon(
                          isDone
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.circle,
                          size: 16,
                          color: isDone ? accent : null,
                        ),
                        label: Text(isDone ? 'مكتمل ✓' : 'تحديد كمكتمل'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    lesson.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lesson.summary,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      color: Theme.of(ctx)
                          .textTheme
                          .bodyMedium
                          ?.color
                          ?.withValues(alpha: 0.85),
                    ),
                  ),
                  if (lesson.keyPoints.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'أهم النقاط التي ستتعلمها:',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    for (final pt in lesson.keyPoints)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 5, left: 8),
                              child: Icon(CupertinoIcons.checkmark_alt,
                                  size: 14, color: accent),
                            ),
                            Expanded(
                              child: Text(pt,
                                  style: const TextStyle(
                                      fontSize: 13.5, height: 1.45)),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (lesson.codePreview.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'مثال كود عملي:',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                                ClipboardData(text: lesson.codePreview));
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('تم نسخ الكود'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          icon: const Icon(CupertinoIcons.doc_on_doc, size: 14),
                          label: const Text('نسخ'),
                        ),
                      ],
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0E16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: accent.withValues(alpha: 0.35)),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: SelectableText(
                          lesson.codePreview,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            color: Color(0xFFE2E8F0),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _launch(lesson.videoUrl),
                          icon: const Icon(CupertinoIcons.play_fill, size: 16),
                          label: const Text('فيديو الشرح'),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _launch(lesson.practiceUrl),
                          icon: const Icon(
                              CupertinoIcons.chevron_left_slash_chevron_right,
                              size: 16),
                          label: const Text('تطبيق / شيت'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.pop(context);
                        widget.onAskAiAboutLesson(lesson);
                      },
                      icon: const Icon(CupertinoIcons.sparkles, size: 16),
                      label: const Text('اشرحلي الدرس ده مع المدرب الذكي AI'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final accent = track.accentColor;
    final allLessons = track.allLessons;
    final doneCount =
        allLessons.where((l) => _localCompleted.contains(l.id)).length;
    final progress = allLessons.isEmpty ? 0.0 : doneCount / allLessons.length;
    final allResources = [...widget.customResources, ...track.resources];

    return GlassScaffold(
      background: AmbientTrackBackdrop(
        accent: accent,
        secondary: track.secondaryColor,
        isDark: widget.isDark,
      ),
      statusBarStyle:
          widget.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        title: Text(
          track.name,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: [
          GlassIconButton(
            onPressed: () {
              widget.onSetActive();
              setState(() => _localIsActive = true);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('تم تعيين ${track.name} كمسارك النشط'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            icon: Icon(
              _localIsActive
                  ? CupertinoIcons.bookmark_fill
                  : CupertinoIcons.bookmark,
              size: 18,
              color: _localIsActive ? accent : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 112, 16, 42),
        children: [
          // Track Hero Header Card
          CleanCard(
            borderColor: accent.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accent, track.secondaryColor],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(track.iconData, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${track.level} • ${track.durationWeeks}',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  track.tagline,
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statPill(CupertinoIcons.book_fill, '${allLessons.length} درس', accent),
                    const SizedBox(width: 8),
                    _statPill(CupertinoIcons.play_rectangle_fill, '${allResources.length} مصدر', accent),
                    const SizedBox(width: 8),
                    _statPill(CupertinoIcons.chart_bar_fill, '${(progress * 100).round()}%', accent),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: accent.withValues(alpha: 0.16),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Inner Section Switcher
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('خريطة الدروس')),
              ButtonSegment(value: 1, label: Text('الفيديوهات')),
              ButtonSegment(value: 2, label: Text('عن المسار')),
            ],
            selected: {_sectionIndex},
            onSelectionChanged: (s) => setState(() => _sectionIndex = s.first),
          ),
          const SizedBox(height: 16),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            child: _sectionIndex == 0
                ? _buildRoadmapSection(track, accent)
                : _sectionIndex == 1
                    ? _buildResourcesSection(allResources, accent)
                    : _buildOverviewSection(track, accent),
          ),
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String label, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accent),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoadmapSection(LearningTrack track, Color accent) {
    return Column(
      key: const ValueKey('roadmap'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final module in track.modules) ...[
          Padding(
            padding: const EdgeInsets.only(right: 4, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  module.title,
                  style: const TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                Text(
                  module.subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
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
          for (final lesson in module.lessons) ...[
            Builder(
              builder: (context) {
                final isDone = _localCompleted.contains(lesson.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CleanCard(
                    padding: const EdgeInsets.all(14),
                    borderColor: isDone ? accent.withValues(alpha: 0.45) : null,
                    onTap: () => _openLessonSheet(lesson),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => _toggle(lesson.id),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2, left: 12),
                            child: Icon(
                              isDone
                                  ? CupertinoIcons.checkmark_circle_fill
                                  : CupertinoIcons.circle,
                              color: isDone
                                  ? accent
                                  : Theme.of(context).disabledColor,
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
                                  height: 1.35,
                                  decoration: isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                lesson.summary,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.color
                                      ?.withValues(alpha: 0.78),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(CupertinoIcons.clock,
                                      size: 13, color: accent),
                                  const SizedBox(width: 4),
                                  Text(
                                    lesson.duration,
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        color: accent,
                                        fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(width: 12),
                                  if (lesson.codePreview.isNotEmpty) ...[
                                    Icon(
                                        CupertinoIcons
                                            .chevron_left_slash_chevron_right,
                                        size: 13,
                                        color: accent),
                                    const SizedBox(width: 4),
                                    const Text('مثال كود + فيديو',
                                        style: TextStyle(fontSize: 11.5)),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Icon(CupertinoIcons.chevron_left, size: 16),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildResourcesSection(List<TrackResource> items, Color accent) {
    return Column(
      key: const ValueKey('resources'),
      children: [
        for (final res in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CleanCard(
              padding: const EdgeInsets.all(14),
              onTap: () => _launch(res.url),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      res.type == 'youtube'
                          ? CupertinoIcons.play_rectangle_fill
                          : res.type == 'sheet'
                              ? CupertinoIcons.doc_text_fill
                              : CupertinoIcons.book_fill,
                      color: accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          res.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${res.author}${res.duration.isNotEmpty ? ' • ${res.duration}' : ''}',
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
                  Icon(CupertinoIcons.arrow_up_left_square,
                      color: accent, size: 20),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOverviewSection(LearningTrack track, Color accent) {
    return Column(
      key: const ValueKey('overview'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CleanCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'نظرة شاملة على المسار',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                track.overview,
                style: const TextStyle(fontSize: 14, height: 1.6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CleanCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ماذا ستتقن بنهاية هذا المسار؟',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (final outcome in track.outcomes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3, left: 8),
                        child: Icon(CupertinoIcons.checkmark_seal_fill,
                            color: accent, size: 17),
                      ),
                      Expanded(
                        child: Text(
                          outcome,
                          style: const TextStyle(fontSize: 13.5, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
