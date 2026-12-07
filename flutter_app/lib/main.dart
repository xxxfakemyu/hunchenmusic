import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'pages/mine_page.dart';
import 'pages/recommend_page.dart';
import 'pages/settings_page.dart';
import 'player/mini_player.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HunChenApp());
}

class HunChenApp extends StatefulWidget {
  const HunChenApp({super.key});
  @override
  State<HunChenApp> createState() => _HunChenAppState();
}

class _HunChenAppState extends State<HunChenApp> with WidgetsBindingObserver {
  Brightness _brightness = Brightness.light;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));
    _sync();
  }

  void _sync() {
    setState(() =>
        _brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness);
  }

  @override
  void didChangePlatformBrightness() => _sync();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeStore.instance,
      builder: (context, _) {
        final store = ThemeStore.instance;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'HunChen',
          theme: ThemeStore.build(_brightness,
              fontFamily: store.fontFamily, accent: store.accent),
          home: const Shell(),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  static const _dockHeight = 58.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          const Positioned.fill(child: Wallpaper()),
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: IndexedStack(
                index: _tab,
                children: const [RecommendPage(), MinePage()],
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: _dockHeight + MediaQuery.of(context).padding.bottom + 6,
            child: const MiniPlayerBar(),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Dock(tab: _tab, onTap: (i) => setState(() => _tab = i)),
          ),
        ],
      ),
    );
  }
}

/// 背景：默认渐变，选了壁纸就用图，深浅色各自一套底。
class Wallpaper extends StatelessWidget {
  const Wallpaper({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeStore.dark(context);
    final index = ThemeStore.instance.wallpaper;
    final asset = switch (index) {
      1 => 'assets/bg_snow.png',
      2 => 'assets/bg_street.png',
      _ => null,
    };
    if (asset != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(asset, fit: BoxFit.cover),
          Container(
            color: isDark
                ? Colors.black.withOpacity(0.55)
                : Colors.white.withOpacity(0.62),
          ),
        ],
      );
    }
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF121218), Color(0xFF1B1B24), Color(0xFF15161C)]
              : const [Color(0xFFF7F8FD), Color(0xFFF2F5FF), Color(0xFFFBF8FB)],
        ),
      ),
    );
  }
}

/// 贴地玻璃 dock，两个 tab（首页 / 我的）。
class Dock extends StatelessWidget {
  const Dock({super.key, required this.tab, required this.onTap});
  final int tab;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
          decoration: BoxDecoration(
            color: ThemeStore.glassFill(context),
            border: Border(top: BorderSide(color: ThemeStore.glassBorder(context), width: 0.8)),
          ),
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                _DockItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  label: '首页',
                  selected: tab == 0,
                  onTap: () => onTap(0),
                ),
                _DockItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  label: '我的',
                  selected: tab == 1,
                  onTap: () => onTap(1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? ThemeStore.instance.accent : ThemeStore.subText(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, size: 24, color: color),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

void openSettings(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
}


