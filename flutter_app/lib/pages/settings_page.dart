import 'package:flutter/material.dart';

import '../theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool smartQuality = true;
  bool autoPlayOnLaunch = true;
  bool bluetoothAutoPlay = false;
  bool volumeBalance = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: Theme.of(context).brightness == Brightness.dark
                ? const [Color(0xFF16121F), Color(0xFF0F0F14)]
                : const [Color(0xFFF4F1FF), Color(0xFFF7F8FD)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _navBar(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _sectionLabel('外观'),
                    _group([
                      _wallpaperRow(),
                      _accentRow(),
                      _fontRow(),
                    ]),
                    _sectionLabel('账号'),
                    _group([
                      _Row(
                        icon: Icons.sync,
                        tint: HunTheme.accent,
                        title: '同步个人信息',
                        subtitle: '刷新头像、昵称和歌单数据',
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.workspace_premium,
                        tint: const Color(0xFFF2B94A),
                        title: '我的 VIP',
                        subtitle: 'VIP 状态与每日福利',
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.swap_horiz,
                        tint: HunTheme.accent,
                        title: '切换账号',
                        subtitle: '网易云 / QQ 音乐 / 酷狗 / 汽水 / 概念版',
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.logout,
                        tint: const Color(0xFFE04C4C),
                        title: '退出登录',
                        titleColor: const Color(0xFFE04C4C),
                        onTap: () {},
                      ),
                    ]),
                    _sectionLabel('播放'),
                    _group([
                      _Row(
                        icon: Icons.hd_outlined,
                        tint: HunTheme.accent,
                        title: '默认音质',
                        subtitle: '无损音质',
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.auto_awesome,
                        tint: HunTheme.accent,
                        title: '智能音质',
                        subtitle: '播放失败时自动降级音质重试',
                        trailing: _switch(smartQuality, (v) => setState(() => smartQuality = v)),
                      ),
                      _Row(
                        icon: Icons.power_settings_new,
                        tint: HunTheme.accent,
                        title: '开机自启播放',
                        subtitle: '打开应用时自动加载并播放推荐歌单',
                        trailing: _switch(autoPlayOnLaunch, (v) => setState(() => autoPlayOnLaunch = v)),
                      ),
                      _Row(
                        icon: Icons.bluetooth,
                        tint: HunTheme.accent,
                        title: '连接新音频设备自动播放',
                        subtitle: '连接蓝牙或耳机时自动恢复播放',
                        trailing: _switch(bluetoothAutoPlay, (v) => setState(() => bluetoothAutoPlay = v)),
                      ),
                      _Row(
                        icon: Icons.volume_up_outlined,
                        tint: HunTheme.accent,
                        title: '音量均衡',
                        subtitle: '降低各首歌曲音量差异，自动控制音量',
                        trailing: _switch(volumeBalance, (v) => setState(() => volumeBalance = v)),
                      ),
                      _Row(
                        icon: Icons.graphic_eq,
                        tint: HunTheme.accent,
                        title: '音效',
                        subtitle: '当前平台暂不支持',
                        enabled: false,
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.bar_chart,
                        tint: HunTheme.accent,
                        title: '播放统计',
                        subtitle: '听歌时长、最常听歌手等',
                        onTap: () {},
                      ),
                    ]),
                    _sectionLabel('其他音源（不用登录）'),
                    _group([
                      _Row(
                        icon: Icons.public,
                        tint: const Color(0xFF3FB6A8),
                        title: '聚合搜索',
                        subtitle: '一次搜多个源，直接出可播地址',
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.video_library_outlined,
                        tint: const Color(0xFF6FA8FF),
                        title: '视频源（B 站等）',
                        subtitle: '把视频里的音频抽出来听',
                        onTap: () {},
                      ),
                      _Row(
                        icon: Icons.code,
                        tint: const Color(0xFF9A6BFF),
                        title: 'LX 脚本源',
                        subtitle: '导入脚本解灰，支持启用停用',
                        onTap: () {},
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.arrow_back_ios_new,
                size: 18, color: HunTheme.text(context)),
          ),
          Text('设置',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: HunTheme.text(context))),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Text(text,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: HunTheme.accent)),
    );
  }

  Widget _group(List<Widget> rows) {
    return Container(
      decoration: BoxDecoration(
        color: HunTheme.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: Colors.white.withOpacity(
                Theme.of(context).brightness == Brightness.dark ? 0.08 : 0.7)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1)
              Divider(
                height: 1,
                indent: 64,
                color: HunTheme.text(context).withOpacity(0.06),
              ),
          ]
        ],
      ),
    );
  }


  Widget _wallpaperRow() {
    const items = [(0, '默认'), (1, '雪路'), (2, '街道')];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('背景图',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: HunTheme.text(context))),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final item in items)
                GestureDetector(
                  onTap: () => ThemeStore.instance.setWallpaper(item.$1),
                  child: Container(
                    margin: const EdgeInsets.only(right: 12),
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ThemeStore.instance.wallpaper == item.$1
                            ? HunTheme.accent
                            : Colors.transparent,
                        width: 2,
                      ),
                      gradient: item.$1 == 0
                          ? const LinearGradient(colors: [Color(0xFFEDF1FB), Color(0xFFFDF7F2)])
                          : null,
                      image: item.$1 == 1
                          ? const DecorationImage(
                              image: AssetImage('assets/bg_snow.png'), fit: BoxFit.cover)
                          : item.$1 == 2
                              ? const DecorationImage(
                                  image: AssetImage('assets/bg_street.png'), fit: BoxFit.cover)
                              : null,
                    ),
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(item.$2,
                          style: TextStyle(
                              fontSize: 10,
                              color: item.$1 == 0 ? const Color(0xFF6E7180) : Colors.white)),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _accentRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('强调色',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: HunTheme.text(context))),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              for (final entry in ThemeStore.accentPresets.entries)
                GestureDetector(
                  onTap: () => ThemeStore.instance.setAccent(entry.value),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Color(int.parse('FF${entry.value.replaceFirst('#', '')}', radix: 16)),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ThemeStore.instance.accentHex == entry.value
                            ? HunTheme.text(context)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fontRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
      child: Row(
        children: [
          Text('字体',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: HunTheme.text(context))),
          const Spacer(),
          DropdownButton<String>(
            value: ThemeStore.instance.fontFamily ?? '__default__',
            underline: const SizedBox(),
            items: [
              const DropdownMenuItem<String>(value: '__default__', child: Text('系统默认')),
              for (final f in ThemeStore.fonts.entries)
                if (f.value != null) DropdownMenuItem<String>(value: f.value!, child: Text(f.key)),
            ],
            onChanged: (v) => ThemeStore.instance.setFont(v == '__default__' ? null : v),
          ),
        ],
      ),
    );
  }

  Widget _switch(bool value, ValueChanged<bool> onChanged) {
    return Transform.scale(
      scale: 0.82,
      child: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: Colors.white,
        activeTrackColor: HunTheme.accent,
        inactiveTrackColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withOpacity(0.12)
            : Colors.black.withOpacity(0.08),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.tint,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.enabled = true,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final opacity = enabled ? 1.0 : 0.45;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: tint.withOpacity(opacity), size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: (titleColor ?? HunTheme.text(context))
                              .withOpacity(opacity))),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(subtitle!,
                        style: TextStyle(
                            fontSize: 12.5,
                            color: HunTheme.subText(context).withOpacity(opacity))),
                  ],
                ],
              ),
            ),
            trailing ??
                Icon(Icons.chevron_right,
                    size: 20,
                    color: HunTheme.subText(context).withOpacity(0.5)),
          ],
        ),
      ),
    );
  }
}
