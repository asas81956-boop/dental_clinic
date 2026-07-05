import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const primary = Color(0xFF0D9488); // Teal طبي مريح للعين
  static const primaryDark = Color(0xFF0F766E);
  static const background = Color(0xFFF8FAFC); // رمادي فاتح جداً هادئ للملفات
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF0F172A); // Slate داكن للنصوص الأساسية
  static const textSecondary = Color(0xFF475569); // نصوص ثانوية مريحة
  static const border = Color(0xFFE2E8F0); // حدود خفيفة ونظيفة
  static const error = Color(0xFFDC2626); // أحمر للذمم والتنبيهات والحساسية

  // ألوان الأقسام والتحليلات المعتمدة
  static const violet = Color(0xFF6366F1); // للمواعيد
  static const emerald = Color(0xFF10B981); // للمالية والأرباح المحصلة
  static const amber = Color(0xFFF59E0B);

  static Color? get scaffoldBg => null; // للتحليلات ولوحة العمل
}

class AppTheme {
  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
        error: AppColors.error,
        // ignore: deprecated_member_use
        background: AppColors.background,
      ),
      scaffoldBackgroundColor: AppColors.background,
    );

    // تطبيق خط القاهرة التفاعلي بشكل متناسق مع اللغة العربية
    final cairo = GoogleFonts.cairoTextTheme(base.textTheme);

    return base.copyWith(
      textTheme: cairo.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),

      // تنسيق شريط التطبيق العلوي
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: cairo.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
          fontSize: 18,
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
      ),

      // التنسيق الموحد للكروت والبطاقات في جميع الشاشات
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),

      // تنسيق حقول الإدخال الطبية والمالية
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // تنسيق الأزرار الممتلئة (Filled Buttons)
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 15, fontFamily: 'Cairo'),
        ),
      ),

      // تنسيق أزرار الـ ElevatedButton
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 14, fontFamily: 'Cairo'),
        ),
      ),

      // تنسيق القائمة السفلية للتنقل (Navigation Bar)
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        elevation: 1,
        indicatorColor: AppColors.primary.withValues(alpha: 0.1),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.primary : AppColors.textSecondary,
            fontFamily: 'Cairo',
          );
        }),
      ),
    );
  }
  
    static ThemeData dark() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0F172A),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6C5DD3),
        brightness: Brightness.dark,
      ),
      useMaterial3: true,
      fontFamily: 'Cairo', // أو الخط المستخدم عندك
      cardColor: const Color(0xFF1E293B),
      dividerColor: const Color(0xFF334155),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1E293B),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF334155),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
