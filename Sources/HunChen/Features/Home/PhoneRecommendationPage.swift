import SwiftUI

/// 「推荐」手机页：音源大卡，下面一个按行铺三张、整页纵向滚动的
/// 推荐歌单网格，里面汇总所有已登录音源的推荐歌单。
struct PhoneRecommendationPage: View {
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @State private var switching: MusicProvider?

    private var providers: [MusicProvider] {
        let logged = Set(manager.accounts.map(\.provider))
        return MusicProvider.allCases.filter { logged.contains($0) || store.snapshot(for: $0) != nil }
    }

    private struct Item: Identifiable {
        let playlist: PlaylistSummary
        let provider: MusicProvider
        var id: String { "\(provider.rawValue)-\(playlist.id)" }
    }

    private var items: [Item] {
        providers.flatMap { provider in
            (store.snapshot(for: provider)?.recommended ?? []).map { Item(playlist: $0, provider: provider) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HomePlatformRecommendationCards()

            VStack(alignment: .leading, spacing: 12) {
                Text("推荐歌单")
                    .appFont(size: 20, weight: .bold)
                    .padding(.horizontal, 16)

                if items.isEmpty {
                    Text("切到各音源刷新一次，它们的推荐歌单会汇总到这里")
                        .appFont(size: 12)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHGrid(rows: Array(repeating: GridItem(.fixed(188), spacing: 14, alignment: .top), count: 3),
                                  alignment: .top, spacing: 12) {
                            ForEach(items) { item in
                                card(item)
                                    .frame(width: 108)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .padding(.bottom, 48)
    }

    private func card(_ item: Item) -> some View {
        Button {
            open(item)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    CachedAsyncImage(url: URL(string: item.playlist.coverURL ?? "")) {
                        Color.primary.opacity(0.08)
                    }
                    .aspectRatio(1, contentMode: .fill)

                    Text(item.provider.badgeName)
                        .appFont(size: 10, weight: .semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.black.opacity(0.35)))
                        .padding(6)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text(item.playlist.name)
                    .appFont(size: 13, weight: .medium)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(item.playlist.trackCount) 首歌曲")
                    .appFont(size: 11)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    private func open(_ item: Item) {
        let same = account.provider == item.provider || item.provider.canonical == account.provider.canonical
        if same {
            openDestination(.playlist(item.playlist.id))
            return
        }
        switching = item.provider
        Task {
            try? await manager.activateProvider(item.provider, preservingPlayback: true)
            try? await Task.sleep(nanoseconds: 100_000_000)
            await MainActor.run {
                switching = nil
                openDestination(.playlist(item.playlist.id))
            }
        }
    }
}
