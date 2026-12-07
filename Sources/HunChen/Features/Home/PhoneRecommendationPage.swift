import SwiftUI

/// 「推荐」手机页：音源大卡 → 每个平台自己的推荐歌单（横向每屏三张）
/// → 听歌模式格子。
struct PhoneRecommendationPage: View {
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared
    private let player = PlayerService.shared
    @State private var switching: MusicProvider?

    private var providers: [MusicProvider] {
        let logged = Set(manager.accounts.map(\.provider))
        return MusicProvider.allCases.filter { logged.contains($0) || store.snapshot(for: $0) != nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HomePlatformRecommendationCards()

            ForEach(providers, id: \.rawValue) { provider in
                playlistSection(provider)
            }

            listeningModes
        }
        .padding(.vertical, 4)
        .padding(.bottom, 48)
    }

    // MARK: - 平台推荐歌单

    private func playlistSection(_ provider: MusicProvider) -> some View {
        let recommended = store.snapshot(for: provider)?.recommended ?? []
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("\(provider.shortName) · 推荐歌单")
                    .appFont(size: 19, weight: .bold)
                if switching == provider { ProgressView().scaleEffect(0.8) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)

            if recommended.isEmpty {
                Text("切到 \(provider.shortName) 刷新一次后显示它的推荐")
                    .appFont(size: 12)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(recommended.prefix(12)) { playlist in
                            Button {
                                open(playlist, provider: provider)
                            } label: {
                                CoverCardBody(coverURL: URL(string: playlist.coverURL ?? ""),
                                              playlistID: playlist.id,
                                              title: playlist.name,
                                              subtitle: playlist.copywriter?.isEmpty == false ? playlist.copywriter! : "\(playlist.playCount) 次播放",
                                              size: 112,
                                              cornerRadius: 12)
                                    .frame(width: 112)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func open(_ playlist: PlaylistSummary, provider: MusicProvider) {
        if account.provider == provider || provider.canonical == account.provider.canonical {
            openDestination(.playlist(playlist.id))
            return
        }
        switching = provider
        Task {
            await account.changeProvider(provider)
            try? await Task.sleep(nanoseconds: 500_000_000)
            await MainActor.run {
                switching = nil
                openDestination(.playlist(playlist.id))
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
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Self.modes, id: \.title) { mode in
                        modeTile(mode)
                    }
                }
                .padding(.horizontal, 16)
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
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

                Text(mode.title)
                    .appFont(size: 12, weight: .semibold)
                    .foregroundStyle(.white)
                    .padding(8)
            }
            .frame(width: 84, height: 84)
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
