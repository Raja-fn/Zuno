import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'zuno_colors.dart';

class ZunoTheme {
  static ThemeData get lightTheme {
    // Revert to Inter font - modern, clean, and highly readable
    final textTheme = GoogleFonts.interTextTheme(ThemeData.light().textTheme).copyWith(
      displayLarge: GoogleFonts.inter(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
      displayMedium: GoogleFonts.inter(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      displaySmall: GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      headlineLarge: GoogleFonts.inter(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      headlineMedium: GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      headlineSmall: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
      ),
      bodySmall: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    );

    return ThemeData.light().copyWith(
      scaffoldBackgroundColor: ZunoColors.background,
      textTheme: textTheme.apply(
        bodyColor: ZunoColors.textPrimary,
        displayColor: ZunoColors.textPrimary,
      ),
      colorScheme: const ColorScheme.light(
        primary: ZunoColors.primary,
        secondary: ZunoColors.secondary,
        surface: ZunoColors.surface,
        background: ZunoColors.background,
        error: Color(0xFFFF6B6B),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ZunoColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: ZunoColors.textPrimary),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: ZunoColors.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ZunoColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZunoColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZunoColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZunoColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.all(16),
        hintStyle: TextStyle(color: ZunoColors.textMuted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ZunoColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    // Keeping dark theme aligned (though app seems to be moving to light peach theme)
    // Using Pacifico here too for consistency if switched
    final textTheme = GoogleFonts.pacificoTextTheme(ThemeData.dark().textTheme).copyWith(
      displayLarge: GoogleFonts.pacifico(fontSize: 32, color: Colors.white),
      displayMedium: GoogleFonts.pacifico(fontSize: 28, color: Colors.white),
      displaySmall: GoogleFonts.pacifico(fontSize: 24, color: Colors.white),
      headlineLarge: GoogleFonts.pacifico(fontSize: 22, color: Colors.white),
      headlineMedium: GoogleFonts.pacifico(fontSize: 20, color: Colors.white),
      headlineSmall: GoogleFonts.pacifico(fontSize: 18, color: Colors.white),
      titleLarge: GoogleFonts.pacifico(fontSize: 16, color: Colors.white),
      titleMedium: GoogleFonts.pacifico(fontSize: 15, color: Colors.white),
      titleSmall: GoogleFonts.pacifico(fontSize: 14, color: Colors.white),
      bodyLarge: GoogleFonts.pacifico(fontSize: 16, color: Colors.white70),
      bodyMedium: GoogleFonts.pacifico(fontSize: 14, color: Colors.white70),
      bodySmall: GoogleFonts.pacifico(fontSize: 13, color: Colors.white60),
      labelLarge: GoogleFonts.pacifico(fontSize: 14, color: Colors.white),
      labelMedium: GoogleFonts.pacifico(fontSize: 12, color: Colors.white70),
      labelSmall: GoogleFonts.pacifico(fontSize: 11, color: Colors.white60),
    );

    return ThemeData.dark().copyWith(
      textTheme: textTheme,
      colorScheme: const ColorScheme.dark(
        primary: ZunoColors.primary,
        secondary: ZunoColors.secondary,
        background: ZunoColors.background,
        surface: ZunoColors.surface,
      ),
      appBarTheme: AppBarTheme(
        titleTextStyle: textTheme.titleLarge,
      ),
    );
  }
}
