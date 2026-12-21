import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/lesson_pdf_service.dart';
import '../theme/app_theme.dart';

/// Dedicated in-app Lesson PDF Viewer & Exporter:
/// - Renders the lesson as a crisp iOS 27 Liquid Glass A4 study sheet immediately (0ms offline)
/// - Includes a live "PDF حقيقي" tab using `PdfPreview` and one-tap Save / Share `.pdf`
class LessonPdfScreen extends StatefulWidget {
  final LearningTrack track;
  final TrackModule module;
  final TrackLesson lesson;
  final bool isDark;
  final VoidCallback? onAskAi;

  const LessonPdfScreen({
    super.key,
    required this.track,
    required this.module,
    required this.lesson,
    required this.isDark,
    this.onAskAi,
  });

  @override
  State<LessonPdfScreen> createState() => _LessonPdfScreenState();
}

class _LessonPdfScreenState extends State<LessonPdfScreen> {
  // 0 = عارض الدرس التفاعلي (سريع + نسخ الكود), 1 = معاينة ملف PDF الحقيقي
  int _tab = 0;
  bool _exporting = false;

  Future<void> _shareRealPdf() async {
    if (_exporting) return;
    Haptics.medium();
    setState(() => _exporting = true);
    try {
      final bytes = await LessonPdfService.buildLessonPdf(
        track: widget.track,
        module: widget.module,
        lesson: widget.lesson,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'masar_code_${widget.lesson.id}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير الـ PDF حالياً: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.track.accentColor;
    final fg = widget.isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted =
        widget.isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AmbientTrackBackdrop(
            accent: accent,
            secondary: widget.track.secondaryColor,
            isDark: widget.isDark,
          ),
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          Haptics.tap();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: widget.isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.white.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            CupertinoIcons.chevron_forward,
                            size: 18,
                            color: fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bidiSafe('ملخص الدرس PDF'),
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ),
                            ),
                            Text(
                              bidiSafe(widget.lesson.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _exporting ? null : _shareRealPdf,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [accent, const Color(0xFF0284C7)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_exporting)
                                const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              else
                                const Icon(CupertinoIcons.share,
                                    size: 14, color: Colors.white),
                              const SizedBox(width: 5),
                              const Text(
                                'حفظ PDF',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Switcher: Interactive Sheet vs Native PDF Preview
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                  child: GlassSurface(
                    padding: const EdgeInsets.all(4),
                    borderRadius: 16,
                    child: Row(
                      children: [
                        Expanded(
                          child: _TabPill(
                            label: 'ورقة الدرس التفاعلية',
                            selected: _tab == 0,
                            accent: accent,
                            isDark: widget.isDark,
                            onTap: () => setState(() => _tab = 0),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: _TabPill(
                            label: 'معاينة ملف PDF الحقيقي',
                            selected: _tab == 1,
                            accent: accent,
                            isDark: widget.isDark,
                            onTap: () => setState(() => _tab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: _tab == 0
                      ? _buildInteractiveSheet(accent, fg, muted)
                      : PdfPreview(
                          build: (_) => LessonPdfService.buildLessonPdf(
                            track: widget.track,
                            module: widget.module,
                            lesson: widget.lesson,
                          ),
                          canChangeOrientation: false,
                          canChangePageFormat: false,
                          canDebug: false,
                          pdfFileName: 'masar_code_${widget.lesson.id}.pdf',
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveSheet(Color accent, Color fg, Color muted) {
    return ListView(
      physics: AppTheme.smoothPhysics,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 32),
      children: [
        // A4 Header Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [accent, const Color(0xFF0284C7)],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bidiSafe('${widget.track.name} • ${widget.module.title}'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                bidiSafe(widget.lesson.title),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(CupertinoIcons.clock_fill,
                      size: 13, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    bidiSafe(widget.lesson.duration),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        GlassSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ملخص الدرس',
                style: TextStyle(
                  color: accent,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                bidiSafe(widget.lesson.summary),
                style: TextStyle(fontSize: 13.5, color: fg, height: 1.6),
              ),
            ],
          ),
        ),

        if (widget.lesson.keyPoints.isNotEmpty) ...[
          const SizedBox(height: 14),
          GlassSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'النقاط الذهبية للدرس',
                  style: TextStyle(
                    color: accent,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < widget.lesson.keyPoints.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            bidiSafe(widget.lesson.keyPoints[i]),
                            style: TextStyle(
                              fontSize: 13,
                              color: fg,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],

        if (widget.lesson.codePreview.trim().isNotEmpty) ...[
          const SizedBox(height: 14),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF1E293B)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    color: const Color(0xFF1E293B),
                    child: Row(
                      children: [
                        const CircleAvatar(
                            radius: 4.5, backgroundColor: Color(0xFFEF4444)),
                        const SizedBox(width: 6),
                        const CircleAvatar(
                            radius: 4.5, backgroundColor: Color(0xFFF59E0B)),
                        const SizedBox(width: 6),
                        const CircleAvatar(
                            radius: 4.5, backgroundColor: Color(0xFF10B981)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'lesson_code.cpp',
                            style: AppTheme.codeStyle(
                              fontSize: 11,
                              color: const Color(0xFFCBD5E1),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Haptics.light();
                            Clipboard.setData(ClipboardData(
                                text: widget.lesson.codePreview.trim()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تم نسخ كود الدرس'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          child: const Text(
                            'نسخ',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(14),
                    child: SelectableText(
                      widget.lesson.codePreview.trim(),
                      style: AppTheme.codeStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        if (widget.onAskAi != null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onAskAi!();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(CupertinoIcons.sparkles, size: 18),
              label: const Text(
                'اشرح هذا الدرس الآن مع المدرس الذكي AI',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  const _TabPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected
                ? Colors.white
                : (isDark ? Colors.white70 : const Color(0xFF334155)),
          ),
        ),
      ),
    );
  }
}
