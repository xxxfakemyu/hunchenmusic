import Foundation
import SwiftUI

/// 播放页「⋯」面板里的音效设置，全部落 UserDefaults，切歌后继续生效。
/// 音频图里的节点由 `AudioPlaybackDeck` 创建，关闭时走 bypass，不重建引擎。
@MainActor
final class AudioEffectsStore: ObservableObject {
    static let shared = AudioEffectsStore()

    private enum Keys {
        static let fade = "effects.fadeEnabled"
        static let fadeSeconds = "effects.fadeSeconds"
        static let eq = "effects.eqEnabled"
        static let eqLow = "effects.eqLowGain"
        static let eqMid = "effects.eqMidGain"
        static let eqHigh = "effects.eqHighGain"
        static let night = "effects.nightEnabled"
        static let nightAmount = "effects.nightAmount"
        static let spatial = "effects.spatialEnabled"
        static let spatialAmount = "effects.spatialAmount"
    }

    private let defaults = UserDefaults.standard

    @Published var fadeEnabled: Bool { didSet { save(fadeEnabled, Keys.fade) } }
    @Published var fadeSeconds: Double { didSet { save(fadeSeconds, Keys.fadeSeconds) } }
    @Published var eqEnabled: Bool { didSet { save(eqEnabled, Keys.eq); notify() } }
    @Published var eqLow: Double { didSet { save(eqLow, Keys.eqLow); notify() } }
    @Published var eqMid: Double { didSet { save(eqMid, Keys.eqMid); notify() } }
    @Published var eqHigh: Double { didSet { save(eqHigh, Keys.eqHigh); notify() } }
    @Published var nightEnabled: Bool { didSet { save(nightEnabled, Keys.night); notify() } }
    @Published var nightAmount: Double { didSet { save(nightAmount, Keys.nightAmount); notify() } }
    @Published var spatialEnabled: Bool { didSet { save(spatialEnabled, Keys.spatial); notify() } }
    @Published var spatialAmount: Double { didSet { save(spatialAmount, Keys.spatialAmount); notify() } }

    private init() {
        fadeEnabled = defaults.object(forKey: Keys.fade) as? Bool ?? true
        let seconds = defaults.object(forKey: Keys.fadeSeconds) as? Double ?? 1.2
        fadeSeconds = min(max(seconds, 0.3), 5)
        eqEnabled = defaults.object(forKey: Keys.eq) as? Bool ?? false
        eqLow = defaults.object(forKey: Keys.eqLow) as? Double ?? 0
        eqMid = defaults.object(forKey: Keys.eqMid) as? Double ?? 0
        eqHigh = defaults.object(forKey: Keys.eqHigh) as? Double ?? 0
        nightEnabled = defaults.object(forKey: Keys.night) as? Bool ?? false
        nightAmount = defaults.object(forKey: Keys.nightAmount) as? Double ?? 0.5
        spatialEnabled = defaults.object(forKey: Keys.spatial) as? Bool ?? false
        spatialAmount = defaults.object(forKey: Keys.spatialAmount) as? Double ?? 0.35
    }

    var anyEnabled: Bool { eqEnabled || nightEnabled || spatialEnabled }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }

    /// 面板里改完立刻作用到正在播的这首，不用等下一首。
    private func notify() {
        PlayerService.shared.refreshAudioEffects()
    }
}
