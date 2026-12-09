import SwiftUI

/// 「专属精选推荐」：每个已登录音源一张大卡，文案是音乐推荐本身，
/// 不是某个歌单的名字。
struct HomePlatformRecommendationCards: View {
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openLogin) private var openLogin
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared
    @State private var switching: MusicProvider?

    private var providers: [MusicProvider] { MusicProvider.allCases }

    private func isLogged(_ provider: MusicProvider) -> Bool {
        if account.provider == provider, account.isLoggedIn { return true }
        return manager.accounts.contains { $0.provider == provider }
    }

    var body: some View {
        if !providers.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("专属精选推荐")
                    .appFont(size: 21, weight: .bold)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(providers, id: \.rawValue) { provider in
                            card(provider)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func card(_ provider: MusicProvider) -> some View {
        Button {
            guard isLogged(provider) else {
                Task {
                    try? await manager.activateProvider(provider, preservingPlayback: true)
                    openLogin()
                }
                return
            }
            if account.provider == provider || provider.canonical == account.provider.canonical {
                openDestination(.homeRecommendation(.discovery(.playlists)))
                return
            }
            switching = provider
            Task {
                try? await manager.activateProvider(provider, preservingPlayback: true)
                switching = nil
                // 一次点击就进推荐页，不用切完再点第二下。
                openDestination(.homeRecommendation(.discovery(.playlists)))
            }
        } label: {
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: provider.brandColors, startPoint: .topLeading, endPoint: .bottomTrailing)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 5) {
                        Image(systemName: "music.note")
                            .font(.system(size: 11, weight: .bold))
                        Text(provider.badgeName)
                            .appFont(size: 13, weight: .semibold)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.white.opacity(0.18)))

                    Spacer(minLength: 12)

                    Text(provider.recommendationTitle)
                        .appFont(size: 26, weight: .bold)
                        .foregroundStyle(.white)

                    Spacer(minLength: 12)

                    Text(isLogged(provider) ? provider.recommendationCaption : "未登录\n点此登录这个音源")
                        .appFont(size: 12)
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(2)
                }
                .foregroundStyle(.white)
                .padding(14)
                .opacity(isLogged(provider) ? 1 : 0.62)

                if switching == provider {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
            }
            .frame(width: 186, height: 264)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

extension MusicProvider {
    var badgeName: String {
        switch self {
        case .netease: return "网易云"
        case .qq: return "QQ 音乐"
        case .kugou, .kugouConcept: return "酷狗"
        case .qishui: return "汽水"
        }
    }

    var recommendationTitle: String {
        switch self {
        case .netease: return "网易云推荐"
        case .qq: return "每日推荐"
        case .kugou, .kugouConcept: return "酷狗推荐"
        case .qishui: return "汽水推荐"
        }
    }

    var recommendationCaption: String {
        switch self {
        case .netease, .qq, .kugou, .kugouConcept: return "专属推荐\n根据你的口味，一首接一首"
        case .qishui: return "连续推荐\n根据你的口味，一首接一首"
        }
    }
}
