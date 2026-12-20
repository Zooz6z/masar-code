import 'package:flutter/material.dart';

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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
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
/// so iOS 27 frosted glass refraction visibly pops behind floating chrome.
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
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: isDark
                ? [base, const Color(0xFF0B101A), base]
                : [
                    const Color(0xFFF4F7FC),
                    const Color(0xFFEAF0FA),
                    const Color(0xFFF2F5FB),
                  ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -110,
              right: -70,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 520),
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: isDark ? 0.28 : 0.24),
                      accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 220,
              left: -100,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 520),
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      (isDark ? secondary : const Color(0xFF38BDF8))
                          .withValues(alpha: isDark ? 0.14 : 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -130,
              left: -60,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 520),
                width: 360,
                height: 360,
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
      ),
    );
  }
}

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
    final bg = isDark
        ? AppTheme.darkSurface.withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.86);
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.92));

    final box = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.26)
                : const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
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
