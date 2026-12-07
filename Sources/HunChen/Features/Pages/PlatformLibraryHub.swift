import SwiftUI

/// 「音乐库」：按平台分段，每段是该平台自己的头像、昵称与歌单。
struct PlatformLibraryHub: View {
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared

    @State private var switchingProvider: MusicProvider?

    private var providers: [MusicProvider] {
        let logged = Set(manager.accounts.map(\.provider))
        let withSnapshot = store.availableProviders
        return MusicProvider.allCases.filter { logged.contains($0) || withSnapshot.contains($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            hero

            ForEach(providers, id: \.rawValue) { provider in
                platformSection(provider)
            }

            if providers.isEmpty {
                emptyState
            }
        }
    }

    // MARK: - 顶部账号

    private var hero: some View {
        HStack(alignment: .center, spacing: 14) {
            avatar(url: account.profile?.avatarUrl, size: 62)
                .overlay(Circle().strokeBorder(.primary.opacity(0.08)))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "music.note")
                        .appFont(size: 11, weight: .semibold)
                    Text(account.provider.shortName)
                        .appFont(size: 12, weight: .semibold)
                }
                .foregroundStyle(.secondary)

                Text(account.profile?.nickname ?? "未登录")
                    .appFont(size: 24, weight: .bold)
                    .lineLimit(1)

                HStack(spacing: 10) {
                    circleAction("icloud", "云盘") { openDestination(.cloud) }
                    circleAction("clock.arrow.circlepath", "最近") { openDestination(.recents) }
                    circleAction("arrow.down.to.line", "下载") { openDestination(.downloaded) }
                    circleAction("square.grid.2x2", "收藏") { openDestination(.collections) }
                }
                .padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
    }

    private func circleAction(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .appFont(size: 13, weight: .medium)
                .foregroundStyle(.primary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    // MARK: - 平台分段

    private func platformSection(_ provider: MusicProvider) -> some View {
        let snapshot = store.snapshot(for: provider)
        let playlists = (snapshot?.playlists ?? []).filter { !$0.isLikedSongsList || $0.trackCount > 0 }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                avatar(url: snapshot?.avatarURL ?? (provider == account.provider ? account.profile?.avatarUrl : nil), size: 28)
                Text(provider.shortName)
                    .appFont(size: 17, weight: .semibold)
                Text(">\(playlists.count)")
                    .appFont(size: 12)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if playlists.isEmpty {
                    Text("刷新一次后显示")
                        .appFont(size: 11)
                        .foregroundStyle(.tertiary)
                }
            }

            if playlists.isEmpty {
                Button {
                    switchTo(provider)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("切到\(provider.shortName)拉取歌单")
                    }
                    .appFont(size: 13, weight: .medium)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.primary.opacity(0.06)))
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(playlists.prefix(9)) { playlist in
                            Button {
                                open(playlist, in: provider)
                            } label: {
                                CoverCardBody(coverURL: URL(string: playlist.coverURL ?? ""),
                                              playlistID: playlist.id,
                                              title: playlist.name,
                                              subtitle: "\(playlist.trackCount) 首歌曲",
                                              size: 112,
                                              cornerRadius: 12)
                                    .frame(width: 112)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(.top, 2)
        .overlay(alignment: .topTrailing) {
            if switchingProvider == provider {
                ProgressView().scaleEffect(0.9)
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("还没有平台歌单")
                .appFont(size: 16, weight: .semibold)
            Text("先在「探索」登录音源，再回音乐库刷新，各平台歌单会各自留档。")
                .appFont(size: 13)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.primary.opacity(0.05)))
    }

    // MARK: - 动作

    private func open(_ playlist: PlaylistSummary, in provider: MusicProvider) {
        let sameProvider = account.provider == provider || provider.canonical == account.provider.canonical
        if playlist.isLikedSongsList {
            if sameProvider { openDestination(.sidebar(.likedSongs)); return }
            switchingProvider = provider
            Task {
                await account.changeProvider(provider)
                try? await Task.sleep(nanoseconds: 400_000_000)
                await MainActor.run {
                    switchingProvider = nil
                    openDestination(.sidebar(.likedSongs))
                }
            }
            return
        }
        if sameProvider {
            openDestination(.playlist(playlist.id))
            return
        }
        switchingProvider = provider
        Task {
            await account.changeProvider(provider)
            try? await Task.sleep(nanoseconds: 400_000_000)
            await MainActor.run {
                switchingProvider = nil
                openDestination(.playlist(playlist.id))
            }
        }
    }

    private func switchTo(_ provider: MusicProvider) {
        guard account.provider != provider else { return }
        switchingProvider = provider
        Task {
            await account.changeProvider(provider)
            await MainActor.run {
                switchingProvider = nil
                openDestination(.librarySection(.createdPlaylists))
            }
        }
    }

    private func avatar(url: String?, size: CGFloat) -> some View {
        CachedAsyncImage(url: URL(string: url ?? "")) {
            Image(systemName: "person.fill")
                .appFont(size: size * 0.4)
                .foregroundStyle(.secondary)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}
