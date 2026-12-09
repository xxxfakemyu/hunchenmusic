import Foundation

/// The parsing backends collected by CharlesPikachu/musicdl, called directly.
/// The project keeps one client per platform and, for each song ID, walks a
/// list of third-party services from lossless downwards; this is the same list
/// flattened into one table. Several of them are already dead — they are kept
/// anyway and simply fail fast, so a revived host needs no code change.
struct ParseEndpoint: Sendable {
    enum Platform: String, Sendable {
        /// NetEase song ID.
        case wy
        /// QQ Music songmid.
        case tx
        /// KuGou file hash.
        case kg
        /// Kuwo rid.
        case kw
    }

    let name: String
    let platform: Platform
    /// `{id}` and `{level}` are substituted; a template without `{level}` is
    /// requested once whatever the quality.
    let template: String
    let levels: [String]

    init(_ name: String, _ platform: Platform, _ template: String, levels: [String]) {
        self.name = name
        self.platform = platform
        self.template = template
        self.levels = template.contains("{level}") ? levels : [""]
    }

    func url(id: String, level: String) -> URL? {
        let text = template
            .replacingOccurrences(of: "{id}", with: id)
            .replacingOccurrences(of: "{level}", with: level)
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else { return nil }
        return url
    }
}

/// One pool for every platform the table knows. IDs come from the same
/// lookups the single-platform sources use, so no extra login is involved.
struct ParsePoolSource: UnblockSource {
    let id = AudioSourceID.parsePool

    func isAvailable() async -> Bool { true }
    func isSignedIn() async -> Bool { false }

    func resolve(_ query: UnblockQuery, quality: AudioQuality) async throws -> UnblockStream? {
        for platform in Self.platformOrder(query.origin) {
            guard let songID = try? await Self.songID(platform, query: query), let songID else { continue }
            let endpoints = Self.endpoints.filter { $0.platform == platform }
            guard !endpoints.isEmpty else { continue }
            if let stream = await Self.firstPlayable(endpoints, songID: songID, query: query) {
                return stream
            }
        }
        return nil
    }

    func qualityOptions(_ query: UnblockQuery) async throws -> [AudioQualityOption] { [] }

    // MARK: - Ordering and IDs

    /// The track's own platform first, then the rest in a fixed order.
    private static func platformOrder(_ origin: MusicProvider) -> [ParseEndpoint.Platform] {
        switch origin {
        case .netease: return [.wy, .tx, .kg, .kw]
        case .qq: return [.tx, .wy, .kg, .kw]
        case .kugou, .kugouConcept: return [.kg, .wy, .tx, .kw]
        case .qishui: return [.wy, .tx, .kg, .kw]
        }
    }

    private static func songID(_ platform: ParseEndpoint.Platform,
                               query: UnblockQuery) async throws -> String? {
        switch platform {
        case .wy:
            return try await NeteaseSongLookup.shared.songID(for: query).map(String.init)
        case .tx:
            let api = await UnblockSessionPool.shared.qqAPI()
            let song = try await UnblockMatchCache.shared.song(.qq, query) {
                try await api.searchSongs(keyword: query.keyword, limit: 10)
            }
            return song?.qqMid
        case .kg:
            let api = await UnblockSessionPool.shared.kugouAPI()
            let song = try await UnblockMatchCache.shared.song(.kugou, query) {
                try await api.searchSongs(keyword: query.keyword, limit: 10)
            }
            return song?.kugouHash?.uppercased()
        case .kw:
            return await KuwoSongLookup.shared.rid(for: query).map(String.init)
        }
    }

    // MARK: - Requesting

