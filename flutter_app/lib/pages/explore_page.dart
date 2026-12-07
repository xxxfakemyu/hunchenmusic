import 'package:flutter/material.dart';

import '../api/netease.dart';
import '../player/player_controller.dart';
import '../player/track.dart';
import '../theme.dart';

/// 探索：真实搜索（不用登录），点一下就能播。
class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _controller = TextEditingController();
  List<Track> _results = const [];
  bool _loading = false;
  String? _error;

  Future<void> _search() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await NeteaseAPI.search(q);
      setState(() => _results = list);
    } catch (e) {
      setState(() => _error = '搜不到，网络或接口抽风了');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            style: TextStyle(color: ThemeStore.text(context)),
            decoration: InputDecoration(
              hintText: '搜索歌曲、歌手，不用登录',
              hintStyle: TextStyle(color: ThemeStore.subText(context)),
              prefixIcon: Icon(Icons.search, color: ThemeStore.subText(context)),
              suffixIcon: IconButton(
                onPressed: _search,
                icon: Icon(Icons.arrow_forward, color: ThemeStore.subText(context)),
              ),
              filled: true,
              fillColor: ThemeStore.glassFill(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(_error!, style: TextStyle(color: ThemeStore.subText(context))),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 160),
            physics: const BouncingScrollPhysics(),
            itemCount: _results.length,
            itemBuilder: (context, i) {
              final t = _results[i];
              return ListTile(
                onTap: () => PlayerController.instance.play(t),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: t.cover == null
                        ? Container(color: ThemeStore.glassFill(context))
                        : Image.network(t.cover!, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                Container(color: ThemeStore.glassFill(context))),
                  ),
                ),
                title: Text(t.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: ThemeStore.text(context))),
                subtitle: Text(t.artist,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: ThemeStore.subText(context))),
                trailing: Icon(Icons.play_circle_outline, color: ThemeStore.instance.accent),
              );
            },
          ),
        ),
      ],
    );
  }
}
