// lib/utils/app_colors.dart

import 'package:flutter/material.dart';

/// ⚠️ ثوابت قديمة (Light Mode فقط) — تبقى كما هي دون أي تغيير حتى لا تنكسر
/// أي شاشة لم تُحوَّل بعد لنظام [SougaColors] الديناميكي أدناه.
/// الشاشات المُحوَّلة تستخدم `context.colors.xxx` بدلاً من `AppColors.xxx`.
class AppColors {
  // الأزرق السماوي (الوضع الفاتح) — المجموعة المعتمدة (لا تُغيَّر عشوائياً):
  //   بحري عميق #07518A · متوسط #087DB8 · سماوي أساسي #168BCB · مضيء #36A9E1
  //   فاتح #8ED7F5 · لامع #A5E3FC · نيلي بحري #063E70 · ذهبي #D6A32A / #E8B058 / #F3D58A
  static const Color primary = Color(0xFF168BCB);
  static const Color primaryDark = Color(0xFF07518A);
  static const Color primaryLight = Color(0xFF36A9E1);

  // الذهبي الثانوي (عنصر زخرفي محدود)
  static const Color accent = Color(0xFFD6A32A);
  static const Color accentDark = Color(0xFFB07F14);

  // الخلفية (لؤلؤي مائل للأزرق)
  static const Color background = Color(0xFFF1F7FB);
  static const Color surface = Color(0xFFFFFFFF);

  // النصوص
  static const Color textPrimary = Color(0xFF0A2540);
  static const Color textSecondary = Color(0xFF5A6F82);
  static const Color textHint = Color(0xFF9E9E9E);

  // الحالات
  static const Color success = Color(0xFF2E8B57);
  static const Color warning = Color(0xFFF5A623);
  static const Color error = Color(0xFFD32F2F);
  static const Color info = Color(0xFF1976D2);

  // الحدود
  static const Color border = Color(0xFFD3E5F1);
  static const Color divider = Color(0xFFE5EFF6);

  // تدرج قرمزي يتلاشى للأسفل
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryDark, primary,primaryLight],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // تدرج شفاف للهيدر
  static const LinearGradient headerFadeGradient = LinearGradient(
    colors: [primaryDark, primary, Color(0x00F1F7FB)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.70, 1.0],
  );
}

// ════════════════════════════════════════════════════════════════════════════
//  SougaColors — نظام الألوان الديناميكي (يدعم الوضع الفاتح والداكن)
// ════════════════════════════════════════════════════════════════════════════
//
//  الاستخدام في الشاشات المُحوَّلة:
//    Container(color: context.colors.background)
//    Text('..', style: TextStyle(color: context.colors.textPrimary))
//
//  ملاحظة: لا يمكن استخدام `const` مع context.colors.xxx (لأنها قيمة تُحسب
//  وقت التشغيل بحسب الثيم الحالي)، على عكس AppColors.xxx القديمة.
// ════════════════════════════════════════════════════════════════════════════

@immutable
class SougaColors extends ThemeExtension<SougaColors> {
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color accent;
  final Color accentDark;
  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;
  final Color border;
  final Color divider;

  const SougaColors({
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.accent,
    required this.accentDark,
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.border,
    required this.divider,
  });

  /// تدرّج أساسي يتلاشى للأسفل — بديل ديناميكي لـ AppColors.primaryGradient
  LinearGradient get primaryGradient => LinearGradient(
        colors: [primaryDark, primary,primaryLight],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  /// تدرّج شفاف للهيدر — بديل ديناميكي لـ AppColors.headerFadeGradient
  LinearGradient get headerFadeGradient => LinearGradient(
        colors: [primaryDark, primary, background.withValues(alpha: 0.0)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.70, 1.0],
      );

  // ── الوضع الفاتح — سماوي + نيلي بحري (نفس تكوين الداكن، شخصية لونية مختلفة) ──
  static const light = SougaColors(
    primary: Color(0xFF168BCB),
    primaryDark: Color(0xFF07518A),
    primaryLight: Color(0xFF36A9E1),
    accent: Color(0xFFD6A32A),
    accentDark: Color(0xFFB07F14),
    background: Color(0xFFF1F7FB),
    surface: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0A2540),
    textSecondary: Color(0xFF5A6F82),
    textHint: Color(0xFF91A3B3),
    success: Color(0xFF2E8B57),
    warning: Color(0xFFF5A623),
    error: Color(0xFFD32F2F),
    info: Color(0xFF087DB8),
    border: Color(0xFFD3E5F1),
    divider: Color(0xFFE5EFF6),
  );

  // ── الوضع الداكن — قرمزي ملكي + أسود (مطابق لتصميم الدخول) ───────────
  //   عنابي عميق #3C010E → #5D0119 → #790122 → #94012D → #A80235 → #BC023D
  static const dark = SougaColors(
    primary: Color(0xFFDA0F47),
    primaryDark: Color(0xFF790122),
    primaryLight: Color(0xFFFF4D73),
    accent: Color(0xFFD4AF37),
    accentDark: Color(0xFFB8860B),
    background: Color(0xFF0B050A),
    surface: Color(0xFF121014),
    textPrimary: Color(0xFFF5F2F3),
    textSecondary: Color(0xFFB9B2B5),
    textHint: Color(0xFF7A7377),
    success: Color(0xFF4CAF50),
    warning: Color(0xFFFFA726),
    error: Color(0xFFFF6B7A),
    info: Color(0xFF42A5F5),
    border: Color(0xFF2E2328),
    divider: Color(0xFF1F171B),
  );

  @override
  SougaColors copyWith({
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    Color? accent,
    Color? accentDark,
    Color? background,
    Color? surface,
    Color? textPrimary,
    Color? textSecondary,
    Color? textHint,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
    Color? border,
    Color? divider,
  }) {
    return SougaColors(
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryLight: primaryLight ?? this.primaryLight,
      accent: accent ?? this.accent,
      accentDark: accentDark ?? this.accentDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textHint: textHint ?? this.textHint,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
      border: border ?? this.border,
      divider: divider ?? this.divider,
    );
  }

  @override
  SougaColors lerp(ThemeExtension<SougaColors>? other, double t) {
    if (other is! SougaColors) return this;
    return SougaColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentDark: Color.lerp(accentDark, other.accentDark, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textHint: Color.lerp(textHint, other.textHint, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      info: Color.lerp(info, other.info, t)!,
      border: Color.lerp(border, other.border, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
    );
  }
}

/// وصول سريع: `context.colors.primary` بدل `Theme.of(context).extension<SougaColors>()!.primary`
extension SougaColorsX on BuildContext {
  SougaColors get colors =>
      Theme.of(this).extension<SougaColors>() ?? SougaColors.light;
}
