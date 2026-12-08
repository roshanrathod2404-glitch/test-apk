import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Color tokens and Material dark theme matching src/index.css and App.tsx.
class AppColors {
  AppColors._();

  // Base & surface backgrounds
  static const Color bgOuter = Color(0xFF140F0E);
  static const Color bgDeep = Color(0xFF1A1413);
  static const Color bgHeader = Color(0xFF1E1716);
  static const Color bgInput = Color(0xFF1D1716);
  static const Color bgBase = Color(0xFF211B1A); // --bg-base
  static const Color cardDark = Color(0xFF261E1C);
  static const Color cardElevDark = Color(0xFF2D2321);
  static const Color cardSurface = Color(0xFF382A28); // --card-surface
  static const Color cardElevated = Color(0xFF60433D); // --card-elevated

  // Brand accents
  static const Color accentPrimary = Color(0xFF916B60); // --accent-primary
  static const Color accentLight = Color(0xFFC1A094); // --accent-light

  // Typography
  static const Color textBright = Color(0xFFF5ECE6);
  static const Color textPrimary = Color(0xFFE8D8CE); // --text-primary
  static const Color textMuted = Color(0xFFB8A39B); // --text-muted
  static const Color textSecondary = Color(0xFFA89086);
  static const Color textDim = Color(0xFF8C756F); // --text-dim

  // Borders & Semantic
  static const Color borderDark = Color(0xFF2C2220);
  static const Color borderWarm = Color(0xFF3A2D2B);
  static const Color borderHighlight = Color(0xFF3D2E2B);
  static const Color borderSubtle = Color.fromRGBO(193, 160, 148, 0.15);
  static const Color borderMedium = Color.fromRGBO(193, 160, 148, 0.28);

  static const Color danger = Color(0xFFD96B52);
  static const Color dangerLight = Color(0xFFE6A18E);
  static const Color success = Color(0xFF34D399);
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    final baseTextTheme = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData.dark().textTheme,
    ).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textBright,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bgBase,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentPrimary,
        onPrimary: AppColors.textBright,
        secondary: AppColors.accentLight,
        onSecondary: AppColors.bgDeep,
        surface: AppColors.cardSurface,
        onSurface: AppColors.textPrimary,
        error: AppColors.danger,
        onError: AppColors.textBright,
        outline: AppColors.cardElevated,
      ),
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bgHeader,
        foregroundColor: AppColors.textBright,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.textBright,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderWarm),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgInput,
        hintStyle: const TextStyle(color: AppColors.accentPrimary, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cardElevated),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cardElevated),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accentPrimary),
        ),
      ),
      dividerColor: AppColors.borderSubtle,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.bgBase,
        modalBackgroundColor: AppColors.bgBase,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}

/// Shimmer effect widget translating .shimmer-surface from src/index.css.
class ShimmerSurface extends StatefulWidget {
  final Widget child;
  final BorderRadius? borderRadius;

  const ShimmerSurface({
    super.key,
    required this.child,
    this.borderRadius,
  });

  @override
  State<ShimmerSurface> createState() => _ShimmerSurfaceState();
}

class _ShimmerSurfaceState extends State<ShimmerSurface>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(12);
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final dx = -1.0 + (_controller.value * 2.0);
                  return FractionalTranslation(
                    translation: Offset(dx, 0),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Color.fromRGBO(255, 255, 255, 0.08),
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
