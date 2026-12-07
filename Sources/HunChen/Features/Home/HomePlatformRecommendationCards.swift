import SwiftUI

/// 「推荐」顶部的每个音源一张大卡，点谁就切到谁的推荐。
struct HomePlatformRecommendationCards: View {
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared
    @State private var switching: MusicProvider?

    private var providers: [MusicProvider] {
        let logged = Set(manager.accounts.map(\.provider))
        return MusicProvider.allCases.filter { logged.contains($0) || store.snapshot(for: $0) != nil }
    }

    var body: some View {
        if !providers.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("专属精选推荐")
                    .appFont(size: 15, weight: .semibold)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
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
            guard account.provider != provider else { return }
            switching = provider
            Task {
                await account.changeProvider(provider)
                await MainActor.run { switching = nil }
            }
        } label: {
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: provider.brandColors, startPoint: .topLeading, endPoint: .bottomTrailing)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "music.note")
                            .appFont(size: 10, weight: .bold)
                        Text(provider.shortName)
                            .appFont(size: 12, weight: .semibold)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.white.opacity(0.22)))

                    Spacer(minLength: 0)

                    Text("\(provider.shortName)推荐")
                        .appFont(size: 22, weight: .bold)
                        .foregroundStyle(.white)
                    Text(store.snapshot(for: provider)?.playlists.first?.name ?? "根据你的口味，一首接一首")
                        .appFont(size: 12)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(14)

                if switching == provider {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
            }
            .frame(width: 250, height: 158)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
