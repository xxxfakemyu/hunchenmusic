import SwiftUI

/// 每个已登录平台在本地留一份歌单快照，「音乐库」与「推荐」按平台分区展示。
struct PlatformLibrarySnapshot: Codable {
    var providerRaw: String
    var nickname: String
    var avatarURL: String?
    var playlists: [PlaylistSummary]
    var recommended: [PlaylistSummary]?
    var updatedAt: Date

    var provider: MusicProvider? { MusicProvider(rawValue: providerRaw) }
}

@MainActor
final class PlatformLibrarySnapshotStore: ObservableObject {
    static let shared = PlatformLibrarySnapshotStore()

    @Published private(set) var snapshots: [String: PlatformLibrarySnapshot] = [:]
    private var loaded = false

    private var fileURL: URL {
        HunChenPaths.applicationSupport.appendingPathComponent("platform-library.json")
    }

    private init() {}

    func snapshot(for provider: MusicProvider) -> PlatformLibrarySnapshot? {
        loadIfNeeded()
        return snapshots[provider.rawValue]
    }

    var availableProviders: [MusicProvider] {
        loadIfNeeded()
        return MusicProvider.allCases.filter { snapshots[$0.rawValue] != nil }
    }

    func recordRecommendations(provider: MusicProvider, playlists: [PlaylistSummary]) {
        guard !playlists.isEmpty else { return }
        loadIfNeeded()
        var snap = snapshots[provider.rawValue]
            ?? PlatformLibrarySnapshot(providerRaw: provider.rawValue, nickname: provider.name,
                                       avatarURL: nil, playlists: [], recommended: nil, updatedAt: .now)
        snap.recommended = playlists
        snapshots[provider.rawValue] = snap
        save()
    }

    func record(provider: MusicProvider, nickname: String, avatarURL: String?, playlists: [PlaylistSummary]) {
        guard !playlists.isEmpty else { return }
        loadIfNeeded()
        var snap = snapshots[provider.rawValue]
            ?? PlatformLibrarySnapshot(providerRaw: provider.rawValue, nickname: nickname,
                                       avatarURL: avatarURL, playlists: [], recommended: nil, updatedAt: .now)
        snap.nickname = nickname
        snap.avatarURL = avatarURL
        snap.playlists = playlists
        snap.updatedAt = .now
        snapshots[provider.rawValue] = snap
        save()
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode([PlatformLibrarySnapshot].self, from: data) else { return }
        snapshots = Dictionary(uniqueKeysWithValues: list.map { ($0.providerRaw, $0) })
    }

    private func save() {
        let list = snapshots.values.sorted { $0.providerRaw < $1.providerRaw }
        guard let data = try? JSONEncoder().encode(Array(list)) else { return }
        try? FileManager.default.createDirectory(at: HunChenPaths.applicationSupport,
                                                 withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}

extension MusicProvider {
    /// 平台主题色，用于推荐大卡渐变。
    var brandColors: [Color] {
        switch self {
        case .netease: return [Color(red: 0.93, green: 0.25, blue: 0.30), Color(red: 0.72, green: 0.12, blue: 0.24)]
        case .qq: return [Color(red: 0.42, green: 0.78, blue: 0.45), Color(red: 0.18, green: 0.55, blue: 0.45)]
        case .kugou, .kugouConcept: return [Color(red: 0.25, green: 0.55, blue: 0.95), Color(red: 0.12, green: 0.32, blue: 0.78)]
        case .qishui: return [Color(red: 0.38, green: 0.86, blue: 0.72), Color(red: 0.16, green: 0.62, blue: 0.60)]
        }
    }

    var shortName: String {
        switch self {
        case .netease: return "网易云"
        case .qq: return "QQ 音乐"
        case .kugou: return "酷狗"
        case .kugouConcept: return "酷狗概念"
        case .qishui: return "汽水音乐"
        }
    }
}
