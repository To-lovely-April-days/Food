import 'package:flutter/material.dart';

/// 设计令牌 —— Tesla 极简：纯白、唯一电光蓝、零阴影边框、4px 圆角、字重 400/500。
class AppColors {
  static const accent = Color(0xFF3E6AE1); // 电光蓝（唯一强调色）
  static const carbon = Color(0xFF171A20); // 主文字
  static const graphite = Color(0xFF393C41); // 正文
  static const pewter = Color(0xFF5C5E62); // 次要文字
  static const silver = Color(0xFF8E8E8E); // 弱化
  static const ash = Color(0xFFF4F4F4); // 卡片/占位/未选
  static const cloud = Color(0xFFEEEEEE); // 分隔线/环轨道
  static const pale = Color(0xFFD0D1D2);
  static const white = Colors.white;
}

class AppRadius {
  static const r = 4.0;
  static const img = 12.0;
}

/// 字体仅用 w400 / w500，数字用 tabular figures。
class AppText {
  static TextStyle display(double size) =>
      TextStyle(fontSize: size, fontWeight: FontWeight.w500, color: AppColors.carbon, height: 1.2);
  static TextStyle body(double size, {Color color = AppColors.graphite, FontWeight w = FontWeight.w400}) =>
      TextStyle(fontSize: size, fontWeight: w, color: color);
  static TextStyle numeral(double size, {Color color = AppColors.carbon}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
        height: 1.0,
      );
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.white,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.accent, primary: AppColors.accent),
    fontFamily: null, // 用系统字体（iOS=苹方/SF，安卓=Roboto/思源）
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}
