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
        static let eqBands = "effects.eqBands"
        static let night = "effects.nightEnabled"
        static let nightAmount = "effects.nightAmount"
        static let spatial = "effects.spatialEnabled"
        static let spatialAmount = "effects.spatialAmount"
    }

    private let defaults = UserDefaults.standard

    @Published var fadeEnabled: Bool { didSet { save(fadeEnabled, Keys.fade) } }
    @Published var fadeSeconds: Double { didSet { save(fadeSeconds, Keys.fadeSeconds) } }
    @Published var eqEnabled: Bool { didSet { save(eqEnabled, Keys.eq); notify() } }
    @Published var eqBands: [Double] { didSet { save(eqBands.map { String(format: "%.2f", $0) }.joined(separator: ","), Keys.eqBands); notify() } }
    @Published var nightEnabled: Bool { didSet { save(nightEnabled, Keys.night); notify() } }
    @Published var nightAmount: Double { didSet { save(nightAmount, Keys.nightAmount); notify() } }
    @Published var spatialEnabled: Bool { didSet { save(spatialEnabled, Keys.spatial); notify() } }
    @Published var spatialAmount: Double { didSet { save(spatialAmount, Keys.spatialAmount); notify() } }

    private init() {
        fadeEnabled = defaults.object(forKey: Keys.fade) as? Bool ?? true
        let seconds = defaults.object(forKey: Keys.fadeSeconds) as? Double ?? 1.2
        fadeSeconds = min(max(seconds, 0.3), 5)
        eqEnabled = defaults.object(forKey: Keys.eq) as? Bool ?? false
        if let raw = defaults.string(forKey: Keys.eqBands) {
            let parsed = raw.split(separator: ",").compactMap { Double($0) }
            eqBands = parsed.count == Self.frequencies.count ? parsed : Array(repeating: 0, count: Self.frequencies.count)
        } else {
            eqBands = Array(repeating: 0, count: Self.frequencies.count)
        }
        nightEnabled = defaults.object(forKey: Keys.night) as? Bool ?? false
        nightAmount = defaults.object(forKey: Keys.nightAmount) as? Double ?? 0.5
        spatialEnabled = defaults.object(forKey: Keys.spatial) as? Bool ?? false
        spatialAmount = defaults.object(forKey: Keys.spatialAmount) as? Double ?? 0.35
    }

    /// 9 段频率，和音频图里的 band 一一对应。
    static let frequencies: [Int] = [31, 63, 125, 250, 500, 1000, 2000, 4000, 8000]

    static func frequencyLabel(_ index: Int) -> String {
        let hz = frequencies[index]
        return hz >= 1000 ? "\(hz / 1000)k" : "\(hz)"
    }

    enum Preset: String, CaseIterable, Identifiable {
        case flat = "平直"
        case pop = "流行"
        case rock = "摇滚"
        case vocal = "人声"
        case bass = "低音"
        case electronic = "电子"

        var id: String { rawValue }

        var gains: [Double] {
            switch self {
            case .flat: return [0, 0, 0, 0, 0, 0, 0, 0, 0]
            case .pop: return [-1, 0, 1, 2, 2, 1, 0, -1, -2]
            case .rock: return [4, 3, 1, -1, -1, 1, 2, 3, 4]
            case .vocal: return [-3, -2, -1, 1, 3, 4, 3, 1, -1]
            case .bass: return [7, 6, 4, 2, 0, -1, -1, -2, -2]
            case .electronic: return [5, 4, 1, 0, -2, 0, 2, 4, 5]
            }
        }
    }

    func apply(_ preset: Preset) {
        eqBands = preset.gains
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
