/// 旅账设计 token 体系（方向契约 v3 · 旅行中心）。
///
/// - 照片承载旅行记忆，数据与操作保持克制
/// - 自托管 Noto Sans SC + 等宽数字，以清晰可读为先
/// - 所有页面通过 [AppColors] 取色，禁止硬编码 Colors.white/grey
library;

import 'package:flutter/material.dart';

import '../ui/foundation/travel_tokens.dart';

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

  /// 页面底色（白 / 炭黑）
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

  /// 强调色：标记/选中/状态（珊瑚红、今天、新账高亮）
  final Color accent;

  /// 强强调色：主按钮底（保证白字 AA）
  final Color accentStrong;

  /// 强调淡底（新账高亮等）
  final Color accentSoft;

  static const light = AppColors(
    paper: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF2F4F6),
    ink: Color(0xFF20252C),
    ink2: Color(0xFF525A65),
    ink3: Color(0xFF626973),
    line: Color(0xFFECEEF1),
    accent: Color(0xFFCD3040),
    accentStrong: Color(0xFFCD3040),
    accentSoft: Color(0xFFFFF0F1),
  );

  static const dark = AppColors(
    paper: Color(0xFF15181D),
    surface: Color(0xFF1C2026),
    surface2: Color(0xFF292E36),
    ink: Color(0xFFF2F3F5),
    ink2: Color(0xFFD4D7DD),
    ink3: Color(0xFFA9AEB8),
    line: Color(0xFF30353E),
    accent: Color(0xFFF87980),
    accentStrong: Color(0xFFF87980),
    accentSoft: Color(0xFF392429),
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
Color mutedCategory(Color c) => Color.lerp(c, const Color(0xFF8B949E), 0.30)!;

ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final a = dark ? AppColors.dark : AppColors.light;

  final scheme =
      ColorScheme.fromSeed(
        seedColor: a.accent,
        brightness: brightness,
      ).copyWith(
        primary: a.accentStrong,
        onPrimary: dark ? const Color(0xFF25191B) : Colors.white,
        secondary: a.accent,
        onSecondary: dark ? const Color(0xFF25191B) : Colors.white,
        surface: a.surface,
        onSurface: a.ink,
        onSurfaceVariant: a.ink2,
        outline: a.line,
        outlineVariant: a.line,
        surfaceContainerHighest: a.surface2,
        primaryContainer: a.accentSoft,
        onPrimaryContainer: a.accent,
        error: dark ? const Color(0xFFFF9A91) : const Color(0xFFB3261E),
      );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Travelog Sans',
    brightness: brightness,
    colorScheme: scheme,
  );

  // Noto Sans SC 的可变字体默认轴为细体，显式按角色给出字重，
  // 避免 CanvasKit 与原生字体匹配器对默认轴的解释不同。
  TextStyle? weighted(TextStyle? style) => style?.copyWith(
    fontVariations: [
      FontVariation('wght', (style.fontWeight?.value ?? 400).toDouble()),
    ],
  );

  final textTheme = base.textTheme.copyWith(
    displayLarge: base.textTheme.displayLarge?.copyWith(
      fontSize: 46,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.2,
      color: a.ink,
    ),
    headlineLarge: base.textTheme.headlineLarge?.copyWith(
      fontSize: 34,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.8,
      color: a.ink,
    ),
    headlineMedium: base.textTheme.headlineMedium?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      color: a.ink,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      color: a.ink,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: a.ink,
    ),
    titleSmall: base.textTheme.titleSmall?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: a.ink,
    ),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(
      fontSize: 16,
      height: 1.45,
      color: a.ink,
    ),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(
      fontSize: 14,
      height: 1.45,
      color: a.ink,
    ),
    bodySmall: base.textTheme.bodySmall?.copyWith(
      fontSize: 12,
      height: 1.4,
      color: a.ink3,
    ),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
    ),
    labelMedium: base.textTheme.labelMedium?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
    labelSmall: base.textTheme.labelSmall?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );

  return base.copyWith(
    scaffoldBackgroundColor: a.paper,
    textTheme: TextTheme(
      displayLarge: weighted(textTheme.displayLarge),
      displayMedium: weighted(textTheme.displayMedium),
      displaySmall: weighted(textTheme.displaySmall),
      headlineLarge: weighted(textTheme.headlineLarge),
      headlineMedium: weighted(textTheme.headlineMedium),
      headlineSmall: weighted(textTheme.headlineSmall),
      titleLarge: weighted(textTheme.titleLarge),
      titleMedium: weighted(textTheme.titleMedium),
      titleSmall: weighted(textTheme.titleSmall),
      bodyLarge: weighted(textTheme.bodyLarge),
      bodyMedium: weighted(textTheme.bodyMedium),
      bodySmall: weighted(textTheme.bodySmall),
      labelLarge: weighted(textTheme.labelLarge),
      labelMedium: weighted(textTheme.labelMedium),
      labelSmall: weighted(textTheme.labelSmall),
    ),
    extensions: [a],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: a.ink,
      ),
      iconTheme: IconThemeData(color: a.ink),
    ),
    dividerTheme: DividerThemeData(color: a.line, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: a.accentStrong,
        foregroundColor: dark ? const Color(0xFF25191B) : Colors.white,
        minimumSize: const Size(0, TravelTouch.minimum),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TravelRadii.tile),
        ),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: a.accentStrong,
      foregroundColor: dark ? const Color(0xFF25191B) : Colors.white,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TravelRadii.dock),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: a.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: TextStyle(fontSize: 14, color: a.ink3),
      hintStyle: TextStyle(fontSize: 14, color: a.ink3),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TravelRadii.tile),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TravelRadii.tile),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TravelRadii.tile),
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
      unselectedLabelStyle: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      dividerColor: Colors.transparent,
      overlayColor: WidgetStatePropertyAll(Colors.transparent),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: a.surface2,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TravelRadii.panel),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: a.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TravelRadii.panel),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: a.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: a.line,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(TravelRadii.panel),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF30353E) : const Color(0xFF302A25),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TravelRadii.tile),
      ),
    ),
    listTileTheme: ListTileThemeData(iconColor: a.ink3, textColor: a.ink),
  );
}
