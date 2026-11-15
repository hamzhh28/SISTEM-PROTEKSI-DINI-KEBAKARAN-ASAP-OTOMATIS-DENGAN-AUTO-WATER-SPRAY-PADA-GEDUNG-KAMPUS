import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens traced from the supplied high-fidelity Figma export.
abstract final class AppColors {
  static const background = Color(0xFFF4F6FA);
  static const white = Color(0xFFFFFFFF);
  static const navy = Color(0xFF101B30);
  static const ink = Color(0xFF111827);
  static const secondary = Color(0xFF475569);
  static const muted = Color(0xFF94A3B8);
  static const border = Color(0xFFE2E8F0);
  static const blue = Color(0xFF2563EB);
  static const bluePale = Color(0xFFE8F0FF);
  static const blueDark = Color(0xFF1D4ED8);
  static const safe = Color(0xFF16A34A);
  static const safeDark = Color(0xFF166534);
  static const safePale = Color(0xFFDCFCE7);
  static const warning = Color(0xFFF59E0B);
  static const warningDark = Color(0xFF92400E);
  static const warningPale = Color(0xFFFEF3C7);
  static const danger = Color(0xFFDC2626);
  static const dangerDark = Color(0xFF991B1B);
  static const dangerPale = Color(0xFFFEE2E2);
  static const offline = Color(0xFF64748B);
  static const offlinePale = Color(0xFFE2E8F0);
}

ThemeData appTheme() {
  final base = ThemeData(useMaterial3: true, scaffoldBackgroundColor: AppColors.background);
  return base.copyWith(
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue, surface: AppColors.white),
    textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: const AppBarTheme(backgroundColor: AppColors.background, foregroundColor: AppColors.ink, elevation: 0, scrolledUnderElevation: 0),
    dividerColor: AppColors.border,
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.blue, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.danger)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.danger)),
    ),
  );
}

const pagePadding = EdgeInsets.symmetric(horizontal: 16);
const cardRadius = 16.0;

TextStyle txt(double size, {FontWeight weight = FontWeight.w400, Color color = AppColors.ink, double? height}) =>
    GoogleFonts.poppins(fontSize: size, fontWeight: weight, color: color, height: height);
