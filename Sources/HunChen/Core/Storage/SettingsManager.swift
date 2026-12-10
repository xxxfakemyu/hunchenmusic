import SwiftUI

enum AudioQuality: String, CaseIterable, Identifiable {
    case standard
    case higher
    case exhigh
    case lossless
    case hires
    case jyeffect
    case sky
    case jymaster

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: return String(localized: "标准")
        case .higher: return String(localized: "较高")
        case .exhigh: return String(localized: "极高")
        case .lossless: return String(localized: "无损")
        case .hires: return "Hi-Res"
        case .jyeffect: return String(localized: "高清臻音")
        case .sky: return String(localized: "沉浸环绕声")
        case .jymaster: return String(localized: "超清母带")
        }
    }

    var badge: String {
        switch self {
        case .standard: return String(localized: "标准")
        case .higher: return String(localized: "较高")
        case .exhigh: return String(localized: "极高")
        case .lossless: return String(localized: "无损")
        case .hires: return String(localized: "高解析")
        case .jyeffect: return String(localized: "高清臻音")
        case .sky: return String(localized: "沉浸环绕声")
        case .jymaster: return String(localized: "超清母带")
        }
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case auto, light, dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .auto: return String(localized: "跟随系统")
        case .light: return String(localized: "浅色")
        case .dark: return String(localized: "深色")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// What to show above Japanese lyrics.
enum LyricsAnnotation: String, CaseIterable, Identifiable {
    case off
    case romaji
    case furigana

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .off: return String(localized: "关闭")
        case .romaji: return String(localized: "罗马音")
        case .furigana: return String(localized: "汉字读音")
        }
    }
}

@MainActor
final class SettingsManager: ObservableObject {
    static let shared = SettingsManager()

    /// Internal rather than private: `AudioCache` reads its own limit straight
    /// from `UserDefaults` before any settings object exists, and must spell
    /// the key the same way.
    enum Keys {
        static let quality = "settings.audioQuality"
        static let highestQuality = "settings.alwaysHighestAudioQuality"
        static let unblockDisabled = "settings.unblockDisabledSources"
        static let autoUpgradeQuality = "settings.autoUpgradeLowQuality"
        static let qualityBridge = "settings.qualityBridgeMode"
        static let appearance = "settings.appearance"
        static let showTranslation = "settings.showLyricsTranslation"
        static let showRomaji = "settings.showLyricsRomaji"  // migrated to `annotation`
        static let annotation = "settings.lyricsAnnotation"
        static let lyricsScale = "settings.lyricsFontScale"
        static let verbatimLyrics = "settings.verbatimLyrics"
        static let volume = "settings.volume"
        static let fmMode = "settings.fmMode"
        /// Gray-track unblocking is always on; these settings were removed.
        static let legacyUnblock = ["settings.enableUnblock", "settings.enabledUnblockSources"]
        static let autoCheckUpdates = "settings.autoCheckUpdates"
        static let desktopLyrics = "settings.showDesktopLyrics"
        #if os(macOS)
        static let automix = "settings.automixEnabled"
        static let automixTransitions = "settings.automixTransitions"
        static let automixOrder = "settings.automixOrder"
        static let loudnessCompensation = "settings.loudnessCompensation"
        static let audioCacheLimit = "settings.audioCacheLimit"
        static let outputDevice = "settings.outputDeviceUID"
        #endif
        static let desktopLyricsCentered = "settings.desktopLyricsCentered"
        static let mainWindowAmbientBackground = "settings.showMainWindowAmbientBackground"
        static let mainWindowAmbientBackgroundIntensity = "settings.mainWindowAmbientBackgroundIntensity"
        static let customTabBackdrop = "settings.customTabBackdropEnabled"
        static let customTabBackdropOpacity = "settings.customTabBackdropOpacity"
        static let customTabBackdropBlur = "settings.customTabBackdropBlur"
        static let customTabBackdropFrosted = "settings.customTabBackdropFrosted"
        static let enableAudioCache = "settings.enableAudioCache"
        static let audioCacheSizeMB = "settings.audioCacheSizeMB"
        static let audioCacheAutomatic = "settings.audioCacheAutomatic"
    }

