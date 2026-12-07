import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'track.dart';

/// 原生 AVPlayer 走 MethodChannel，不引第三方播放库，云编译也不用 pod。
class PlayerController extends ChangeNotifier {
  PlayerController._() {
    _events.receiveBroadcastStream().listen((raw) {
      final map = Map<Object?, Object?>.from(raw as Map);
      position = Duration(milliseconds: ((map['position'] as num?) ?? 0).toDouble().round() * 1000);
      duration = Duration(milliseconds: ((map['duration'] as num?) ?? 0).toDouble().round() * 1000);
      playing = (map['playing'] as bool?) ?? false;
      notifyListeners();
    }, onError: (_) {});
  }

  static final PlayerController instance = PlayerController._();

  static const MethodChannel _channel = MethodChannel('huncher/audio');
  static const EventChannel _events = EventChannel('huncher/audio_events');

  Track? current;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool playing = false;
  bool loading = false;
  String? error;

  double get progress => duration.inMilliseconds <= 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1).toDouble();

  String get positionText => _fmt(position);
  String get remainText => '-${_fmt(duration - position)}';

  String _fmt(Duration d) {
    final s = d.inSeconds < 0 ? 0 : d.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> play(Track track) async {
    loading = true;
    error = null;
    current = track;
    position = Duration.zero;
    duration = Duration.zero;
    notifyListeners();
    try {
      await _channel.invokeMethod<void>('play', {'url': track.playURL});
    } catch (e) {
      error = '这首歌暂时拿不到地址';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> toggle() async {
    if (current == null) return;
    await _channel.invokeMethod<void>(playing ? 'pause' : 'resume');
  }

  Future<void> seek(double ratio) async {
    if (duration.inMilliseconds == 0) return;
    await _channel.invokeMethod<void>('seek', ratio.clamp(0, 1).toDouble());
    position = Duration(milliseconds: (duration.inMilliseconds * ratio).round());
    notifyListeners();
  }
}
