import Foundation
import SwiftUI

/// 累计听歌时长：按播放器真的在放的时间累加，任何音源都算。
/// 存 UserDefaults，杀掉重开继续长，不依赖某个平台的接口。
@MainActor
final class ListeningTimeStore: ObservableObject {
    static let shared = ListeningTimeStore()

    /// 网易云账号累计听歌（按它给的首数折算成时长），作为历史基数。
    @Published private(set) var neteaseBase: Double
    @Published private(set) var seconds: Double
    /// 分音源记账，网易云跑的时候单独记一份，方便以后跟账号数据对齐。
    private var perProvider: [String: Double]
    private var lastSample: Date?
    private let defaults = UserDefaults.standard

    private init() {
        neteaseBase = defaults.double(forKey: "stats.listenNeteaseBase")
        seconds = defaults.double(forKey: "stats.listenSeconds")
        perProvider = (defaults.dictionary(forKey: "stats.listenPerProvider") as? [String: Double]) ?? [:]
    }

    /// 在主线程每隔两秒采一次播放状态。
    func monitor(player: PlayerService) async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2))
            await refreshNeteaseBase()
            guard player.isPlaying else {
                lastSample = nil
                flush()
                continue
            }
            // 首拍算 2 秒，之后按真实间隔补，锁屏醒来不会把空档塞进去。
            let delta = min(lastSample.map { Date().timeIntervalSince($0) } ?? 2, 20)
            lastSample = Date()
            record(delta, provider: player.currentTrack?.platformSong?.source)
        }
    }

    private func record(_ delta: Double, provider: ProviderSongSource?) {
        guard delta > 0 else { return }
        seconds += delta
        let key = provider.map(Self.key(for:)) ?? "unknown"
        perProvider[key, default: 0] += delta
        if Int(seconds) % 30 == 0 { flush() }
    }

    /// 网易云没直接给总时长，只给「累计听歌 X 首」；按一首 3 分半折算，当作基数。
    private var lastBaseRefresh: Date?

    func refreshNeteaseBase() async {
        if let lastBaseRefresh, Date().timeIntervalSince(lastBaseRefresh) < 3600 { return }
        guard MusicProviderContext.shared.current == .netease,
              let uid = AccountStore.shared.profile?.userId else { return }
        guard let detail = try? await NeteaseAPI.userDetail(uid: uid),
              let songs = detail.listenSongs else { return }
        lastBaseRefresh = Date()
        let base = Double(songs) * 210
        guard abs(base - neteaseBase) > 60 else { return }
        neteaseBase = base
        defaults.set(base, forKey: "stats.listenNeteaseBase")
    }

    private func flush() {
        defaults.set(seconds, forKey: "stats.listenSeconds")
        defaults.set(perProvider, forKey: "stats.listenPerProvider")
    }

    private static func key(for source: ProviderSongSource) -> String {
        switch source {
        case .netease: return "netease"
        case .qq: return "qq"
        case .kugou: return "kugou"
        case .qishui: return "qishui"
        }
    }

    private var manualBase: Double {
        UserDefaults.standard.double(forKey: "stats.listenManualHours") * 3600
    }

    var total: Double { seconds + max(neteaseBase, manualBase) }
    var formatted: String { Self.format(total) }

    static func format(_ seconds: Double) -> String {
        guard seconds >= 60 else { return "不到 1 分钟" }
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 { return minutes > 0 ? "\(hours) 小时 \(minutes) 分" : "\(hours) 小时" }
        return "\(minutes) 分钟"
    }
}
