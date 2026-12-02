import 'package:flutter/material.dart';

class RoboColors {
  static const Color bgCanvas = Color(0xFF181A20);
  static const Color bgSurface = Color(0xFF1F222A);
  static const Color bgElevated = Color(0xFF262A35);
  static const Color bgFocusCoral = Color(0xFF28191E);
  static const Color secondaryPill = Color(0xFF35383F);

  static const Color coral = Color(0xFFFF4D67);
  static const Color coralBright = Color(0xFFFF637A);
  static const Color coralSoft = Color(0x26FF4D67);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFC2C6D0);
  static const Color textMuted = Color(0xFF8E929B);

  static const Color borderSubtle = Color(0x14FFFFFF);
  static const Color emerald = Color(0xFF10B981);
  static const Color amber = Color(0xFFF59E0B);
  static const Color violet = Color(0xFFA855F7);
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: RoboColors.bgCanvas,
      primaryColor: RoboColors.coral,
      colorScheme: const ColorScheme.dark(
        primary: RoboColors.coral,
        secondary: RoboColors.coralBright,
        surface: RoboColors.bgSurface,
        error: RoboColors.coral,
      ),
      cardTheme: CardThemeData(
        color: RoboColors.bgSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: RoboColors.borderSubtle, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: RoboColors.bgCanvas,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: RoboColors.textPrimary,
        ),
        iconTheme: IconThemeData(color: RoboColors.textPrimary),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: RoboColors.bgElevated,
        contentTextStyle: const TextStyle(color: RoboColors.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Centers content proportionally on tablets (>= 600dp) while keeping
/// full-width native layout on phones (< 600dp).
class ResponsiveFrame extends StatelessWidget {
  final Widget child;
  final double tabletMaxWidth;

  const ResponsiveFrame({
    super.key,
    required this.child,
    this.tabletMaxWidth = 540,
  });

  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= 600;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return child;
        }
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tabletMaxWidth),
            child: child,
          ),
        );
      },
    );
  }
}
