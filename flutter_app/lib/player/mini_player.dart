import 'dart:ui';
import 'package:flutter/material.dart';

import '../pages/now_playing_page.dart';
import '../theme.dart';
import 'player_controller.dart';

/// 悬浮小播放条：玻璃底，封面 + 歌名歌手 + 播放 + 列表，底部一条强调色细进度。
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final text = ThemeStore.text(context);
    final sub = ThemeStore.subText(context);
    final player = PlayerController.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
    final track = player.current;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: ThemeStore.glassFill(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ThemeStore.glassBorder(context), width: 0.8),
          ),
          child: Column(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const NowPlayingPage())),
                  child: Row(
                    children: [
                      const SizedBox(width: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 46,
                          height: 46,
                          child: track?.cover == null
                              ? Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                        colors: [Color(0xFF2E3A5C), Color(0xFF7A5A46)]),
                                  ),
                                )
                              : Image.network(track!.cover!, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                        decoration: const BoxDecoration(
                                          gradient: LinearGradient(
                                              colors: [Color(0xFF2E3A5C), Color(0xFF7A5A46)]),
                                        ),
                                      )),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track?.title ?? '还没选歌，搜索一首试试',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: text)),
                            const SizedBox(height: 2),
                            Text(track?.artist ?? '点这里进播放页',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: sub)),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => player.toggle(),
                        icon: Icon(player.playing ? Icons.pause : Icons.play_arrow,
                            size: 30, color: text),
                      ),
                      IconButton(
                        onPressed: () {},
                        icon: Icon(Icons.queue_music, size: 22, color: sub),
                      ),
                      const SizedBox(width: 2),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 5),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: player.progress,
                    minHeight: 3,
                    backgroundColor: text.withOpacity(0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(ThemeStore.instance.accent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }
}
