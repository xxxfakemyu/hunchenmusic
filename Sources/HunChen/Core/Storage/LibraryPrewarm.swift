import Foundation

/// 「我的」歌单在启动后按本地快照全部预取一遍：点开时先读快照，立即出内容，
/// 再交给 `PlaylistContent` 在后台静默刷新。
@MainActor
final class LibraryPrewarm {
    static let shared = LibraryPrewarm()

    /// 已经完整的快照在这一段时间内不再重拉，避免每次冷启动都把几十个歌单全过一遍。
    private let freshWindow: TimeInterval = 30 * 60
    private var runTask: Task<Void, Never>?
    private var running = Set<Int>()

    private init() {}

    func start(delay: TimeInterval = 2) {
        guard runTask == nil else { return }
        runTask = Task { [weak self] in
            defer { self?.runTask = nil }
            try? await Task.sleep(until: .now + .seconds(delay), clock: .continuous)
            guard !Task.isCancelled else { return }
            await self?.run()
        }
    }

    private func run() async {
        // 快照要先有；没有账号 scope 就没法写缓存，等下次启动。
        guard let scope = AccountStore.shared.offlineScope else { return }
        let provider = MusicProviderContext.shared.current
        guard let snapshot = PlatformLibrarySnapshotStore.shared.snapshot(for: provider),
              !snapshot.playlists.isEmpty else { return }

        for playlist in snapshot.playlists {
            guard !Task.isCancelled else { return }
            await prewarm(playlist, scope: scope)
            // 让出一点时间给前台：预取是后台的事，不该把点开歌单的请求挤在后面。
            try? await Task.sleep(until: .now + .milliseconds(60), clock: .continuous)
        }
    }

    private func prewarm(_ playlist: PlaylistSummary, scope: String) async {
        guard !running.contains(playlist.id) else { return }
        running.insert(playlist.id)
        defer { running.remove(playlist.id) }

        let saved = await PlaylistSnapshotStore.shared.load(id: playlist.id, scope: scope)
        if let saved, saved.isComplete, !saved.needsBackgroundRefresh(summary: playlist),
           Date().timeIntervalSince(saved.savedAt) < freshWindow {
            await warmCover(playlist)
            return
        }
        // 后台预取不抢正在进行的刷新；拿不到令牌说明别处已经在拉同一份。
        guard let token = await PlaylistSnapshotStore.shared.beginRefresh(id: playlist.id, scope: scope, background: true) else {
            await warmCover(playlist)
            return
        }
        defer {
            Task { await PlaylistSnapshotStore.shared.finishRefresh(id: playlist.id, scope: scope, token: token) }
        }
        do {
            let response = try await PlatformMusicAPI.shared.playlistDetail(id: playlist.id)
            try Task.checkCancellation()
            let privileges = Dictionary((response.privileges ?? []).map { ($0.id, $0) },
                                        uniquingKeysWith: { first, _ in first })
            try await PlaylistSnapshotStore.shared.save(
                .init(detail: response.playlist, privileges: privileges),
                scope: scope, token: token
            )
        } catch {
            // 预取失败就留着旧快照，用户点开时照常走前台刷新。
        }
        await warmCover(playlist)
    }

    private func warmCover(_ playlist: PlaylistSummary) async {
        guard let text = playlist.coverURL, let url = URL(string: text) else { return }
        _ = await ImageCache.shared.image(for: url)
    }
}
