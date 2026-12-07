import 'dart:ui';
import 'package:flutter/material.dart';

import '../theme.dart';
import '../player/player_controller.dart';

/// 严格按参考图排：顶部细条、74 的封面条、居中歌词位、细进度 + 高品质、
/// 五个控制键（大播放键不带圆底）、音量条、底部设备/评论/列表一行。
class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key});
  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  double _volume = 0.45;
  bool _liked = true;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = ThemeStore.instance.accent;
    final player = PlayerController.instance;
    final track = player.current;
    return Scaffold(
      backgroundColor: Colors.black,
      body: ListenableBuilder(
        listenable: PlayerController.instance,
        builder: (context, _) => Stack(
        children: [
          Positioned.fill(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 46, sigmaY: 46),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [Color(0xFF1A2333), Color(0xFF0B0E15), Color(0xFF1B1410)]
                        : const [Color(0xFF8696AC), Color(0xFF4C5768), Color(0xFF7A5F52)],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(
              color: isDark
                  ? Colors.black.withOpacity(0.32)
                  : Colors.black.withOpacity(0.10),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 6, bottom: 16),
                  width: 120,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.32),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 74,
                          height: 74,
                          child: track?.cover == null
                              ? Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [Color(0xFF2C3C55), Color(0xFF6E5140)],
                                    ),
                                  ),
                                )
                              : Image.network(track!.cover!, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track?.title ?? '还没在播',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white)),
                            const SizedBox(height: 3),
                            Text(track?.artist ?? '搜索一首就能播',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14, color: Color(0x8CFFFFFF))),
                          ],
                        ),
                      ),
                      Icon(Icons.playlist_add,
                          color: Colors.white.withOpacity(0.82), size: 25),
                      const SizedBox(width: 20),
                      GestureDetector(
                        onTap: () => setState(() => _liked = !_liked),
                        child: Icon(Icons.favorite,
                            size: 25,
                            color: _liked
                                ? const Color(0xFFFF3B4E)
                                : Colors.white.withOpacity(0.35)),
                      ),
                      const SizedBox(width: 20),
                      Icon(Icons.more_horiz, color: Colors.white.withOpacity(0.82), size: 25),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.music_note, size: 52, color: Colors.white.withOpacity(0.28)),
                        const SizedBox(height: 18),
                        Text('纯音乐，请欣赏',
                            style: TextStyle(fontSize: 15, color: Colors.white.withOpacity(0.5))),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          activeTrackColor: Colors.white.withOpacity(0.92),
                          inactiveTrackColor: Colors.white.withOpacity(0.18),
                          thumbColor: Colors.white,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                          trackShape: const RectangularSliderTrackShape(),
                        ),
                        child: Slider(
                          value: player.progress,
                          onChanged: (v) => player.seek(v),
                        ),
                      ),
                      Row(
                        children: [
                          Text(player.positionText,
                              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.45))),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white.withOpacity(0.22)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('高品质',
                                style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.7))),
                          ),
                          const Spacer(),
                          Text(player.remainText,
                              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.45))),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(Icons.shuffle, size: 22, color: Colors.white.withOpacity(0.9)),
                          Icon(Icons.skip_previous, size: 30, color: Colors.white.withOpacity(0.95)),
                          GestureDetector(
                            onTap: () => player.toggle(),
                            child: Icon(
                              player.playing ? Icons.pause : Icons.play_arrow,
                              size: 52,
                              color: player.playing ? accent : Colors.white,
                            ),
                          ),
                          Icon(Icons.skip_next, size: 30, color: Colors.white.withOpacity(0.95)),
                          Icon(Icons.repeat, size: 22, color: Colors.white.withOpacity(0.9)),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Row(
                        children: [
                          Icon(Icons.volume_down, size: 16, color: Colors.white.withOpacity(0.35)),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                activeTrackColor: Colors.white.withOpacity(0.88),
                                inactiveTrackColor: Colors.white.withOpacity(0.16),
                                thumbColor: Colors.transparent,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 0),
                                overlayShape: SliderComponentShape.noOverlay,
                                trackShape: const RectangularSliderTrackShape(),
                              ),
                              child: Slider(value: _volume, onChanged: (v) => setState(() => _volume = v)),
                            ),
                          ),
                          Icon(Icons.volume_up, size: 16, color: Colors.white.withOpacity(0.35)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Icons.phone_iphone, size: 18, color: Colors.white.withOpacity(0.75)),
                          const SizedBox(width: 8),
                          Text('iPhone',
                              style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.75))),
                          const Spacer(),
                          Icon(Icons.chat_bubble_outline, size: 26, color: Colors.white.withOpacity(0.82)),
                          const SizedBox(width: 28),
                          Icon(Icons.format_list_bulleted, size: 26, color: Colors.white.withOpacity(0.82)),
                          const SizedBox(width: 22),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(Icons.chat_bubble, size: 20, color: Colors.white.withOpacity(0.9)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}
