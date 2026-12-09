import SwiftUI
import UniformTypeIdentifiers

#if os(iOS)
import PhotosUI
#endif

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsManager
    @StateObject private var tabBackdrop = CustomTabBackdropStore.shared
    @AppStorage("settings.dockScale") private var dockScale = 1.0
    @ObservedObject private var uiStyle = UIStyleStore.shared
    @AppStorage("stats.listenManualHours") private var manualListenHours = 0.0
    @State private var showsBackdropPicker = false
    @State private var showsLandscapeBackdropPicker = false
    @State private var backdropPickerItem: PhotosPickerItem?
    @State private var landscapePickerItem: PhotosPickerItem?
    @EnvironmentObject private var account: AccountStore
    @StateObject private var accountsPresentation = MusicAccountsPresentation()
    @Environment(\.openDestination) private var openDestination
    @StateObject private var storageModel = StorageSpaceModel()
    @State private var pendingStorageDeletion: StorageItem?
    @State private var automaticCacheLimitMB: Int?
    @State private var showsDisclaimer = false
    @State private var showsLocalAudio = false
    #if DEBUG
    @State private var showsOnboardingPreview = false
    #endif

    /// iPhone presents settings in a sheet with its own stack; Mac and iPad
    /// show them in the main content column and push shared destinations.
    private enum SettingsPage: Hashable {
        case licenses
    }

    private var usesMainColumn: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
        #else
        true
        #endif
    }

    var body: some View {
        settingsForm
            .accessibilityIdentifier("settingsForm")
    }

    private var settingsForm: some View {
        Form {
            Group {
                MusicAccountsSection(presentation: accountsPresentation)
                #if DEBUG
                TemporarySettingsSection(showOnboarding: { showsOnboardingPreview = true })
                #endif
                #if os(macOS)

                AutoMixSettingsSection()
                #endif

                #if os(macOS)
                Section("外观") {
                    Toggle("桌面歌词", isOn: $settings.showDesktopLyrics)
                    if settings.showDesktopLyrics {
                        Toggle("桌面歌词水平居中", isOn: $settings.desktopLyricsCentered)
                    }
                    Text("在屏幕上悬浮显示当前歌词，可拖动调整位置")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                #endif

                Section("界面风格") {
                    Picker("风格", selection: Binding(
                        get: { AppearanceStyle(rawValue: uiStyle.styleRaw) ?? .classic },
                        set: { uiStyle.select($0) }
                    )) {
                        ForEach(AppearanceStyle.allCases) { style in
                            Text(style.name).tag(style)
                        }
                    }
                    .pickerStyle(.menu)
                    Text((AppearanceStyle(rawValue: uiStyle.styleRaw) ?? .classic).detail)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                    AccentPresetGrid { preset in
                        uiStyle.apply(preset)
                    }
                    HStack {
                        Text("强调色")
                        Spacer()
                        TextField(uiStyle.style.defaultAccentHex, text: $uiStyle.accentHex)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                            .textInputAutocapitalization(.characters)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(uiStyle.accent)
                            .frame(width: 28, height: 22)
                    }
                    Text("上面九套是现成的，也可以自己填六位十六进制；留空就用当前风格的默认色。")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                    Slider(value: $uiStyle.cardCorner, in: 0...32, step: 1)
                    Text(uiStyle.cardCorner > 0
                         ? "卡片圆角 \(Int(uiStyle.cardCorner))"
                         : "卡片圆角跟随风格（\(Int(uiStyle.style.cardCorner))）")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                Section("字体") {
                    FontPickerRows()
                    Text("从「文件」里挑 ttf / otf，装上就能全局换字；不装就保持系统字。")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                Section("音源") {
                    Picker("音质互通", selection: $settings.qualityBridgeMode) {
                        ForEach(SettingsManager.QualityBridgeMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    Text(settings.qualityBridgeMode.detail)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                    Toggle("低音质自动升源", isOn: $settings.autoUpgradeLowQuality)
                    Text("官方只给标准音质时，用别的源换一首更高的；找不到就保留原流。打开后这类歌起播会多等几秒。")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                    ForEach(AudioSourceID.allCases, id: \.self) { source in
                        Toggle(source.displayName, isOn: Binding(
                            get: { settings.isUnblockSourceEnabled(source.rawValue) },
                            set: { settings.setUnblockSource(source.rawValue, enabled: $0) }
                        ))
                    }
                    Text("换源只在歌播不了、只能试听，或上面那个开关打开时才会用到；关掉某个源它就完全不参与并发，起播也快一点。")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                Section("自定义音源") {
                    LXScriptRows()
                }

                Section("酷狗概念版") {
                    KugouConceptCheckInRows()
                }

                Section("本地音乐") {
                    Button {
                        showsLocalAudio = true
                    } label: {
                        Label("导入本地音频", systemImage: "waveform.badge.plus")
                    }
                    Text("mp3 / m4a / flac / wav 拷进 App，离线也能听，不依赖任何平台账号。")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }

                #if os(iOS)
                Section("背景") {
                    Toggle("自定义主界面背景", isOn: $settings.customTabBackdropEnabled)
                    if settings.customTabBackdropEnabled {
                        Button {
                            showsBackdropPicker = true
                        } label: {
                            Label(tabBackdrop.hasImage ? "更换背景图" : "选择背景图", systemImage: "photo")
                        }
                        Button {
                            showsLandscapeBackdropPicker = true
                        } label: {
                            Label(tabBackdrop.landscapeImage == nil ? "选择横屏背景图" : "更换横屏背景图",
                                  systemImage: "rectangle.landscape")
                        }
                        if tabBackdrop.landscapeImage != nil {
                            Button("移除横屏背景图（竖屏那张代替）", role: .destructive) {
                                tabBackdrop.remove(landscape: true)
                            }
                        }
                        if tabBackdrop.hasImage {
                            Toggle("底部栏毛玻璃", isOn: $settings.customTabBackdropFrosted)
                            Text(settings.customTabBackdropFrosted
                                 ? "底部播放条和 Dock 用透亮玻璃，能看到后面的图"
                                 : "底部栏改回实色，不看后面")
                            Text("图片浓度")
                            Slider(
                                value: $settings.customTabBackdropOpacity,
                                in: SettingsManager.customTabBackdropOpacityRange
                            )
                            Text("模糊程度")
                            Slider(
                                value: $settings.customTabBackdropBlur,
                                in: SettingsManager.customTabBackdropBlurRange
                            )
                            Button("移除背景图", role: .destructive) { tabBackdrop.remove() }
                        }
                        Text("推荐、探索、我的三个页面共用这张图，文字在上层不受影响；播放页仍是原来的封面流动背景。")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("听歌时长") {
                    HStack {
                        Text("网易云历史小时数")
                        Spacer()
                        TextField("0", value: $manualListenHours, format: .number)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                    }
                    Text("填你网易云账号里显示的累计听歌小时数（比如 400）。填了就以它为准，再叠加本机各平台的播放时长；不填按累计首数折算。")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Section("底栏") {
                    Text("底栏大小")
                    Slider(value: $dockScale, in: 0.7...1.0)
                    Text(dockScale < 0.99
                         ? "已经缩到 \(Int(dockScale * 100))%，播放条和 Dock 一起变矮，页面底部留白跟着缩"
                         : "拖小它，底栏和页面留白会一起缩；拖回最右恢复原样")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                #endif

                // On iPhone the sheet's openDestination closes settings first.
                StorageSpaceSections(model: storageModel, pendingDeletion: $pendingStorageDeletion,
                                     automaticLimitMB: automaticCacheLimitMB) {
                    openDestination(.downloaded)
                }

                #if os(macOS)
                Section("通用") {
                    NavigationLink(value: Destination.shortcuts) {
                        Label("快捷键", systemImage: "keyboard")
                    }
                    .pageFormNavigationRow()
                }
                #endif

                if account.provider == .netease { SyncSettingsSection() }

                if usesMainColumn {
                    AboutSections(licensesRoute: Destination.openSourceLicenses, showsDisclaimer: $showsDisclaimer)
                } else {
                    AboutSections(licensesRoute: SettingsPage.licenses, showsDisclaimer: $showsDisclaimer)
                }
            }
            .pageFormRows()
        }
        .pageFormStyle()
        .nativeTabBarScrolling()
        // Host presentations on the Form, never on a Section: iOS dismisses them when the List re-renders.
        .modifier(MusicAccountsPresenter(presentation: accountsPresentation))
        .storageSpaceHost(model: storageModel, pendingDeletion: $pendingStorageDeletion,
                          automaticLimitMB: $automaticCacheLimitMB)
        .sheet(isPresented: $showsDisclaimer) { DisclaimerView() }
        .sheet(isPresented: $showsLocalAudio) {
            NavigationStack { LocalAudioView() }
        }
        #if os(iOS)
        .sheet(isPresented: $showsBackdropPicker) {
            BackdropPhotoPicker { data in tabBackdrop.setImage(from: data) }
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showsLandscapeBackdropPicker) {
            BackdropPhotoPicker { data in tabBackdrop.setImage(from: data, landscape: true) }
                .ignoresSafeArea()
        }
        #endif
        #if os(iOS)
        .onChange(of: backdropPickerItem) { item in
            guard let item else { return }
            Task { @MainActor in
                guard let data = try? await item.loadTransferable(type: Data.self) else { return }
                tabBackdrop.setImage(from: data)
            }
            backdropPickerItem = nil
        }
        .onChange(of: landscapePickerItem) { item in
            guard let item else { return }
            Task { @MainActor in
                guard let data = try? await item.loadTransferable(type: Data.self) else { return }
                tabBackdrop.setImage(from: data, landscape: true)
            }
            landscapePickerItem = nil
        }
        #endif
        #if DEBUG
        .sheet(isPresented: $showsOnboardingPreview) {
            // Preview: never changes the accepted disclaimer version or completion state.
            OnboardingView(onDeclineDisclaimer: { showsOnboardingPreview = false },
                           onFinish: { showsOnboardingPreview = false })
        }
        #endif
        .navigationDestination(for: SettingsPage.self) { page in
            switch page {
            case .licenses:
                OpenSourceLicensesView()
            }
        }
    }

}


private struct AccentPresetGrid: View {
    var onPick: (AccentPreset) -> Void
    @ObservedObject private var uiStyle = UIStyleStore.shared

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(AccentPreset.all) { preset in
                Button {
                    onPick(preset)
                } label: {
                    VStack(spacing: 4) {
                        Circle()
                            .fill(preset.color)
                            .frame(width: 26, height: 26)
                            .overlay {
                                if uiStyle.accentHex.uppercased() == preset.hex.uppercased() {
                                    Image(systemName: "checkmark")
                                        .appFont(size: 12, weight: .bold)
                                        .foregroundStyle(.white)
                                }
                            }
                        Text(preset.name)
                            .appFont(size: 10)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct FontPickerRows: View {
    @StateObject private var fonts = FontManager.shared
    @ObservedObject private var uiStyle = UIStyleStore.shared
    @State private var showsImporter = false
    @State private var failure: String?

    var body: some View {
        if !fonts.installed.isEmpty {
            Picker("全局字体", selection: Binding(
                get: { uiStyle.fontName },
                set: { uiStyle.fontName = $0 }
            )) {
                Text("系统默认").tag("")
                ForEach(fonts.installed, id: \.self) { name in
                    Text(name).tag(name)
                }
            }
            ForEach(fonts.installed, id: \.self) { name in
                HStack {
                    Text(name).font(.custom(name, size: 15))
                    Spacer()
                    Button("移除", role: .destructive) { fonts.remove(name) }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
        }
        Button {
            showsImporter = true
        } label: {
            Label("导入字体文件", systemImage: "textformat")
        }
        #if os(iOS)
        .sheet(isPresented: $showsImporter) {
            FontFilePicker { url in
                if fonts.importFont(from: url) == nil { failure = fonts.lastError }
            }
            .ignoresSafeArea()
        }
        #endif
        if let failure {
            Text(failure).font(Theme.Typography.caption).foregroundStyle(.red)
        }
    }
}

/// 每日签到：开关、立即签到、上一次的结果。
private struct KugouConceptCheckInRows: View {
    @ObservedObject private var checkIn = KugouConceptCheckIn.shared

    var body: some View {
        Toggle("打开 App 自动签到", isOn: Binding(
            get: { checkIn.enabled },
            set: { checkIn.enabled = $0 }
        ))
        Button {
            Task { await checkIn.checkInNow() }
        } label: {
            Label(checkIn.isRunning ? "正在签到…" : "立即签到领 1 天概念版 VIP",
                  systemImage: "checkmark.seal")
        }
        .disabled(checkIn.isRunning)
        Text(checkIn.message)
            .font(Theme.Typography.caption)
            .foregroundStyle(.secondary)
    }
}

/// 洛雪自定义源：导入 .js、开关、删除。脚本跑在应用内的 JavaScriptCore 里。
private struct LXScriptRows: View {
    @ObservedObject private var store = LXScriptStore.shared
    @State private var importing = false

    var body: some View {
        Button {
            importing = true
        } label: {
            Label("导入 .js 音源脚本", systemImage: "square.and.arrow.down")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls { store.importScript(from: url) }
        }
        ForEach(store.scripts) { script in
            Toggle(script.name, isOn: Binding(
                get: { script.isEnabled },
                set: { store.setEnabled($0, for: script) }
            ))
            .contextMenu {
                Button("删除这个脚本", role: .destructive) { store.remove(script) }
            }
        }
        Text(store.scripts.isEmpty
             ? "还没有脚本。洛雪的自定义源 .js 都能直接导入，用它在没源或音质太低时顶上。"
             : "脚本里能跑的接口会被用在换源的最后一环；哪个脚本报错，就在日志里看它缺什么。")
            .font(Theme.Typography.caption)
            .foregroundStyle(.secondary)
    }
}