    @Published var audioQuality: AudioQuality {
        didSet { UserDefaults.standard.set(audioQuality.rawValue, forKey: Keys.quality) }
    }

    @Published var alwaysHighestAudioQuality: Bool {
        didSet { UserDefaults.standard.set(alwaysHighestAudioQuality, forKey: Keys.highestQuality) }
    }

    /// 被手动关掉的换源。存成逗号串，网络层直接读 UserDefaults，不必跨 actor。
    @Published var unblockDisabledSources: Set<String> {
        didSet {
            UserDefaults.standard.set(unblockDisabledSources.sorted().joined(separator: ","),
                                      forKey: Keys.unblockDisabled)
        }
    }

    /// 官方只给标准音质时，是否去别的源找更高的档位（起播可能慢一点）。
    @Published var autoUpgradeLowQuality: Bool {
        didSet { UserDefaults.standard.set(autoUpgradeLowQuality, forKey: Keys.autoUpgradeQuality) }
    }

    /// 跨平台音质互通：填一首歌的音质面板时，把别的源能给的档位也列出来。
    enum QualityBridgeMode: String, CaseIterable, Identifiable {
        case off
        case best
        case sameTier
        var id: String { rawValue }
        var title: String {
            switch self {
            case .off: return "关闭"
            case .best: return "全平台最高（自动）"
            case .sameTier: return "同档位换源"
            }
        }
        var detail: String {
            switch self {
            case .off: return "只用歌曲自己的平台和换源兜底，不去别家找更高音质。"
            case .best: return "每首歌起播后问一圈别的源，实测码率更高的就换过去，起播会多等几秒。"
            case .sameTier: return "不追求更高，只在你选的档位里找能给的那个源。"
            }
        }
    }

    @Published var qualityBridgeMode: QualityBridgeMode {
        didSet { UserDefaults.standard.set(qualityBridgeMode.rawValue, forKey: Keys.qualityBridge) }
    }

    func isUnblockSourceEnabled(_ id: String) -> Bool { !unblockDisabledSources.contains(id) }

    func setUnblockSource(_ id: String, enabled: Bool) {
        if enabled { unblockDisabledSources.remove(id) } else { unblockDisabledSources.insert(id) }
    }

