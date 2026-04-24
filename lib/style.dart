import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF0D5FBF);
  static const Color background = Color(0xFFBFE2FF);
  static const Color panelLight = Color(0xFFE7F3FF);
  static const Color panelBlue = Color(0xFFA7D3F2);
  static const Color accentBlue = Color(0xFF4BA5FF);
  static const Color accentGreen = Color(0xFF25C96B);
  static const Color accentRed = Color(0xFFFF5B5B);
}

class AppImages {
  static const String backgroundPath = 'SpaceBG.jpg';
}

class AppTheme {
  static ThemeData themeData() {
    return ThemeData(
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: 'system-ui',
      fontFamilyFallback: const [
        'Segoe UI',
        'Roboto',
        'Helvetica Neue',
        'Helvetica',
        'Arial',
      ],
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
      ),
    );
  }
}

int opacityToAlpha(double opacity) =>
    (opacity.clamp(0.0, 1.0) * 255).round();
