import SwiftUI
import PhotosUI
#if os(iOS)
import UIKit
#endif

/// 「音乐库」：按平台分段，每段是该平台自己的头像、昵称与歌单。
struct PlatformLibraryHub: View {
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openDestination) private var openDestination
    @ObservedObject private var store = PlatformLibrarySnapshotStore.shared
    @ObservedObject private var manager = MusicAccountManager.shared

    @State private var switchingProvider: MusicProvider?
    @State private var showingIdentityEditor = false
    @State private var showingSettings = false
    @AppStorage("library.customName") private var customName = ""
    @AppStorage("library.customAvatar") private var customAvatarFile = ""

    /// 五个音源固定展示：没登录的显示成「未登录 · 点此登录」，
    /// 不会再因为没快照就整块消失。
    private var providers: [MusicProvider] { MusicProvider.allCases }

    private func isLoggedIn(_ provider: MusicProvider) -> Bool {
        manager.accounts.contains { $0.provider == provider }
            || provider.canonical == account.provider.canonical
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero

            ForEach(providers, id: \.rawValue) { provider in
                platformSection(provider)
            }

            if providers.isEmpty {
                emptyState
            }
        }
        .sheet(isPresented: $showingIdentityEditor) {
            LibraryIdentityEditor(name: $customName, avatarFile: $customAvatarFile)
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView()
                    .navigationTitle("设置")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成") { showingSettings = false }
                        }
                    }
            }
            .environment(\.openDestination, { destination in
                showingSettings = false
                openDestination(destination)
            })
        }
    }

    // MARK: - 顶部账号

    private var hero: some View {
        HStack(alignment: .center, spacing: 14) {
            Button { showingIdentityEditor = true } label: {
                customAvatar(size: 62)
                    .overlay(Circle().strokeBorder(.primary.opacity(0.08)))
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "pencil.circle.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(.white, Theme.accent)
                    }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "music.note")
                        .appFont(size: 11, weight: .semibold)
                    Text(account.provider.shortName)
                        .appFont(size: 12, weight: .semibold)
                }
                .foregroundStyle(.secondary)

                Text(customName.isEmpty ? (account.profile?.nickname ?? "未登录") : customName)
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

            // 根页面收掉系统导航栏后，原来的齿轮会一起消失，这里补一个页内入口。
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape")
                    .appFont(size: 15, weight: .medium)
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(.primary.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("设置")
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
        let logged = isLoggedIn(provider)
        let playlists = (snapshot?.playlists ?? []).filter { !$0.isLikedSongsList || $0.trackCount > 0 }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                avatar(url: snapshot?.avatarURL ?? (provider == account.provider ? account.profile?.avatarUrl : nil), size: 28)
                Text(provider.shortName)
                    .appFont(size: 17, weight: .semibold)
                if logged {
                    Text(">\(playlists.count)")
                        .appFont(size: 12)
                        .foregroundStyle(.secondary)
                } else {
                    Text("未登录")
                        .appFont(size: 11, weight: .medium)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.primary.opacity(0.07)))
                }
                Spacer(minLength: 0)
                if logged, playlists.isEmpty {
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
                        Image(systemName: logged ? "arrow.clockwise" : "person.crop.circle.badge.plus")
                        Text(logged ? "切到\(provider.shortName)拉取歌单" : "点此登录这个音源")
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
                                CachedAsyncImage(url: URL(string: playlist.coverURL ?? "")) {
                                    Color.primary.opacity(0.08)
                                }
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(.top, 2)
        .opacity(logged ? 1 : 0.62)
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
                try? await manager.activateProvider(provider, preservingPlayback: true)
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
            try? await manager.activateProvider(provider, preservingPlayback: true)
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
            try? await manager.activateProvider(provider, preservingPlayback: true)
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

    @ViewBuilder
    private func customAvatar(size: CGFloat) -> some View {
        if !customAvatarFile.isEmpty, let image = Self.storedAvatar(named: customAvatarFile) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            avatar(url: account.profile?.avatarUrl, size: size)
        }
    }

    static func avatarDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LibraryAvatar", isDirectory: true)
    }

    static func storedAvatar(named name: String) -> UIImage? {
        UIImage(contentsOfFile: avatarDirectory().appendingPathComponent(name).path)
    }
}

/// 自定义音乐库顶部的头像与昵称，切账号也不会变。
struct LibraryIdentityEditor: View {
    @Binding var name: String
    @Binding var avatarFile: String
    @Environment(\.dismiss) private var dismiss
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("昵称") {
                    TextField("显示名称", text: $name)
                }
                Section("头像") {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text(avatarFile.isEmpty ? "选择图片" : "更换图片")
                    }
                    if !avatarFile.isEmpty, let image = PlatformLibraryHub.storedAvatar(named: avatarFile) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 64, height: 64)
                            .clipShape(Circle())
                    }
                    if !avatarFile.isEmpty {
                        Button("恢复默认头像", role: .destructive) { avatarFile = "" }
                    }
                }
            }
            .navigationTitle("音乐库资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        save(image)
                    }
                }
            }
        }
    }

    private func save(_ image: UIImage) {
        let dir = PlatformLibraryHub.avatarDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = "library-avatar.jpg"
        guard let data = image.jpegData(compressionQuality: 0.85) else { return }
        try? data.write(to: dir.appendingPathComponent(file), options: .atomic)
        avatarFile = file
    }
}
