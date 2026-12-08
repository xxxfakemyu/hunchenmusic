import Foundation

/// 歌曲评论按「歌曲自己的平台」取，而不是跟着当前浏览音源走。
/// 以前 `SongCommentsStore` 只把网易云的 id 传下去，QQ / 酷狗 / 汽水的歌
/// 在网易云那边查不到对应 ID，于是永远显示“还没有评论”。
@MainActor
enum TrackCommentsLoader {
    static func page(for track: Track,
                     sort: SongCommentSort,
                     offset: Int,
                     before: Double = 0,
                     limit: Int = 20) async throws -> SongCommentsPage {
        let source = track.platformSong?.source ?? .netease
        switch source {
        case .qq:
            return try await qqPage(track: track, offset: offset, limit: limit)
        case .kugou:
            return try await kugouPage(track: track, offset: offset, limit: limit)
        case .qishui:
            return try await qishuiPage(track: track, sort: sort, offset: offset, limit: limit)
        case .netease:
            return try await neteasePage(trackID: track.id, sort: sort,
                                         offset: offset, before: before, limit: limit)
        }
    }

    // MARK: - 网易云

    private static func neteasePage(trackID: Int, sort: SongCommentSort,
                                    offset: Int, before: Double, limit: Int) async throws -> SongCommentsPage {
        let client = await UnblockSessionPool.shared.neteaseClient()
        let resource = "R_SO_4_\(trackID)"
        let path = sort == .hot ? "/v1/resource/hotcomments/\(resource)" : "/v1/resource/comments/\(resource)"
        let data = try await client.weapi(path, ["rid": trackID, "offset": offset,
                                                "limit": limit, "beforeTime": before])
        return try client.decoded(SongCommentsPage.self, from: data)
    }

    // MARK: - QQ 音乐

    private static func qqPage(track: Track, offset: Int, limit: Int) async throws -> SongCommentsPage {
        guard let song = track.platformSong else { throw MusicProviderError.missingTrack }
        let page = try await QQMusicAPI.shared.comments(songID: song.id,
                                                        limit: limit,
                                                        pagenum: offset / max(1, limit))
        return try Self.page(from: page.comments, total: page.total, offset: offset)
    }

    // MARK: - 酷狗

    private static func kugouPage(track: Track, offset: Int, limit: Int) async throws -> SongCommentsPage {
        guard let song = track.platformSong else { throw MusicProviderError.missingTrack }
        let page = try await KugouMusicAPI.shared.comments(mixSongID: song.kugouAlbumAudioId ?? song.kugouMixSongID ?? "",
                                                           hash: song.kugouHash,
                                                           page: offset / max(1, limit) + 1,
                                                           limit: limit)
        return try Self.page(from: page.comments, total: page.total, offset: offset)
    }

    // MARK: - 汽水

    private static func qishuiPage(track: Track, sort: SongCommentSort,
                                   offset: Int, limit: Int) async throws -> SongCommentsPage {
        guard let id = track.platformSong?.qishui?.trackID, !id.isEmpty else {
            throw MusicProviderError.missingTrack
        }
        return try await QishuiMusicAPI.shared.comments(trackID: id, sort: sort,
                                                        offset: offset, limit: limit)
    }

    private static func page(from comments: [ProviderSongComment],
                             total: Int, offset: Int) throws -> SongCommentsPage {
        let mapped: [[String: Any]] = comments.map { comment in
            ["commentId": comment.id,
             "content": comment.content,
             "time": comment.time.timeIntervalSince1970 * 1000,
             "likedCount": comment.likedCount,
             "user": ["userId": 0,
                      "nickname": comment.nickname,
                      "avatarUrl": comment.avatarURL?.absoluteString ?? ""]]
        }
        let hasMore = mapped.isEmpty ? false : offset + mapped.count < total
        return try PlatformMusicAPI.decode(SongCommentsPage.self, [
            "comments": mapped,
            "hotComments": [],
            "total": total,
            "more": hasMore,
            "hasMore": hasMore
        ])
    }
}
