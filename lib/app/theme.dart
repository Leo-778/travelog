/// 旅账设计 token 体系（方向契约 v2 · 数据主线）。
///
/// - 唯一强调色：落日橙（浅 #E8590C / 按钮 #C2410C，深 #F97316）
/// - 无器物隐喻：界面 = 时间主线 + 等宽数字 + 间距
/// - 所有页面通过 [AppColors] 取色，禁止硬编码 Colors.white/grey
library;

import 'package:flutter/material.dart';

/// 设计 token（浅/深两套），通过 ThemeExtension 注入主题。
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.paper,
    required this.surface,
    required this.surface2,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.line,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
  });

  /// 页面底色（冷白纸 / 炭黑夜航）
  final Color paper;

  /// 面板/输入承载面
  final Color surface;

  /// 次级面板/按键底
  final Color surface2;

  /// 主文字
  final Color ink;

  /// 次级文字
  final Color ink2;

  /// 三级文字（AA ≥ 4.5:1）
  final Color ink3;

  /// 发丝分隔线
  final Color line;

  /// 强调色：标记/选中/状态（橙点、今天、新账高亮）
  final Color accent;

  /// 强强调色：主按钮底（保证白字 AA）
  final Color accentStrong;

  /// 强调淡底（新账高亮等）
  final Color accentSoft;

  static const light = AppColors(
    paper: Color(0xFFFAFAF9),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF1F2F4),
    ink: Color(0xFF17181A),
    ink2: Color(0xFF4B4F55),
    ink3: Color(0xFF6B7280),
    line: Color(0xFFE4E6E8),
    accent: Color(0xFFE8590C),
    accentStrong: Color(0xFFC2410C),
    accentSoft: Color(0xFFFBF0E8),
  );

  static const dark = AppColors(
    paper: Color(0xFF0E1114),
    surface: Color(0xFF161A1F),
    surface2: Color(0xFF1D232B),
    ink: Color(0xFFE8EAED),
    ink2: Color(0xFFB0B6BD),
    ink3: Color(0xFF9AA0A6),
    line: Color(0xFF262D36),
    accent: Color(0xFFF97316),
    accentStrong: Color(0xFFF97316),
    accentSoft: Color(0xFF2A1A10),
  );

  @override
  AppColors copyWith({
    Color? paper,
    Color? surface,
    Color? surface2,
    Color? ink,
    Color? ink2,
    Color? ink3,
    Color? line,
    Color? accent,
    Color? accentStrong,
    Color? accentSoft,
  }) {
    return AppColors(
      paper: paper ?? this.paper,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      ink: ink ?? this.ink,
      ink2: ink2 ?? this.ink2,
      ink3: ink3 ?? this.ink3,
      line: line ?? this.line,
      accent: accent ?? this.accent,
      accentStrong: accentStrong ?? this.accentStrong,
      accentSoft: accentSoft ?? this.accentSoft,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      paper: Color.lerp(paper, other.paper, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      ink2: Color.lerp(ink2, other.ink2, t)!,
      ink3: Color.lerp(ink3, other.ink3, t)!,
      line: Color.lerp(line, other.line, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentStrong: Color.lerp(accentStrong, other.accentStrong, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
    );
  }
}

/// 便捷取 token。
AppColors appColors(BuildContext context) =>
    Theme.of(context).extension<AppColors>()!;

/// 金额等读数统一等宽 tabular 数字（数字静止、对齐、可信）。
extension TabularText on TextStyle {
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// 解析 '#RRGGBB' 分类色；非法值回退中性色。
Color colorFromHex(String hex, {Color fallback = const Color(0xFF64748B)}) {
  var s = hex.replaceFirst('#', '');
  if (s.isEmpty) return fallback;
  if (s.length == 6) s = 'FF$s';
  final value = int.tryParse(s, radix: 16);
  return value == null ? fallback : Color(value);
}

/// 数据色治理：把用户自定义的饱和色向中性灰融合，避免图表像糖豆。
/// 保持色相可辨识，但压住饱和度，与品牌单强调色共存。
Color mutedCategory(Color c) =>
    Color.lerp(c, const Color(0xFF9AA0A6), 0.30)!;

ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final a = dark ? AppColors.dark : AppColors.light;

  final scheme = ColorScheme.fromSeed(
    seedColor: a.accent,
    brightness: brightness,
  ).copyWith(
    primary: a.accentStrong,
    onPrimary: Colors.white,
    secondary: a.accent,
    onSecondary: Colors.white,
    surface: a.paper,
    onSurface: a.ink,
    onSurfaceVariant: a.ink2,
    outline: a.line,
    outlineVariant: a.line,
    surfaceContainerHighest: a.surface2,
    primaryContainer: a.accentSoft,
    onPrimaryContainer: a.accent,
    error: dark ? const Color(0xFFFF8A80) : const Color(0xFFC62828),
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
  );

  return base.copyWith(
    scaffoldBackgroundColor: a.paper,
    extensions: [a],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: a.ink,
      ),
      iconTheme: IconThemeData(color: a.ink),
    ),
    dividerTheme: DividerThemeData(color: a.line, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: a.accentStrong,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: a.accentStrong,
      foregroundColor: Colors.white,
      elevation: 3,
      focusElevation: 3,
      hoverElevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: a.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: TextStyle(fontSize: 14, color: a.ink3),
      hintStyle: TextStyle(fontSize: 14, color: a.ink3),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: a.accent, width: 1.4),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: a.surface,
      selectedColor: a.accentSoft,
      side: BorderSide(color: a.line),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: a.ink2,
      ),
      secondaryLabelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: a.accent,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    tabBarTheme: TabBarThemeData(
      indicatorColor: a.accent,
      indicatorSize: TabBarIndicatorSize.label,
      labelColor: a.ink,
      unselectedLabelColor: a.ink3,
      labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      unselectedLabelStyle:
          const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      dividerColor: Colors.transparent,
      overlayColor: WidgetStatePropertyAll(Colors.transparent),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: a.surface2,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: a.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: a.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: a.line,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF2A3038) : const Color(0xFF1F2328),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: a.ink3,
      textColor: a.ink,
    ),
  );
}