    /// Endpoints are hit in small batches; the highest bitrate that passes the
    /// probe within the budget wins, so a fast 128k answer cannot beat a
    /// slower lossless one.
    private static func firstPlayable(_ endpoints: [ParseEndpoint], songID: String,
                                      query: UnblockQuery) async -> UnblockStream? {
        let deadline = Date().addingTimeInterval(12)
        var best: UnblockStream?
        var remaining = endpoints[...]
        while !remaining.isEmpty, Date() < deadline {
            let batch = Array(remaining.prefix(6))
            remaining = remaining.dropFirst(batch.count)
            let streams = await withTaskGroup(of: UnblockStream?.self) { group -> [UnblockStream] in
                for endpoint in batch {
                    group.addTask { await attempt(endpoint, songID: songID, query: query) }
                }
                var results: [UnblockStream] = []
                for await stream in group { if let stream { results.append(stream) } }
                return results
            }
            for stream in streams {
                if (stream.bitrate ?? 0) > (best?.bitrate ?? 0) { best = stream }
            }
            // A lossless answer is not going to be beaten.
            if let best, best.quality == .lossless { return best }
        }
        return best
    }

    private static func attempt(_ endpoint: ParseEndpoint, songID: String,
                                query: UnblockQuery) async -> UnblockStream? {
        for level in endpoint.levels {
            guard let url = endpoint.url(id: songID, level: level) else { continue }
            guard let data = try? await AudioSourceClient.shared.data(
                from: url, source: .parsePool, operation: "parse-\(endpoint.name)"
            ) else { continue }
            for candidate in audioURLs(in: data) {
                if let stream = await probe(candidate, query: query) { return stream }
            }
        }
        return nil
    }

    // MARK: - Reading the answer

    private static let audioHints = [".mp3", ".m4a", ".flac", ".aac", ".ogg", ".wav",
                                     "kuwo.cn/", "qqmusic.qq.com", "kugou.com/", "127.net/"]

