import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/track_models.dart';

/// Generates real, styled Arabic RTL PDF files for every individual lesson inside Masar Code,
/// and also loads the bundled comprehensive ECPC 2027 PDF guide for sharing/printing.
class LessonPdfService {
  static Future<Uint8List> loadComprehensiveGuideBytes() async {
    final data =
        await rootBundle.load('assets/guides/Masar_Code_ECPC_2027_Guide.pdf');
    return data.buffer.asUint8List();
  }

  static Future<Uint8List> buildLessonPdf({
    required LearningTrack track,
    required TrackModule module,
    required TrackLesson lesson,
  }) async {
    final fontRegular = await PdfGoogleFonts.cairoRegular();
    final fontBold = await PdfGoogleFonts.cairoBold();
    final fontMono = await PdfGoogleFonts.jetBrainsMonoRegular();

    final pdf = pw.Document(
      title: lesson.title,
      author: 'Eng. Zeyad Saber - Masar Code',
    );

    final primary = PdfColor.fromHex('#059669');
    final cyan = PdfColor.fromHex('#0284C7');
    final darkBg = PdfColor.fromHex('#0F172A');
    final surface = PdfColor.fromHex('#F4F8FB');
    final border = PdfColor.fromHex('#D5E5E1');
    final muted = PdfColor.fromHex('#475569');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: fontRegular,
          bold: fontBold,
        ),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: border, width: 0.8)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'صفحة ${context.pageNumber} من ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 9, color: muted),
              ),
              pw.Directionality(
                textDirection: pw.TextDirection.ltr,
                child: pw.Text(
                  'Masar Code • Cintra • By Eng. Zeyad Saber',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColor.fromHex('#94A3B8'),
                  ),
                ),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Header Banner
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              gradient: pw.LinearGradient(
                colors: [primary, cyan],
              ),
              borderRadius: pw.BorderRadius.circular(14),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '${track.name}  •  ${module.title}',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  lesson.title,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'المدة التقديرية: ${lesson.duration}  •  مستوى المسار: ${track.level}',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // Summary Section
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: surface,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: border),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'ملخص الدرس',
                  style: pw.TextStyle(
                    color: primary,
                    fontSize: 13.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  lesson.summary,
                  style: const pw.TextStyle(fontSize: 11.5, lineSpacing: 4),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 14),

          // Key Points
          if (lesson.keyPoints.isNotEmpty) ...[
            pw.Text(
              'أهم النقاط والمفاهيم الأساسية',
              style: pw.TextStyle(
                color: cyan,
                fontSize: 13.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            for (int i = 0; i < lesson.keyPoints.length; i++)
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 7),
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: border),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 22,
                      height: 22,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        color: primary,
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Text(
                        '${i + 1}',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Expanded(
                      child: pw.Text(
                        lesson.keyPoints[i],
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            pw.SizedBox(height: 12),
          ],

          // VS Code Dark Window for Code Preview
          if (lesson.codePreview.trim().isNotEmpty) ...[
            pw.Text(
              'الكود العملي التطبيقي',
              style: pw.TextStyle(
                color: primary,
                fontSize: 13.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Directionality(
              textDirection: pw.TextDirection.ltr,
              child: pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: darkBg,
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Text(
                  lesson.codePreview.trim(),
                  style: pw.TextStyle(
                    font: fontMono,
                    color: PdfColor.fromHex('#E2E8F0'),
                    fontSize: 9.5,
                    lineSpacing: 3,
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 14),
          ],

          // Practice Note
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FFFBEB'),
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: PdfColor.fromHex('#FDE68A')),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'خطوتك العملية بعد قراءة هذا الملخص',
                  style: pw.TextStyle(
                    color: PdfColor.fromHex('#B45309'),
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'طبّق الكود بيدك ثم افتح المدرس الذكي داخل مسار كود واطلب منه مسألة تطبيقية على "${lesson.title}" للتأكد من إتقانك للدرس 100%.',
                  style: const pw.TextStyle(fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }
}
