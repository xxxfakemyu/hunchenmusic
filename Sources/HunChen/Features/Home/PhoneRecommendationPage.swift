import SwiftUI

/// 「推荐」手机页：参照截图的纵向结构——
/// 每个音源一张大推荐卡 → 歌单拼图网格 → 听歌模式格子。
struct PhoneRecommendationPage: View {
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared
    private let player = PlayerService.shared

    private var playlists: [PlaylistSummary] {
        let current = store.snapshot(for: account.provider)?.playlists ?? []
        let source = current.isEmpty ? account.userPlaylists : current
        return source.filter { !$0.isLikedSongsList }.sorted { $0.trackCount > $1.trackCount }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HomePlatformRecommendationCards()

            if !playlists.isEmpty {
                mosaic
            }

            listeningModes
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 48)
    }

    // MARK: - 歌单拼图

    private var mosaic: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                  alignment: .leading, spacing: 12) {
            ForEach(playlists.prefix(6)) { playlist in
                Button {
                    openDestination(.playlist(playlist.id))
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        CachedAsyncImage(url: URL(string: playlist.coverURL ?? "")) {
                            Color.primary.opacity(0.08)
                        }
                        .aspectRatio(contentMode: .fill)

                        LinearGradient(colors: [.clear, .black.opacity(0.72)],
                                       startPoint: .center, endPoint: .bottom)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(playlist.name)
                                .appFont(size: 17, weight: .bold)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(playlist.trackCount) 首歌曲")
                                .appFont(size: 12)
                                .foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1)
                        }
                        .padding(12)
                    }
                    .frame(height: 176)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 听歌模式

    private var listeningModes: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.system(size: 15, weight: .semibold))
                Text("听歌模式")
                    .appFont(size: 20, weight: .bold)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                      spacing: 10) {
                ForEach(Self.modes, id: \.title) { mode in
                    modeTile(mode)
                }
            }
        }
    }

    private func modeTile(_ mode: ListeningMode) -> some View {
        Button {
            play(mode)
        } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: mode.colors, startPoint: .topLeading, endPoint: .bottomTrailing)

                Image(systemName: mode.symbol)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

                Text(mode.title)
                    .appFont(size: 12, weight: .semibold)
                    .foregroundStyle(.white)
                    .padding(8)
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func play(_ mode: ListeningMode) {
        let scene = QishuiListeningScene.preferences.first { $0.title == mode.title }
            ?? QishuiListeningScene.defaultRecommendation
        if account.provider == .qishui {
            player.playQishuiScene(scene)
            return
        }
        Task {
            await account.changeProvider(.qishui)
            try? await Task.sleep(nanoseconds: 500_000_000)
            await MainActor.run { player.playQishuiScene(scene) }
        }
    }

    struct ListeningMode: Hashable {
        let title: String
        let symbol: String
        let colors: [Color]
    }

    static let modes: [ListeningMode] = [
        .init(title: "默认推荐", symbol: "music.note", colors: [.green, Color(red: 0.1, green: 0.5, blue: 0.25)]),
        .init(title: "深夜 EMO", symbol: "cloud.moon", colors: [Color(red: 0.2, green: 0.25, blue: 0.6), Color(red: 0.35, green: 0.2, blue: 0.55)]),
        .init(title: "DJ 模式", symbol: "waveform.path", colors: [Color(red: 0.45, green: 0.25, blue: 0.85), Color(red: 0.2, green: 0.35, blue: 0.8)]),
        .init(title: "快乐", symbol: "face.smiling", colors: [.orange, Color(red: 0.85, green: 0.35, blue: 0.1)]),
        .init(title: "熟悉模式", symbol: "heart", colors: [Color(red: 0.75, green: 0.2, blue: 0.3), Color(red: 0.45, green: 0.1, blue: 0.2)]),
        .init(title: "动感健身", symbol: "figure.run", colors: [Color(red: 0.8, green: 0.2, blue: 0.2), Color(red: 0.6, green: 0.1, blue: 0.1)]),
        .init(title: "助眠模式", symbol: "moon.zzz", colors: [Color(red: 0.15, green: 0.35, blue: 0.55), Color(red: 0.1, green: 0.2, blue: 0.4)]),
        .init(title: "电音", symbol: "bolt", colors: [Color(red: 0.1, green: 0.35, blue: 0.9), Color(red: 0.25, green: 0.2, blue: 0.7)])
    ]
}
