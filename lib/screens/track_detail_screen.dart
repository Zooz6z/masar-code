import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../theme/app_theme.dart';
import 'native_video_player_screen.dart';
import 'lesson_pdf_screen.dart';
import 'pdf_guide_screen.dart';

class TrackDetailScreen extends StatefulWidget {
  final LearningTrack track;
  final bool isActiveTrack;
  final bool isDark;
  final Set<String> completedLessons;
  final List<TrackResource> customResources;
  final List<String> syncedTopics;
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
    this.syncedTopics = const [],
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

  void _openInAppVideo(String title, String url) {
    Haptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => NativeVideoPlayerScreen(
          title: title,
          urlOrQuery: url,
          accent: widget.track.accentColor,
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    Haptics.light();
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _handleToggle(String lessonId) {
    Haptics.medium();
    setState(() {
      if (_localCompleted.contains(lessonId)) {
        _localCompleted.remove(lessonId);
      } else {
        _localCompleted.add(lessonId);
      }
    });
    widget.onToggleLesson(lessonId);
  }

  void _handleSetActive() {
    Haptics.heavy();
    setState(() => _localIsActive = true);
    widget.onSetActive();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم تفعيل مسار "${widget.track.name}" كمسارك الرئيسي'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openLessonSheet(TrackLesson lesson) {
    Haptics.light();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.track.accentColor;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isDone = _localCompleted.contains(lesson.id);
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              minChildSize: 0.5,
              maxChildSize: 0.94,
              builder: (_, scrollCtrl) => ListView(
                controller: scrollCtrl,
                physics: AppTheme.smoothPhysics,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(999),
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
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          lesson.duration,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          _handleToggle(lesson.id);
                          setSheetState(() {});
                        },
                        icon: Icon(
                          isDone
                              ? CupertinoIcons.check_mark_circled_solid
                              : CupertinoIcons.circle,
                          color: isDone ? accent : null,
                          size: 18,
                        ),
                        label: Text(isDone ? 'مكتمل ✓' : 'تحديد كمكتمل'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lesson.title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    lesson.summary,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.65,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  if (lesson.keyPoints.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'النقاط الأساسية في الدرس',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    ...lesson.keyPoints.map(
                      (pt) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(CupertinoIcons.check_mark_circled,
                                size: 16, color: accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                pt,
                                style: const TextStyle(
                                    fontSize: 13.5, height: 1.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (lesson.codePreview.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'مثال كود عملي',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            Haptics.medium();
                            await Clipboard.setData(
                              ClipboardData(text: lesson.codePreview),
                            );
                            if (!ctx.mounted) return;
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('تم نسخ الكود'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          icon: const Icon(CupertinoIcons.doc_on_doc, size: 15),
                          label: const Text('نسخ الكود'),
                        ),
                      ],
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E1420),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SelectableText(
                            lesson.codePreview,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12.5,
                              height: 1.55,
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (lesson.videoUrl.isNotEmpty)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _openInAppVideo(lesson.title, lesson.videoUrl);
                          },
                          icon: const Icon(CupertinoIcons.play_fill, size: 15),
                          label: const Text('شاهد فيديو الشرح'),
                        ),
                      if (lesson.practiceUrl.isNotEmpty)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _openUrl(lesson.practiceUrl),
                          icon: const Icon(
                              CupertinoIcons.chevron_left_slash_chevron_right,
                              size: 15),
                          label: const Text('طبّق عملياً الآن'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          widget.onAskAiAboutLesson(lesson);
                        },
                        icon: const Icon(CupertinoIcons.sparkles, size: 15),
                        label: const Text('اشرحلي مع المدرب AI'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = track.accentColor;
    final allLessons = track.allLessons;
    final doneCount =
        allLessons.where((l) => _localCompleted.contains(l.id)).length;
    final progress = allLessons.isEmpty ? 0.0 : doneCount / allLessons.length;
    final combinedResources = [...widget.customResources, ...track.resources];

    return GlassScaffold(
      background: AmbientTrackBackdrop(
        accent: track.accentColor,
        secondary: track.secondaryColor,
        isDark: widget.isDark,
      ),
      statusBarStyle:
          widget.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        leading: GlassIconButton(
          onPressed: () {
            Haptics.light();
            Navigator.of(context).maybePop();
          },
          icon: const Icon(CupertinoIcons.chevron_right, size: 19),
        ),
        title: Text(
          track.shortName,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: [
          GlassIconButton(
            onPressed: _localIsActive ? () => Haptics.tap() : _handleSetActive,
            icon: Icon(
              _localIsActive
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.star,
              size: 18,
              color: _localIsActive ? accent : null,
            ),
          ),
        ],
      ),
      body: ListView(
        physics: AppTheme.smoothPhysics,
        padding: const EdgeInsets.fromLTRB(16, 118, 16, 44),
        children: [
          // Track Banner
          CleanCard(
            borderColor: accent.withValues(alpha: 0.45),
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
                          colors: [track.accentColor, track.secondaryColor],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(track.iconData, color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${track.level} • ${track.durationWeeks}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  track.tagline,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'أنجزت $doneCount من ${allLessons.length} درس',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.07),
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
                if (!_localIsActive) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _handleSetActive,
                      icon: const Icon(CupertinoIcons.bolt_fill, size: 16),
                      label: const Text(
                        'تعيين كمساري النشط',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      side: BorderSide(color: accent.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Haptics.light();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PdfGuideScreen(
                            accent: accent,
                            isDark: isDark,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(CupertinoIcons.doc_richtext, size: 17),
                    label: const Text(
                      'فتح دليل المسار الشامل (PDF)',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Section Switcher
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? AppTheme.darkSurface.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Row(
              children: [
                _SegTab(
                  label: 'الخطة (${allLessons.length})',
                  selected: _sectionIndex == 0,
                  accent: accent,
                  onTap: () {
                    Haptics.tap();
                    setState(() => _sectionIndex = 0);
                  },
                ),
                _SegTab(
                  label: 'الفيديوهات (${combinedResources.length})',
                  selected: _sectionIndex == 1,
                  accent: accent,
                  onTap: () {
                    Haptics.tap();
                    setState(() => _sectionIndex = 1);
                  },
                ),
                _SegTab(
                  label: 'عن المسار',
                  selected: _sectionIndex == 2,
                  accent: accent,
                  onTap: () {
                    Haptics.tap();
                    setState(() => _sectionIndex = 2);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_sectionIndex == 0) ...[
            ...track.modules.map((module) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [accent, const Color(0xFF0284C7)],
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  bidiSafe(module.title),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            module.subtitle,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...module.lessons.map((lesson) {
                      final done = _localCompleted.contains(lesson.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CleanCard(
                          onTap: () => _openLessonSheet(lesson),
                          borderColor:
                              done ? accent.withValues(alpha: 0.45) : null,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () => _handleToggle(lesson.id),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(
                                    done
                                        ? CupertinoIcons
                                            .check_mark_circled_solid
                                        : CupertinoIcons.circle,
                                    size: 24,
                                    color: done
                                        ? accent
                                        : (isDark
                                            ? Colors.white38
                                            : Colors.black26),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lesson.title,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        decoration: done
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      lesson.summary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.45,
                                        color: isDark
                                            ? Colors.white70
                                            : Colors.black54,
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
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                        const Spacer(),
                                        GestureDetector(
                                          onTap: () {
                                            Haptics.light();
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => LessonPdfScreen(
                                                  track: track,
                                                  module: module,
                                                  lesson: lesson,
                                                  isDark: isDark,
                                                  onAskAi: () {
                                                    Navigator.of(context).pop();
                                                    widget.onAskAiAboutLesson(
                                                        lesson);
                                                  },
                                                ),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: accent
                                                    .withValues(alpha: 0.35),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  CupertinoIcons.doc_text_fill,
                                                  size: 12,
                                                  color: accent,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'PDF',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: accent,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: () {
                                            Haptics.medium();
                                            Navigator.of(context).pop();
                                            widget.onAskAiAboutLesson(lesson);
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  accent,
                                                  const Color(0xFF0284C7),
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  CupertinoIcons.sparkles,
                                                  size: 12,
                                                  color: Colors.white,
                                                ),
                                                SizedBox(width: 4),
                                                Text(
                                                  'شرح AI',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          CupertinoIcons.chevron_left,
                                          size: 13,
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.black45,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            }),

            // Silently synced global roadmap topics (seamless, zero sync UI)
            if (widget.syncedTopics.isNotEmpty) ...[
              const SizedBox(height: 4),
              CleanCard(
                borderColor: accent.withValues(alpha: 0.30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(CupertinoIcons.map_fill, size: 17, color: accent),
                        const SizedBox(width: 8),
                        const Text(
                          'خريطة الموضوعات الشاملة للمسار',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.syncedTopics.map((topic) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: accent.withValues(
                                alpha: isDark ? 0.16 : 0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            topic,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.90)
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ] else if (_sectionIndex == 1) ...[
            ...combinedResources.map((res) {
              final isVideo = res.type == 'youtube';
              final isSheet = res.type == 'sheet';
              final badgeColor = isVideo
                  ? const Color(0xFFEF4444)
                  : (isSheet ? accent : const Color(0xFF3B82F6));
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CleanCard(
                  onTap: () => isVideo ? _openInAppVideo(res.title, res.url) : _openUrl(res.url),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          isVideo
                              ? CupertinoIcons.play_fill
                              : (isSheet
                                  ? CupertinoIcons.doc_text_fill
                                  : CupertinoIcons.globe),
                          color: badgeColor,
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
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              res.duration.isEmpty
                                  ? res.author
                                  : '${res.author} • ${res.duration}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        CupertinoIcons.arrow_up_left_square,
                        size: 18,
                        color: badgeColor,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ] else ...[
            CleanCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'نظرة شاملة على المسار',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    track.overview,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.65,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  if (track.outcomes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'ماذا ستتقن بعد إنهاء المسار؟',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    ...track.outcomes.map(
                      (o) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(CupertinoIcons.check_mark_circled_solid,
                                size: 17, color: accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                o,
                                style: const TextStyle(
                                    fontSize: 13.5, height: 1.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegTab extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _SegTab({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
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
      ),
    );
  }
}
