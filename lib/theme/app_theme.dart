import 'package:flutter/material.dart';

class AppTheme {
  static const Color darkCanvas = Color(0xFF0B0E14);
  static const Color darkCard = Color(0xFF151A23);
  static const Color darkBorder = Color(0xFF242C3B);

  static const Color lightCanvas = Color(0xFFF6F7F9);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E6EE);

  static ThemeData buildTheme({
    required Brightness brightness,
    required Color accent,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      primary: accent,
      surface: isDark ? darkCard : lightCard,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: 'Roboto',
      cardColor: isDark ? darkCard : lightCard,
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
  final bool isDark;

  const AmbientTrackBackdrop({
    super.key,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final base = isDark ? AppTheme.darkCanvas : AppTheme.lightCanvas;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.7, -0.85),
          radius: 1.35,
          colors: [
            accent.withValues(alpha: isDark ? 0.22 : 0.14),
            base,
          ],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.transparent,
              accent.withValues(alpha: isDark ? 0.08 : 0.05),
              base,
            ],
          ),
        ),
      ),
    );
  }
}
