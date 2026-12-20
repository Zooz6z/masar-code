import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/haptics_service.dart';
import '../theme/app_theme.dart';

/// Renders AI mentor responses as structured generative UI components:
/// - Syntax-styled dark Code Cards with language pill & copy button
/// - Tinted Hint / Tip Callout Cards
/// - Clear headings, numbered step badges, bullet lists, inline bold & inline code
class GenerativeAiView extends StatelessWidget {
  final String text;
  final Color accent;
  final bool isDark;

  const GenerativeAiView({
    super.key,
    required this.text,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final blocks = _parseBlocks(text);
    final textColor =
        isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final mutedColor = isDark ? Colors.white70 : Colors.black54;

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < blocks.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildBlock(blocks[i], textColor, mutedColor),
          ],
        ],
      ),
    );
  }

  Widget _buildBlock(_AiBlock block, Color textColor, Color mutedColor) {
    switch (block.type) {
      case _AiBlockType.code:
        return _GenerativeCodeCard(
          language: block.meta.isEmpty ? 'CODE' : block.meta.toUpperCase(),
          code: block.content,
          accent: accent,
        );
      case _AiBlockType.callout:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.35 : 0.25),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                CupertinoIcons.lightbulb_fill,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _InlineRichText(
                  text: block.content,
                  baseColor: textColor,
                  accent: accent,
                  isDark: isDark,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        );
      case _AiBlockType.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            bidiSafe(block.content),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
              height: 1.4,
            ),
          ),
        );
      case _AiBlockType.numbered:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                block.meta,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _InlineRichText(
                text: block.content,
                baseColor: textColor,
                accent: accent,
                isDark: isDark,
                fontSize: 13.8,
              ),
            ),
          ],
        );
      case _AiBlockType.bullet:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _InlineRichText(
                text: block.content,
                baseColor: textColor,
                accent: accent,
                isDark: isDark,
                fontSize: 13.8,
              ),
            ),
          ],
        );
      case _AiBlockType.paragraph:
        return _InlineRichText(
          text: block.content,
          baseColor: textColor,
          accent: accent,
          isDark: isDark,
          fontSize: 14,
        );
    }
  }

  List<_AiBlock> _parseBlocks(String raw) {
    final blocks = <_AiBlock>[];
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    int i = 0;

    while (i < lines.length) {
      final trimmed = lines[i].trim();
      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // Fenced code block
      if (trimmed.startsWith('```')) {
        final lang = trimmed.substring(3).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        blocks.add(
          _AiBlock(
            type: _AiBlockType.code,
            content: codeLines.join('\n').trimRight(),
            meta: lang,
          ),
        );
        continue;
      }

      // Callout / Hint
      if (trimmed.startsWith('>') ||
          trimmed.startsWith('💡') ||
          trimmed.startsWith('تلميح:') ||
          trimmed.startsWith('ملاحظة:')) {
        final clean = trimmed
            .replaceFirst(RegExp(r'^>\s*'), '')
            .replaceFirst(RegExp(r'^💡\s*'), '')
            .trim();
        blocks.add(_AiBlock(type: _AiBlockType.callout, content: clean));
        i++;
        continue;
      }

      // Heading
      final headingMatch = RegExp(r'^#{1,3}\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        blocks.add(
          _AiBlock(
            type: _AiBlockType.heading,
            content: headingMatch.group(1)!.replaceAll('**', '').trim(),
          ),
        );
        i++;
        continue;
      }

      // Numbered list
      final numMatch = RegExp(r'^(\d+)[\.\)]\s+(.+)$').firstMatch(trimmed);
      if (numMatch != null) {
        blocks.add(
          _AiBlock(
            type: _AiBlockType.numbered,
            meta: numMatch.group(1)!,
            content: numMatch.group(2)!.trim(),
          ),
        );
        i++;
        continue;
      }

      // Bullet list
      final bulletMatch = RegExp(r'^[\-\*•]\s+(.+)$').firstMatch(trimmed);
      if (bulletMatch != null) {
        blocks.add(
          _AiBlock(
            type: _AiBlockType.bullet,
            content: bulletMatch.group(1)!.trim(),
          ),
        );
        i++;
        continue;
      }

      // Paragraph (merge consecutive plain lines)
      final para = <String>[trimmed];
      i++;
      while (i < lines.length) {
        final next = lines[i].trim();
        if (next.isEmpty ||
            next.startsWith('```') ||
            next.startsWith('>') ||
            next.startsWith('💡') ||
            next.startsWith('#') ||
            RegExp(r'^(\d+)[\.\)]\s+').hasMatch(next) ||
            RegExp(r'^[\-\*•]\s+').hasMatch(next)) {
          break;
        }
        para.add(next);
        i++;
      }
      blocks.add(
        _AiBlock(type: _AiBlockType.paragraph, content: para.join('\n')),
      );
    }

    return blocks;
  }
}

enum _AiBlockType { paragraph, heading, bullet, numbered, callout, code }

class _AiBlock {
  final _AiBlockType type;
  final String content;
  final String meta;

  const _AiBlock({
    required this.type,
    required this.content,
    this.meta = '',
  });
}

class _GenerativeCodeCard extends StatefulWidget {
  final String language;
  final String code;
  final Color accent;

  const _GenerativeCodeCard({
    required this.language,
    required this.code,
    required this.accent,
  });

  @override
  State<_GenerativeCodeCard> createState() => _GenerativeCodeCardState();
}

class _GenerativeCodeCardState extends State<_GenerativeCodeCard> {
  bool _copied = false;

  Future<void> _copy() async {
    Haptics.medium();
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0E1420),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.accent.withValues(alpha: 0.30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(15)),
            ),
            child: Row(
              children: [
                const _WindowDot(Color(0xFFFF5F56)),
                const SizedBox(width: 5),
                const _WindowDot(Color(0xFFFFBD2E)),
                const SizedBox(width: 5),
                const _WindowDot(Color(0xFF27C93F)),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: widget.accent.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.language,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: widget.accent,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _copy,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _copied
                            ? CupertinoIcons.check_mark
                            : CupertinoIcons.doc_on_doc,
                        size: 13,
                        color: _copied
                            ? const Color(0xFF34D399)
                            : Colors.white70,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _copied ? 'تم النسخ' : 'نسخ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _copied
                              ? const Color(0xFF34D399)
                              : Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                widget.code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.2,
                  height: 1.55,
                  color: Color(0xFFE2E8F0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowDot extends StatelessWidget {
  final Color color;
  const _WindowDot(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _InlineRichText extends StatelessWidget {
  final String text;
  final Color baseColor;
  final Color accent;
  final bool isDark;
  final double fontSize;

  const _InlineRichText({
    required this.text,
    required this.baseColor,
    required this.accent,
    required this.isDark,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(r'(\*\*[^\*]+\*\*|`[^`]+`)');
    int lastEnd = 0;

    for (final match in tokenRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: bidiSafe(text.substring(lastEnd, match.start))));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: bidiSafe(token.substring(2, token.length - 2)),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        final code = token.substring(1, token.length - 1);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.20 : 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                code,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: fontSize - 1.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: bidiSafe(text.substring(lastEnd))));
    }

    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          height: 1.6,
          color: baseColor,
        ),
        children: spans,
      ),
    );
  }
}
