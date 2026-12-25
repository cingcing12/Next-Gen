import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const Color background = Color(0xFFF8FAFC); // slate-50
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primary = Color(0xFF0F172A); // slate-900
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B); // slate-500
  static const Color textMuted = Color(0xFF94A3B8); // slate-400
  static const Color border = Color(0xFFE2E8F0); // slate-200
  static const Color surfaceAlt = Color(0xFFF1F5F9); // slate-100
  static const Color success = Color(0xFF059669); // emerald-600
  static const Color successBg = Color(0xFFECFDF5);
  static const Color danger = Color(0xFFE11D48); // rose-600
  static const Color dangerBg = Color(0xFFFFF1F2);
  static const Color warning = Color(0xFFD97706); // amber-600
  static const Color warningBg = Color(0xFFFFFBEB);
}

class AppTheme {
  static final TextTheme _baseText = GoogleFonts.spaceGroteskTextTheme().apply(
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );
  static final String? _fontFamily = GoogleFonts.spaceGrotesk().fontFamily;
  static final TextStyle _buttonTextStyle = GoogleFonts.spaceGrotesk(
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  static ThemeData get lightTheme => buildTheme(AppColors.primary);

  static ThemeData buildTheme(Color accentColor) {
    final onPrimary =
        accentColor.computeLuminance() > 0.55 ? AppColors.textPrimary : Colors.white;
    return ThemeData(
      useMaterial3: true,
      fontFamily: _fontFamily,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.light(
        primary: accentColor,
        surface: AppColors.surface,
        error: AppColors.danger,
        onPrimary: onPrimary,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: _baseText,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFF1F5F9)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accentColor, width: 1.4),
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          textStyle: _buttonTextStyle,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: _buttonTextStyle,
        ),
      ),
    );
  }
}

class BrandLogo extends StatelessWidget {
  final double titleSize;
  const BrandLogo({super.key, this.titleSize = 18});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'NEXT-GEN',
          style: GoogleFonts.montserrat(
            fontSize: titleSize,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
            letterSpacing: -0.4,
            height: 1.0,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'STREETWEAR',
          style: GoogleFonts.syncopate(
            fontSize: titleSize * 0.48,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
            letterSpacing: 2.2,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}
