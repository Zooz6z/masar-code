import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Fixes Arabic RTL + English/Code BiDi rendering bugs:
/// Prevents flipped parentheses `)(`, flipped `++C`, and broken `Specialist+`
/// by wrapping Latin/code spans and parenthetical Latin expressions in Unicode
/// Left-to-Right Isolate (`\u2066` ... `\u2069`).
String bidiSafe(String input) {
  if (input.isEmpty) return input;
  const lri = '\u2066';
  const pdi = '\u2069';

  // 1. Isolate parenthetical groups containing Latin/numbers/symbols like (C++), (Codeforces API), (Div. 2)
  var out = input.replaceAllMapped(
    RegExp(r'\([A-Za-z0-9][A-Za-z0-9\s\+\#\.\-\/_&:]*\)'),
    (m) => '$lri${m.group(0)}$pdi',
  );

  // 2. Isolate standalone Latin/programming tokens like C++, C#, Specialist+, ECPC 2027, roadmap.sh, API
  out = out.replaceAllMapped(
    RegExp(
      r'(?<!\u2066)[A-Za-z][A-Za-z0-9\+\#\.\-_\/]*(?:\s+[A-Za-z0-9\+\#\.\-_\/]+)*(?!\u2069)',
    ),
    (m) {
      final token = m.group(0)!;
      return '$lri$token$pdi';
    },
  );

  return out;
}

class AppTheme {
  static const Color darkCanvas = Color(0xFF070A10);
  static const Color darkSurface = Color(0xFF121722);
  static const Color darkSurfaceElevated = Color(0xFF1A2232);
  static const Color darkBorder = Color(0xFF253044);

  static const Color lightCanvas = Color(0xFFEEF2F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFDCE3EE);

  static const ScrollPhysics smoothPhysics = BouncingScrollPhysics(
    parent: AlwaysScrollableScrollPhysics(),
  );

  static ThemeData buildTheme({
    required Brightness brightness,
    required Color accent,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      primary: accent,
      surface: isDark ? darkSurface : lightSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      cardColor: isDark ? darkSurface : lightSurface,
      dividerColor: isDark ? darkBorder : lightBorder,
      textTheme: ThemeData(brightness: brightness).textTheme.apply(
            bodyColor:
                isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
            displayColor:
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
          ),
    );
  }
}

/// Luminous pearl-frost ambient backdrop in Light Mode and obsidian depth in Dark Mode
/// tuned for iOS 27 Liquid Glass optical refraction at 120Hz.
class AmbientTrackBackdrop extends StatelessWidget {
  final Color accent;
  final Color secondary;
  final bool isDark;

  const AmbientTrackBackdrop({
    super.key,
    required this.accent,
    required this.secondary,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final base = isDark ? AppTheme.darkCanvas : AppTheme.lightCanvas;
    return RepaintBoundary(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: isDark
                ? [base, const Color(0xFF0B101A), base]
                : [
                    const Color(0xFFF5F8FD),
                    const Color(0xFFEAF0FA),
                    const Color(0xFFF1F5FC),
                  ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -110,
              right: -70,
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: isDark ? 0.26 : 0.22),
                      accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -120,
              left: -60,
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      secondary.withValues(alpha: isDark ? 0.20 : 0.16),
                      secondary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight 120Hz iOS Frosted Glass card with subtle specular rim.
class CleanCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  const CleanCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.11)
            : Colors.white.withValues(alpha: 0.95));

    final box = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: isDark
              ? [
                  AppTheme.darkSurfaceElevated.withValues(alpha: 0.86),
                  AppTheme.darkSurface.withValues(alpha: 0.92),
                ]
              : [
                  Colors.white.withValues(alpha: 0.94),
                  const Color(0xFFF8FAFE).withValues(alpha: 0.88),
                ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: 1.05),
      ),
      child: Padding(padding: padding, child: child),
    );

    final content = onTap == null
        ? box
        : Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(22),
              child: box,
            ),
          );

    return RepaintBoundary(child: content);
  }
}

/// Sleek iOS 27 Soft Pill Search Bar — replaces harsh Material Outlined borders.
class GlassSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hintText;
  final Color accent;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearchPressed;
  final VoidCallback? onClear;
  final bool showClear;

  const GlassSearchField({
    super.key,
    this.controller,
    required this.hintText,
    required this.accent,
    this.onChanged,
    this.onSubmitted,
    this.onSearchPressed,
    this.onClear,
    this.showClear = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : const Color(0xFFEFF3F9);
    final rim = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.06);

    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: rim, width: 1),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Icon(
            CupertinoIcons.search,
            size: 18,
            color: isDark ? Colors.white54 : Colors.black45,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  color: isDark ? Colors.white38 : Colors.black45,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          if (showClear && onClear != null)
            GestureDetector(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 18,
                  color: isDark ? Colors.white38 : Colors.black38,
                ),
              ),
            ),
          if (onSearchPressed != null)
            GestureDetector(
              onTap: onSearchPressed,
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'بحث',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
