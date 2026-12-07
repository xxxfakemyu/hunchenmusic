class Track {
  const Track({required this.id, required this.title, required this.artist, this.cover});
  final int id;
  final String title;
  final String artist;
  final String? cover;

  /// 免登录音源：Meting 代理直接给可播地址（302 到 mp3）。
  String get playURL => 'https://api.injahow.cn/meting/?server=netease&type=url&id=$id';
}
