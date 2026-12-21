import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Fixes Arabic RTL + English/Code BiDi rendering bugs:
/// Prevents flipped parentheses `)(`, flipped `++C`, and broken `Specialist+`
/// by wrapping Latin/code spans and parenthetical Latin expressions in Unicode
/// Left-to-Right Isolate (`\u2066` ... `\u2069`).
String bidiSafe(String input) {
  if (input.isEmpty) return input;
  const lri = '\u2066';
  const pdi = '\u2069';

  var out = input.replaceAllMapped(
    RegExp(r'\([A-Za-z0-9][A-Za-z0-9\s\+\#\.\-\/_&:]*\)'),
    (m) => '$lri${m.group(0)}$pdi',
  );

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

  static TextStyle codeStyle({
    double fontSize = 12.5,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      height: 1.5,
      color: color ?? const Color(0xFFE2E8F0),
      fontWeight: fontWeight,
    );
  }

  static ThemeData buildTheme({
    required Brightness brightness,
    required Color accent,
  }) {
    final isDark = brightness == Brightness.dark;
    final bodyColor =
        isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final displayColor =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      primary: accent,
      surface: isDark ? darkSurface : lightSurface,
    );

    final baseText = ThemeData(brightness: brightness).textTheme;
    final cairoText = GoogleFonts.cairoTextTheme(baseText).copyWith(
      headlineLarge: GoogleFonts.cairo(
        fontSize: 26,
        fontWeight: FontWeight.w900,
        height: 1.3,
        color: displayColor,
      ),
      headlineMedium: GoogleFonts.cairo(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        height: 1.35,
        color: displayColor,
      ),
      titleLarge: GoogleFonts.cairo(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        height: 1.35,
        color: displayColor,
      ),
      titleMedium: GoogleFonts.cairo(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: displayColor,
      ),
      bodyLarge: GoogleFonts.cairo(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.55,
        color: bodyColor,
      ),
      bodyMedium: GoogleFonts.cairo(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: bodyColor,
      ),
      labelLarge: GoogleFonts.cairo(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: bodyColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      cardColor: isDark ? darkSurface : lightSurface,
      dividerColor: isDark ? darkBorder : lightBorder,
      textTheme: cairoText,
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
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isDark
                    ? const [
                        Color(0xFF060910),
                        Color(0xFF0B1220),
                        Color(0xFF070B13),
                      ]
                    : const [
                        Color(0xFFF3F8FA),
                        Color(0xFFE9F2F7),
                        Color(0xFFF5F7FB),
                      ],
              ),
            ),
          ),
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
                    accent.withValues(alpha: isDark ? 0.28 : 0.22),
                    accent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -80,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    secondary.withValues(alpha: isDark ? 0.22 : 0.18),
                    secondary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sleek iOS 27 Liquid Glass search field pill used across Videos, Live Catalog,
/// and AI Model Picker for consistent, crisp visual polish.
class GlassSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hintText;
  final Color? accent;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final bool showClear;

  const GlassSearchField({
    super.key,
    this.controller,
    required this.hintText,
    this.accent,
    this.onSubmitted,
    this.onChanged,
    this.onClear,
    this.showClear = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final hint = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0xFFD2DCE8),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(CupertinoIcons.search, size: 18, color: hint),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: onSubmitted,
              onChanged: onChanged,
              style: TextStyle(
                color: fg,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(color: hint, fontSize: 13),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
              ),
            ),
          ),
          if (showClear && onClear != null)
            GestureDetector(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Icon(
                  CupertinoIcons.clear_circled_solid,
                  size: 18,
                  color: hint,
                ),
              ),
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// Reusable high-contrast Liquid Glass surface card with subtle specular rim.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? tint;

  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tint ??
            (isDark
                ? const Color(0xFF111827).withValues(alpha: 0.74)
                : Colors.white.withValues(alpha: 0.78)),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.13)
              : Colors.white.withValues(alpha: 0.92),
          width: 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}


/// Crisp iOS 27 Liquid Glass card used across TracksHub, TrackDetail, Settings, and Player queue.
class CleanCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double borderRadius;

  const CleanCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.onTap,
    this.borderRadius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF111827).withValues(alpha: 0.78)
            : Colors.white.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ??
              (isDark
                  ? Colors.white.withValues(alpha: 0.13)
                  : Colors.white.withValues(alpha: 0.94)),
          width: 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.055),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: box,
      ),
    );
  }
}