    static func disabledUnblockSourceIDs() -> Set<String> {
        Set((UserDefaults.standard.string(forKey: Keys.unblockDisabled) ?? "")
            .split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    var preferredPlaybackQuality: AudioQuality {
        alwaysHighestAudioQuality ? .jymaster : audioQuality
    }

    static let audioCacheSizeRangeMB = 100...10_000
    static let audioCacheSizeStepMB = 100

    /// Use locally stored audio files before resolving a remote source and
    /// retain completed remote playback for future requests.
    @Published var enableAudioCache: Bool {
        didSet { UserDefaults.standard.set(enableAudioCache, forKey: Keys.enableAudioCache) }
    }

    /// Size the song cache from the device's free space instead of
    /// `audioCacheSizeMB`; see `AutomaticCacheLimit`.
    @Published var audioCacheAutomatic: Bool {
        didSet { UserDefaults.standard.set(audioCacheAutomatic, forKey: Keys.audioCacheAutomatic) }
    }

    static func normalizedAudioCacheSizeMB(_ value: Int) -> Int {
        let boundedValue = min(
            max(value, audioCacheSizeRangeMB.lowerBound),
            audioCacheSizeRangeMB.upperBound
        )
        let distanceFromLowerBound = boundedValue - audioCacheSizeRangeMB.lowerBound
        return audioCacheSizeRangeMB.lowerBound
            + Int((Double(distanceFromLowerBound) / Double(audioCacheSizeStepMB)).rounded())
                * audioCacheSizeStepMB
    }

    @Published var audioCacheSizeMB: Int {
        didSet {
            let normalizedValue = Self.normalizedAudioCacheSizeMB(audioCacheSizeMB)
            guard normalizedValue == audioCacheSizeMB else {
                audioCacheSizeMB = normalizedValue
                return
            }
            UserDefaults.standard.set(audioCacheSizeMB, forKey: Keys.audioCacheSizeMB)
        }
    }

    // Retain the legacy sync value, but appearance now always follows the system.
    @Published private(set) var appearance: AppAppearance = .auto


    @Published var showLyricsTranslation: Bool {
        didSet { UserDefaults.standard.set(showLyricsTranslation, forKey: Keys.showTranslation) }
    }

    /// Check for updates on launch. When off, no update sheet appears
    /// automatically; the user can still check manually (#42).
    @Published var autoCheckUpdates: Bool {
        didSet {
            UserDefaults.standard.set(autoCheckUpdates, forKey: Keys.autoCheckUpdates)
            #if os(macOS)
            UpdaterManager.shared.setAutomaticChecks(autoCheckUpdates)
            #endif
        }
    }

    /// Reading shown for Japanese lyrics: a romaji line above, furigana over
    /// the kanji, or nothing.
    @Published var lyricsAnnotation: LyricsAnnotation {
        didSet { UserDefaults.standard.set(lyricsAnnotation.rawValue, forKey: Keys.annotation) }
    }

    /// 歌词字号倍率，0.8–1.6，改完立刻作用到播放页歌词。
    @Published var lyricsFontScale: Double {
        didSet {
            let clamped = min(max(lyricsFontScale, 0.8), 1.6)
            if clamped != lyricsFontScale { lyricsFontScale = clamped; return }
            UserDefaults.standard.set(lyricsFontScale, forKey: Keys.lyricsScale)
        }
    }

    /// Karaoke-style word-by-word highlighting when the song has verbatim
    /// (yrc) lyrics; falls back to line highlighting when it doesn't.
    @Published private(set) var verbatimLyrics = true

    /// Floating desktop lyrics window (LyricsX-style).
    @Published var showDesktopLyrics: Bool {
        didSet { UserDefaults.standard.set(showDesktopLyrics, forKey: Keys.desktopLyrics) }
    }
    #if os(macOS)

    /// The AutoMix master switch. Off means no per-track analysis at all, and
    /// every sub-setting below is inert. Opt-in: AutoMix costs CPU (analysis),
    /// sometimes network (the order's candidates),
    /// so it does not turn itself on. macOS-only for now (spec §7).
    @Published var automixEnabled: Bool {
        didSet { UserDefaults.standard.set(automixEnabled, forKey: Keys.automix) }
    }

    /// Beat-matched / crossfaded hand-overs between queue tracks. Off still
    /// gives gapless playback, and off is *only* a statement about the seam:
    /// analysis still runs when another sub-setting below wants it.
    @Published var automixTransitionsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(automixTransitionsEnabled,
                                      forKey: Keys.automixTransitions)
        }
    }

    /// The `.autoMix` queue order — reorder the queue by how well the seams
    /// come out. It scores candidates, which means downloading tracks the
    /// listener has not asked for yet, so it is off by default even under an
    /// AutoMix that is on.
    @Published var automixOrderEnabled: Bool {
        didSet { UserDefaults.standard.set(automixOrderEnabled, forKey: Keys.automixOrder) }
    }

    /// Even out mastering loudness differences between songs, so the next
    /// track does not arrive several dB louder. Needs AutoMix's per-track
    /// analysis, so it is inert while AutoMix is off.
    @Published var loudnessCompensationEnabled: Bool {
        didSet {
            UserDefaults.standard.set(loudnessCompensationEnabled,
                                      forKey: Keys.loudnessCompensation)
        }
    }

    /// Audio cache LRU limit in bytes; 0 = unlimited. AudioCache reads the
    /// same defaults key at startup and receives changes from here.
    @Published var audioCacheLimit: Int64 {
        didSet {
            UserDefaults.standard.set(audioCacheLimit, forKey: Keys.audioCacheLimit)
            Task { await EngineAudioCache.shared.setLimitBytes(audioCacheLimit) }
        }
    }