    /// Every http URL in the answer that looks like audio. Answers come as
    /// JSON (`data.url`, `url`, `url` array) or as an HTML page pointing at the
    /// file, so both are scanned.
    static func audioURLs(in data: Data) -> [String] {
        var found: [String] = []
        if let object = try? JSONSerialization.jsonObject(with: data) {
            collect(object, into: &found)
        }
        let text = String(data: data, encoding: .utf8) ?? ""
        let pattern = "https?://[^\\s\"'\\\\<>\\\\]+"
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            for match in regex.matches(in: text, range: range) {
                if let swiftRange = Range(match.range, in: text) {
                    found.append(String(text[swiftRange]))
                }
            }
        }
        var seen = Set<String>()
        return found
            .map { $0.replacingOccurrences(of: "\\/", with: "/") }
            .filter { url in
                let lower = url.lowercased()
                guard audioHints.contains(where: { lower.contains($0) }) else { return false }
                // NetEase's public placeholder answers with a redirect, not a file.
                if lower.contains("music.163.com/song/media/outer") { return false }
                guard seen.insert(lower).inserted else { return false }
                return true
            }
    }

    private static func collect(_ value: Any, into found: inout [String]) {
        switch value {
        case let text as String:
            if text.hasPrefix("http") { found.append(text) }
        case let array as [Any]:
            for item in array { collect(item, into: &found) }
        case let dictionary as [String: Any]:
            for item in dictionary.values { collect(item, into: &found) }
        default:
            break
        }
    }

    // MARK: - Verifying the file

    /// Streams below this are previews or stubs, not the track.
    private static let minimumBitrate: Double = 64_000

    /// Asks for the first two kilobytes: enough for the headers, cheap enough
    /// to run for every candidate.
    private static func probe(_ address: String, query: UnblockQuery) async -> UnblockStream? {
        let text = address.replacingOccurrences(of: "http://", with: "https://")
        guard let url = URL(string: text) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("bytes=0-2047", forHTTPHeaderField: "Range")
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200 || http.statusCode == 206, !data.isEmpty else { return nil }
        let type = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        let isAudio = type.contains("audio") || type.contains("octet-stream") || type.contains("mpegurl")
            || url.pathExtension.lowercased() == "flac"
        guard isAudio else { return nil }
        let total = byteCount(http: http)
        let seconds = Double(query.durationMS) / 1000
        guard seconds > 0 else { return nil }
        if let total {
            let bitrate = total * 8 / seconds
            if bitrate < minimumBitrate { return nil }
            let served: AudioQuality
            if url.pathExtension.lowercased() == "flac" || type.contains("flac") {
                served = .lossless
            } else {
                served = AudioQualityCheck.lossyTier(bitrate: bitrate * 0.95) ?? .standard
            }
            let title = AudioQualityOption.unifiedTitle(quality: served, reportedBitrate: nil,
                                                        byteCount: total, durationSeconds: seconds)
            return UnblockStream(url: url, quality: served, bitrate: Int(bitrate), title: title)
        }
        let served: AudioQuality = url.pathExtension.lowercased() == "flac" ? .lossless : .standard
        return UnblockStream(url: url, quality: served, bitrate: nil,
                             title: AudioQualityOption.unifiedTitle(quality: served))
    }

    /// Full length from `Content-Length` or the `Content-Range` total.
    private static func byteCount(http: HTTPURLResponse) -> Double? {
        if let range = http.value(forHTTPHeaderField: "Content-Range"),
           let total = range.split(separator: "/").last, let value = Double(total), value > 0 {
            return value
        }
        if let length = http.value(forHTTPHeaderField: "Content-Length"), let value = Double(length), value > 8192 {
            return value
        }
        return nil
    }

    // MARK: - The table

    private static let wyLevels = ["lossless", "flac", "hires", "exhigh", "320", "standard"]
    private static let txLevels = ["lossless", "flac", "hires", "320", "exhigh", "standard"]
    private static let kgLevels = ["lossless", "flac", "320", "high", "standard"]
    private static let kwLevels = ["flac", "lossless", "320", "high", "standard"]

    /// Every service the project lists, alive or not. Order is the order it
    /// uses, with the ones known to answer today first.
    static let endpoints: [ParseEndpoint] = [
        // MARK: NetEase
        .init("haitang-wy", .wy, "https://music.haitangw.cc/music/wy_song_kw.php?id={id}&level={level}&type=json", levels: wyLevels),
        .init("haitang-net-wy", .wy, "https://musicapi.haitangw.net/music/wy_song_kw.php?id={id}&level={level}&type=json", levels: wyLevels),
        .init("haitang-wy-php", .wy, "https://musicapi.haitangw.net/music/wy.php?id={id}&level={level}&type=json", levels: wyLevels),
        .init("ceseet", .wy, "https://m-api.ceseet.me/url/wy/{id}/hires", levels: wyLevels),
        .init("bugpk", .wy, "https://api.bugpk.com/api/163_music?ids={id}&level={level}&type=json", levels: wyLevels),
        .init("xunhuisi-wy", .wy, "https://api.xunhuisi.store/API/NetEase/Song.php?id={id}&type=json", levels: wyLevels),
        .init("gdstudio", .wy, "https://music-api.gdstudio.xyz/api.php?types=url&id={id}&source=netease&br=999", levels: wyLevels),
        .init("rxtool", .wy, "https://api.rxtool.top/api/meteasecloudmusic.php?id={id}&level={level}", levels: wyLevels),
        .init("bileizhen", .wy, "https://api.bileizhen.top/api/netease?id={id}&level={level}", levels: wyLevels),
        .init("byfuns", .wy, "https://api.byfuns.top/1/?id={id}&level={level}", levels: wyLevels),
        .init("chksz", .wy, "https://api.chksz.com/api/163_music?id={id}&level={level}", levels: wyLevels),
        .init("s0o1", .wy, "https://api.s0o1.com/API/wyy_music/?id={id}&yz=7", levels: wyLevels),
        .init("xingmian", .wy, "https://api.xingmian.bbroot.com/API/netease_music_api.php?id={id}&quality={level}&apikey=", levels: wyLevels),
        .init("xunjinlu", .wy, "https://api.xunjinlu.fun/apis/wymusic?action=song&id={id}&key=", levels: wyLevels),
        .init("xcvts", .wy, "https://api.xcvts.cn/api/music/163music?apiKey=&id={id}&br=999000", levels: wyLevels),
        .init("yutangxiaowu", .wy, "https://api.yutangxiaowu.cn/api/music/Song_V1?url={id}&level={level}&type=json", levels: wyLevels),
        .init("coco", .wy, "https://cocodownloader.markqq.com/api/url?id={id}&provider=netease&quality=jymaster", levels: wyLevels),
        .init("vincentzyu", .wy, "http://xwl.vincentzyu233.cn:51217/v2/music/netease?id={id}&quality=9", levels: wyLevels),

        // MARK: QQ Music
        .init("vkeys", .tx, "https://api.vkeys.cn/music/tencent/song/link?mid={id}&quality={level}", levels: ["1", "2", "9", "3"]),
        .init("xunhuisi-tx", .tx, "https://api.xunhuisi.store/API/QQMusic/Song.php?mid={id}&type=json", levels: txLevels),
        .init("s01s", .tx, "https://tang.api.s01s.cn/music_open_api.php?mid={id}", levels: txLevels),
        .init("hk0", .tx, "https://api.hk0.cc/api/qqmusic?mid={id}", levels: txLevels),
        .init("yutangxiaowu-tx", .tx, "https://api.yutangxiaowu.cn/api/v1/qqmusic/music?songmid={id}", levels: txLevels),
        .init("lpz", .tx, "https://lpz.chatc.vip/apiqq.php?songmid={id}&type=json&br=1", levels: txLevels),
        .init("chksz-tx", .tx, "https://api.chksz.com/api/qq_music?mid={id}&size=master", levels: txLevels),
        .init("317ak-tx", .tx, "https://api.317ak.com/api/yinyue/qqyinyue?ckey=&i={id}&br={level}&type=json&lrc=1", levels: txLevels),
        .init("nki", .tx, "https://api.nki.pw/API/music_open_api.php?mid={id}&apikey=", levels: txLevels),
        .init("xingmian-tx", .tx, "https://api.xingmian.bbroot.com/API/qqmusicparse.php?id={id}&apikey=", levels: txLevels),
        .init("xcvts-tx", .tx, "https://api.xcvts.cn/api/music/qq?apiKey=&mid={id}&type={level}", levels: txLevels),
        .init("lxmusicapi-tx", .tx, "https://lxmusicapi.onrender.com/url/tx/{id}/{level}", levels: txLevels),
        .init("meting-tx", .tx, "https://qqovo.top/api/meting?server=tencent&type=url&id={id}&quality=lossless", levels: txLevels),
        .init("meting-mikus", .tx, "https://meting.mikus.ink/api?server=tencent&type=url&id={id}", levels: txLevels),

        // MARK: KuGou
        .init("haitang-kg", .kg, "https://music.haitangw.cc/kgqq/kg.php?type=json&id={id}&level={level}", levels: kgLevels),
        .init("haitang-net-kg", .kg, "https://musicapi.haitangw.net/kgqq/kg.php?type=json&id={id}&level={level}", levels: kgLevels),
        .init("baka", .kg, "https://api.baka.plus/meting/?server=kugou&type=url&id={id}&br=2000", levels: kgLevels),
        .init("chksz-kg", .kg, "https://api.chksz.com/api/kugou_music?id={id}&size=master", levels: kgLevels),
        .init("coco-kg", .kg, "https://cocodownloader.markqq.com/api/url?id={id}&provider=kugou", levels: kgLevels),
        .init("317ak-kg", .kg, "https://api.317ak.com/api/yinyue/kugougl?ckey=&i={id}&br={level}&type=json&lrc=1", levels: kgLevels),
        .init("meting-kg", .kg, "https://qqovo.top/api/meting?server=kugou&type=url&id={id}&quality=lossless", levels: kgLevels),
        .init("xianyu-kg", .kg, "https://apii.xianyuw.cn/api/v1/kugou-music-search?id={id}&key=", levels: kgLevels),
        // KuGou's own tracker is unsigned in the table and handled separately below.

        // MARK: Kuwo
        .init("nxinxz", .kw, "http://music.nxinxz.com/kw.php?id={id}&level={level}&type=json", levels: kwLevels),
        .init("haitang-kw", .kw, "https://musicapi.haitangw.net/music/kw.php?id={id}&level={level}&type=json", levels: kwLevels),
        .init("haitang-cc-kw", .kw, "https://music.haitangw.cc/music/kw.php?id={id}&level={level}&type=json", levels: kwLevels),
        .init("006lp", .kw, "http://kw.006lp.ccwu.cc:7119/api/song?id={id}&level=lossless&stream=0", levels: kwLevels),
        .init("gdstudio-kw", .kw, "https://music-api.gdstudio.xyz/api.php?types=url&id={id}&source=kuwo&br=999", levels: kwLevels),
        .init("lxmusicapi-kw", .kw, "https://lxmusicapi.onrender.com/url/kw/{id}/flac", levels: kwLevels),
    ]
}

