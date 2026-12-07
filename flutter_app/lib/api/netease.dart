import 'dart:convert';
import 'dart:io';

import '../player/track.dart';

/// 不登录也能用的两个接口：搜索走网易云公开搜索，播放走 Meting 代理。
class NeteaseAPI {
  static final HttpClient _client = HttpClient();

  static Future<List<Track>> search(String keyword, {int limit = 20}) async {
    final uri = Uri.parse(
        'https://music.163.com/api/search/get/web?s=${Uri.encodeComponent(keyword)}&type=1&limit=$limit&offset=0');
    final req = await _client.getUrl(uri);
    req.headers.set('User-Agent', 'Mozilla/5.0');
    req.headers.set('Referer', 'https://music.163.com/');
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    final map = jsonDecode(body) as Map<String, dynamic>;
    final songs = (map['result']?['songs'] as List?) ?? const [];
    return songs.map<Track>((raw) {
      final song = raw as Map<String, dynamic>;
      final artists = (song['artists'] as List?) ?? (song['ar'] as List?) ?? const [];
      return Track(
        id: (song['id'] as num).toInt(),
        title: (song['name'] as String?) ?? '未知歌曲',
        artist: artists.isEmpty
            ? '未知歌手'
            : artists.map((a) => (a as Map)['name']).join(' / '),
        cover: (song['album']?['picUrl'] as String?) ?? (song['al']?['picUrl'] as String?),
      );
    }).toList();
  }
}