    /// CoreAudio UID of the chosen output device; "" follows the system
    /// default. UID rather than the numeric AudioDeviceID, which is not
    /// stable across launches. Written by `AudioOutputController`.
    @Published var outputDeviceUID: String {
        didSet { UserDefaults.standard.set(outputDeviceUID, forKey: Keys.outputDevice) }
    }
    #endif

    /// Lock the desktop-lyrics capsule to the horizontal centre of the screen
    /// instead of the free-drag position (#48).
    @Published var desktopLyricsCentered: Bool {
        didSet { UserDefaults.standard.set(desktopLyricsCentered, forKey: Keys.desktopLyricsCentered) }
    }

    static let mainWindowAmbientBackgroundIntensityRange = 0.5...1.5
    static let customTabBackdropOpacityRange = 0.15...1.0
    static let customTabBackdropBlurRange = 0...40.0

    #if os(macOS)
    /// Default song-cache ceiling, shared with `AudioCache` so the two cannot
    /// disagree about what "unset" means.
    nonisolated static let defaultAudioCacheLimit: Int64 = 2_147_483_648  // 2 GB
    #endif

    /// Retained for compatibility with existing views and older sync records.
    @Published private(set) var showMainWindowAmbientBackground = false

    /// A photo the three main tabs share. The player keeps its artwork-driven
    /// background, so this never touches Now Playing.
    @Published var customTabBackdropEnabled: Bool {
        didSet {
            UserDefaults.standard.set(customTabBackdropEnabled, forKey: Keys.customTabBackdrop)
        }
    }

    /// How much of the photo shows through the pages.
    @Published var customTabBackdropOpacity: Double {
        didSet {
            UserDefaults.standard.set(customTabBackdropOpacity, forKey: Keys.customTabBackdropOpacity)
        }
    }

    /// Softening applied to the photo so covers and rows keep their edges.
    @Published var customTabBackdropBlur: Double {
        didSet {
            UserDefaults.standard.set(customTabBackdropBlur, forKey: Keys.customTabBackdropBlur)
        }
    }

    /// Puts a system material over the photo: a frosted sheet instead of a
    /// picture that competes with the content.
    @Published var customTabBackdropFrosted: Bool {
        didSet {
            UserDefaults.standard.set(customTabBackdropFrosted, forKey: Keys.customTabBackdropFrosted)
        }
    }

