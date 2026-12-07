import 'dart:ui';
import 'package:flutter/material.dart';

import '../main.dart' show openSettings;
import '../theme.dart';

class MinePage extends StatefulWidget {
  const MinePage({super.key});
  @override
  State<MinePage> createState() => _MinePageState();
}

class _MinePageState extends State<MinePage> with AutomaticKeepAliveClientMixin {
  int _segment = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: _topBar()),
        SliverToBoxAdapter(child: _profileHeader()),
        SliverToBoxAdapter(child: _shortcutCards()),
        SliverToBoxAdapter(child: _sectionHeader('我创建的歌单')),
        SliverToBoxAdapter(child: _createdList()),
        SliverToBoxAdapter(child: _sectionHeader('收藏的歌单')),
        SliverToBoxAdapter(child: _coverGrid(_subscribed, subtitleOf: _countSubtitle)),
        SliverToBoxAdapter(child: _sectionHeader('收藏的专辑')),
        SliverToBoxAdapter(child: _emptyNote('还没有收藏专辑')),
        SliverToBoxAdapter(child: _sectionHeader('收藏的歌手')),
        SliverToBoxAdapter(child: _coverGrid(_artists, subtitleOf: _countSubtitle, round: true)),
        const SliverToBoxAdapter(child: SizedBox(height: 200)),
      ],
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 2),
      child: Row(
        children: [
          Text('我的',
              style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: ThemeStore.text(context))),
          const Spacer(),
          IconButton(
            onPressed: () {},
            icon: Icon(Icons.add, size: 26, color: ThemeStore.subText(context)),
          ),
          IconButton(
            onPressed: () => openSettings(context),
            icon: Icon(Icons.settings, size: 24, color: ThemeStore.subText(context)),
          ),
        ],
      ),
    );
  }

  Widget _profileHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: [Color(0xFFB7C8FF), Color(0xFFE5D6FF)]),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.network(
              'https://aka.doubaocdn.com/s/RqXzyZSxym',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Colors.white),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('XXXXX',
                    style: TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w700, color: ThemeStore.text(context))),
                const SizedBox(height: 4),
                Text('Lv.6 · 累计听歌 1,573 首 · 时长 91 小时 52 分',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: ThemeStore.subText(context))),
                const SizedBox(height: 3),
                Text('4 关注 · 4 粉丝 · 4 歌单',
                    style: TextStyle(fontSize: 12.5, color: ThemeStore.subText(context).withOpacity(0.8))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _shortcuts = [
    ('我喜欢', '46 首歌曲', Icons.favorite, Color(0xFFFF7BA8)),
    ('云盘', '云盘音乐', Icons.cloud, Color(0xFF6FA8FF)),
    ('已下载', '2 首歌曲', Icons.download_rounded, Color(0xFF9A6BFF)),
    ('历史', '最近播放', Icons.history, Color(0xFF57C777)),
    ('本地', '0 首音乐', Icons.smartphone, Color(0xFFFFB35C)),
  ];

  Widget _shortcutCard(int i) {
    final item = _shortcuts[i];
    return SizedBox(
      width: 148,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
            decoration: BoxDecoration(
              color: ThemeStore.glassFill(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: ThemeStore.glassBorder(context), width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [item.$4, item.$4.withOpacity(0.75)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(item.$3, color: Colors.white, size: 26),
                ),
                const Spacer(),
                Text(item.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: ThemeStore.subText(context))),
                const SizedBox(height: 2),
                Text(item.$1,
                    style: TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700, color: ThemeStore.text(context))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcutCards() {
    return SizedBox(
      height: 172,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        itemCount: _shortcuts.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _shortcutCard(i),
      ),
    );
  }


  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
      child: Row(
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700, color: ThemeStore.text(context))),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 20, color: ThemeStore.instance.accent),
        ],
      ),
    );
  }

  static const _rowColors = [
    [Color(0xFF6D5B8A), Color(0xFF3C3350)],
    [Color(0xFF2E3A5C), Color(0xFF7A5A46)],
    [Color(0xFF4A5B52), Color(0xFF2A3430)],
  ];

  static const _created = [
    ('副卫喜欢的音乐', '153 首'),
    ('小兔子之歌 德国', '50 首'),
    ('默认收藏', '127 首'),
  ];

  Widget _createdList() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      decoration: BoxDecoration(
        color: ThemeStore.glassFill(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ThemeStore.glassBorder(context), width: 0.8),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _created.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(colors: _rowColors[i]),
                    ),
                    child: Icon(i == 1 ? Icons.audiotrack : Icons.queue_music,
                        color: Colors.white.withOpacity(0.9), size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_created[i].$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: ThemeStore.text(context))),
                        const SizedBox(height: 3),
                        Text(_created[i].$2,
                            style: TextStyle(fontSize: 12.5, color: ThemeStore.subText(context))),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      size: 20, color: ThemeStore.subText(context).withOpacity(0.5)),
                ],
              ),
            ),
            if (i != _created.length - 1)
              Divider(height: 1, indent: 76, color: ThemeStore.text(context).withOpacity(0.05)),
          ],
        ],
      ),
    );
  }

  static const _subscribed = [
    ('小兔子之歌 德国', '50 首', 3, 0xFF5AA7FF),
    ('HIGHER BROTHERS', '38 首', 3, 0xFF9A6BFF),
  ];

  static const _artists = [
    ('Juice WRLD', '歌手', 3, 0xFF3FB6A8),
    ('Lia', '歌手', 3, 0xFFF27C9B),
  ];

  String _countSubtitle((String, String, int, int) item) => item.$2;

  Widget _coverGrid(List<(String, String, int, int)> items,
      {required String Function((String, String, int, int)) subtitleOf, bool round = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i == items.length - 1 ? 0 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(round ? 999 : 18),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(items[i].$4),
                                  Color(items[i].$4).withOpacity(0.5),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.play_arrow, size: 12, color: Colors.white),
                                const SizedBox(width: 2),
                                Text(items[i].$3 == 3 ? '192.4K' : '24',
                                    style: const TextStyle(fontSize: 10, color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(items[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: ThemeStore.text(context))),
                    const SizedBox(height: 2),
                    Text(subtitleOf(items[i]),
                        style: TextStyle(fontSize: 11.5, color: ThemeStore.subText(context))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyNote(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
      child: Text(text, style: TextStyle(fontSize: 13, color: ThemeStore.subText(context))),
    );
  }

}
