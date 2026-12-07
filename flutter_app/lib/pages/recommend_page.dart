import 'package:flutter/material.dart';

import '../main.dart' show openSettings, Wallpaper;
import '../theme.dart';
import '../glass.dart';
import 'explore_page.dart';

class RecommendPage extends StatefulWidget {
  const RecommendPage({super.key});
  @override
  State<RecommendPage> createState() => _RecommendPageState();
}

class _RecommendPageState extends State<RecommendPage> with AutomaticKeepAliveClientMixin {
  int _tab = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final text = ThemeStore.text(context);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: _topBar(text)),
        SliverToBoxAdapter(child: _searchBar()),
        SliverToBoxAdapter(child: _bigCards()),
        SliverToBoxAdapter(child: _sectionTitle('母带音质·精选')),
        SliverList.separated(
          itemCount: _tracks.length,
          separatorBuilder: (_, __) => const SizedBox(height: 3),
          itemBuilder: (_, i) => _trackRow(i),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 200)),
      ],
    );
  }

  Widget _topBar(Color text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 14, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(['推荐', '电台'][i],
                        style: TextStyle(
                            fontSize: 21,
                            fontWeight: _tab == i ? FontWeight.w800 : FontWeight.w500,
                            color: _tab == i ? text : ThemeStore.subText(context))),
                    const SizedBox(height: 5),
                    Container(
                      width: 22,
                      height: 3,
                      decoration: BoxDecoration(
                        color: _tab == i ? ThemeStore.instance.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Spacer(),
          IconButton(
            onPressed: () => openSettings(context),
            icon: Icon(Icons.settings, size: 24, color: ThemeStore.subText(context)),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: Stack(children: [
              const Positioned.fill(child: Wallpaper()),
              SafeArea(child: ExplorePage()),
            ]),
          ),
        )),
        child: GlassPanel(
          radius: 18,
          sigma: 18,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Text('搜索歌曲，歌手',
                  style: TextStyle(fontSize: 15, color: ThemeStore.subText(context))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bigCards() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Expanded(child: _bigCard('猜你喜欢', 'All Girls Are The Sam...', 0)),
          const SizedBox(width: 8),
          Expanded(child: _bigCard('新碟上架', 'BIGBANG · GiiRIP', 1)),
        ],
      ),
    );
  }

  Widget _bigCard(String tag, String subtitle, int i) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 0.92,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: i == 0
                      ? const [Color(0xFF2E6FA3), Color(0xFFB9B9B4)]
                      : const [Color(0xFF1B1B1D), Color(0xFF3A1F22)],
                ),
              ),
            ),
            Container(color: Colors.black.withOpacity(0.18)),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tag,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.85))),
                ],
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.18),
                  border: Border.all(color: Colors.white.withOpacity(0.25)),
                ),
                child: const Icon(Icons.play_arrow, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Row(
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: ThemeStore.text(context))),
          const Spacer(),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: ThemeStore.instance.accent.withOpacity(0.16)),
            child: Icon(Icons.play_arrow, color: ThemeStore.instance.accent, size: 22),
          ),
        ],
      ),
    );
  }

  static const _tracks = [
    ('All Girls Are The Sa...', 'Juice WRLD'),
    ('鳥の詩 (鸟之诗)(shor...', 'Lia'),
    ('Departures 〜あな...', 'EGOIST'),
  ];

  Widget _trackRow(int i) {
    final t = _tracks[i];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(colors: [
                [const Color(0xFF3A6E8F), const Color(0xFFD7C9B4)][0],
                [const Color(0xFFE8D9B8), const Color(0xFF9BC1D8)][1],
                [const Color(0xFF3B2233), const Color(0xFF8E5B7E)][2],
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                        color: ThemeStore.text(context))),
                const SizedBox(height: 3),
                Text(t.$2,
                    style: TextStyle(fontSize: 13, color: ThemeStore.subText(context))),
              ],
            ),
          ),
          Icon(Icons.favorite_border, size: 24, color: ThemeStore.subText(context).withOpacity(0.7)),
          const SizedBox(width: 18),
          Icon(Icons.more_horiz, size: 22, color: ThemeStore.subText(context).withOpacity(0.7)),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}