    /// Multiplier applied to the main interface's artwork tint.
    @Published var mainWindowAmbientBackgroundIntensity: Double {
        didSet {
            UserDefaults.standard.set(
                mainWindowAmbientBackgroundIntensity,
                forKey: Keys.mainWindowAmbientBackgroundIntensity
            )
        }
    }
    private init() {
        let defaults = UserDefaults.standard
        audioQuality = defaults.string(forKey: Keys.quality).flatMap(AudioQuality.init) ?? .exhigh
        // 起播前就按最高档解析（跨源也找最高），默认开；用户手动关过就尊重关。
        alwaysHighestAudioQuality = defaults.object(forKey: Keys.highestQuality) as? Bool ?? true
        unblockDisabledSources = Set((defaults.string(forKey: Keys.unblockDisabled) ?? "")
            .split(separator: ",").map(String.init).filter { !$0.isEmpty })
        autoUpgradeLowQuality = defaults.object(forKey: Keys.autoUpgradeQuality) as? Bool ?? true
        qualityBridgeMode = defaults.string(forKey: Keys.qualityBridge).flatMap(QualityBridgeMode.init) ?? .best
        enableAudioCache = defaults.object(forKey: Keys.enableAudioCache) as? Bool ?? true
        // A size somebody chose stays chosen; the untouched default becomes automatic.
        audioCacheAutomatic = defaults.object(forKey: Keys.audioCacheAutomatic) as? Bool
            ?? (defaults.object(forKey: Keys.audioCacheSizeMB) as? Int).map { $0 == AudioCache.defaultMaximumSizeMB } ?? true
        let storedAudioCacheSizeMB = defaults.object(forKey: Keys.audioCacheSizeMB) as? Int
            ?? AudioCache.defaultMaximumSizeMB
        let normalizedAudioCacheSizeMB = Self.normalizedAudioCacheSizeMB(storedAudioCacheSizeMB)
        audioCacheSizeMB = normalizedAudioCacheSizeMB
        defaults.set(normalizedAudioCacheSizeMB, forKey: Keys.audioCacheSizeMB)
        defaults.set(AppAppearance.auto.rawValue, forKey: Keys.appearance)
        defaults.removeObject(forKey: "settings.nowPlayingMode")
        showLyricsTranslation = defaults.object(forKey: Keys.showTranslation) as? Bool ?? true
        // Carry over the old on/off romaji toggle for anyone who had it on.
        let storedAnnotation = defaults.string(forKey: Keys.annotation).flatMap(LyricsAnnotation.init)
            ?? (defaults.bool(forKey: Keys.showRomaji) ? .romaji : .off)
        // Furigana no longer has a settings entry; keep only the romaji toggle.
        let annotation = storedAnnotation == .furigana ? LyricsAnnotation.off : storedAnnotation
        lyricsAnnotation = annotation
        lyricsFontScale = min(max(defaults.object(forKey: Keys.lyricsScale) as? Double ?? 1.0, 0.8), 1.6)
        defaults.set(annotation.rawValue, forKey: Keys.annotation)
        defaults.set(true, forKey: Keys.verbatimLyrics)
        Keys.legacyUnblock.forEach(defaults.removeObject(forKey:))
        autoCheckUpdates = defaults.object(forKey: Keys.autoCheckUpdates) as? Bool ?? true
        showDesktopLyrics = defaults.object(forKey: Keys.desktopLyrics) as? Bool ?? false
        #if os(macOS)
        automixEnabled = defaults.object(forKey: Keys.automix) as? Bool ?? false
        automixTransitionsEnabled =
            defaults.object(forKey: Keys.automixTransitions) as? Bool ?? true
        automixOrderEnabled = defaults.object(forKey: Keys.automixOrder) as? Bool ?? false
        loudnessCompensationEnabled =
            defaults.object(forKey: Keys.loudnessCompensation) as? Bool ?? true
        audioCacheLimit = (defaults.object(forKey: Keys.audioCacheLimit) as? Int64)
            ?? Self.defaultAudioCacheLimit
        outputDeviceUID = defaults.string(forKey: Keys.outputDevice) ?? ""
        #endif
        desktopLyricsCentered = defaults.object(forKey: Keys.desktopLyricsCentered) as? Bool ?? false
        defaults.set(false, forKey: Keys.mainWindowAmbientBackground)
        let storedAmbientBackgroundIntensity = defaults.object(
            forKey: Keys.mainWindowAmbientBackgroundIntensity
        ) as? Double ?? 1
        mainWindowAmbientBackgroundIntensity = min(
            max(storedAmbientBackgroundIntensity, Self.mainWindowAmbientBackgroundIntensityRange.lowerBound),
            Self.mainWindowAmbientBackgroundIntensityRange.upperBound
        )
        customTabBackdropEnabled = defaults.object(forKey: Keys.customTabBackdrop) as? Bool ?? false
        let storedBackdropOpacity = defaults.object(forKey: Keys.customTabBackdropOpacity) as? Double ?? 0.55
        customTabBackdropOpacity = min(
            max(storedBackdropOpacity, Self.customTabBackdropOpacityRange.lowerBound),
            Self.customTabBackdropOpacityRange.upperBound
        )
        let storedBackdropBlur = defaults.object(forKey: Keys.customTabBackdropBlur) as? Double ?? 12
        customTabBackdropBlur = min(
            max(storedBackdropBlur, Self.customTabBackdropBlurRange.lowerBound),
            Self.customTabBackdropBlurRange.upperBound
        )
        customTabBackdropFrosted = defaults.object(forKey: Keys.customTabBackdropFrosted) as? Bool ?? true
    }
}