/// Kuwo's public search needs no account; used only to translate a track into
/// the rid the Kuwo endpoints expect.
actor KuwoSongLookup {
    static let shared = KuwoSongLookup()
    private static let lifetime: TimeInterval = 10 * 60
    private var entries: [UnblockQuery: (expiry: Date, rid: Int?)] = [:]

    func rid(for query: UnblockQuery) async -> Int? {
        let now = Date()
        if let entry = entries[query], entry.expiry > now { return entry.rid }
        let rid = await search(query)
        if entries.count > 300 { entries = entries.filter { $0.value.expiry > now } }
        entries[query] = (now.addingTimeInterval(Self.lifetime), rid)
        return rid
    }

    private func search(_ query: UnblockQuery) async -> Int? {
        var components = URLComponents(string: "http://search.kuwo.cn/r.s")!
        components.queryItems = [
            .init(name: "client", value: "kt"),
            .init(name: "all", value: query.keyword),
            .init(name: "pn", value: "0"),
            .init(name: "rn", value: "10"),
            .init(name: "vipver", value: "1"),
            .init(name: "ft", value: "music"),
            .init(name: "rformat", value: "json"),
            .init(name: "encoding", value: "utf8"),
        ]
        guard let url = components.url,
              let data = try? await AudioSourceClient.shared.data(from: url, source: .parsePool,
                                                                   operation: "kuwo-search"),
              let text = String(data: data, encoding: .utf8) else { return nil }
        // The answer is JavaScript-flavoured JSON: single quotes, entities.
        var candidates: [UnblockCandidate<Int>] = []
        let entries = text.components(separatedBy: "{'AARTIST'").dropFirst()
        for entry in entries {
            guard let name = Self.field("SONGNAME", in: entry),
                  let artist = Self.field("ARTIST", in: entry),
                  let ridText = Self.field("DC_TARGETID", in: entry), let rid = Int(ridText) else { continue }
            let duration = Self.field("DURATION", in: entry).flatMap(Int.init).map { $0 * 1000 } ?? 0
            candidates.append(UnblockCandidate(title: Self.decode(name), artist: Self.decode(artist),
                                               album: "", durationMS: duration, payload: rid))
        }
        let scored = candidates.compactMap { candidate -> (Int, Double)? in
            guard let score = AudioSourceTrackMatcher.score(query, candidate) else { return nil }
            return (candidate.payload, score)
        }
        return scored.max { $0.1 < $1.1 }?.0
    }

    private static func field(_ name: String, in entry: String) -> String? {
        guard let range = entry.range(of: "'\(name)':'") else { return nil }
        let rest = entry[range.upperBound...]
        guard let end = rest.firstIndex(of: "'") else { return nil }
        return String(rest[rest.startIndex..<end])
    }

    private static func decode(_ text: String) -> String {
        text.replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespaces)
    }
}
