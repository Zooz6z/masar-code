import 'package:flutter/material.dart';

class AppTheme {
  static const Color darkCanvas = Color(0xFF070A0F);
  static const Color darkSurface = Color(0xFF121721);
  static const Color darkSurfaceElevated = Color(0xFF18202E);
  static const Color darkBorder = Color(0xFF232D3F);

  static const Color lightCanvas = Color(0xFFF3F5F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE1E6EF);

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
            bodyColor: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
            displayColor: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
          ),
    );
  }
}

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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      color: base,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -120,
            right: -80,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 520),
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: isDark ? 0.28 : 0.18),
                    accent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -90,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 520),
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    secondary.withValues(alpha: isDark ? 0.20 : 0.12),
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
        ? AppTheme.darkSurface.withValues(alpha: 0.90)
        : AppTheme.lightSurface.withValues(alpha: 0.95);
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06));

    final box = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: box,
      ),
    );
  }
}
