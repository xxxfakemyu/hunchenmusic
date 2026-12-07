import 'package:flutter/material.dart';

/// 全局外观：强调色、背景图、字体，全都可改，改完立刻生效。
class ThemeStore extends ChangeNotifier {
  ThemeStore._();
  static final ThemeStore instance = ThemeStore._();

  String accentHex = '#7C4DFF';
  int wallpaper = 0; // 0 渐变 / 1 雪路 / 2 街道
  String? fontFamily; // null = 系统默认

  static const accentPresets = <String, String>{
    '罗兰紫': '#7C4DFF',
    '星蓝': '#4F8DF7',
    '青碧': '#3FB6A8',
    '樱粉': '#F27C9B',
    '琥珀': '#F2B94A',
    '蜜桃': '#FF9E80',
    '翡翠': '#2FBF71',
    '赛博青': '#22D3EE',
    '鎏金': '#C9A227',
  };

  static const fonts = <String, String?>{
    '系统默认': null,
    '苹方': 'PingFang SC',
    '宋体': 'Songti SC',
    '楷体': 'Kaiti SC',
    '圆体': 'Yuanti SC',
    '黑体': 'Heiti SC',
  };

  Color get accent {
    final hex = accentHex.replaceFirst('#', '');
    final v = int.tryParse(hex, radix: 16) ?? 0x7C4DFF;
    return Color(0xFF000000 | v);
  }

  void setAccent(String hex) {
    accentHex = hex;
    notifyListeners();
  }

  void setWallpaper(int index) {
    wallpaper = index;
    notifyListeners();
  }

  void setFont(String? family) {
    fontFamily = family;
    notifyListeners();
  }

  static bool dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// 玻璃底：浅色是白玻璃，深色是黑玻璃，跟着系统走。
  static Color glassFill(BuildContext context) => dark(context)
      ? Colors.black.withOpacity(0.34)
      : Colors.white.withOpacity(0.58);

  static Color glassBorder(BuildContext context) => dark(context)
      ? Colors.white.withOpacity(0.09)
      : Colors.white.withOpacity(0.85);

  /// 悬浮卡片（不透明色块已换成玻璃，这里只给少量不重要的格子用）。
  static Color card(BuildContext context) => dark(context)
      ? const Color(0xFF1C1C22)
      : Colors.white.withOpacity(0.9);

  static Color text(BuildContext context) =>
      dark(context) ? Colors.white : const Color(0xFF14151A);

  static Color subText(BuildContext context) => dark(context)
      ? Colors.white.withOpacity(0.62)
      : const Color(0xFF6E7180);

  static ThemeData build(Brightness b, {String? fontFamily, required Color accent}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: b,
      primary: accent,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor:
          b == Brightness.dark ? const Color(0xFF0E0E12) : const Color(0xFFF3F4FA),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}

/// 兼容旧代码里的名字。
class HunTheme {
  static Color get accent => ThemeStore.instance.accent;
  static Color card(BuildContext c) => ThemeStore.card(c);
  static Color text(BuildContext c) => ThemeStore.text(c);
  static Color subText(BuildContext c) => ThemeStore.subText(c);
  static bool dark(BuildContext c) => ThemeStore.dark(c);
}
