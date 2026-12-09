import Foundation

/// 跨平台音质互通：把一首歌在各个源能给的档位汇总到一张菜单里。
/// 每个档位带来源和实测码率，播放时可以直接指定“就从这个源播这一档”。
@MainActor
final class QualityBridge {
    static let shared = QualityBridge()

    /// Every tier the sources can serve, tagged and de-duplicated by tier:
    /// one row per quality, holding the source that measures highest.
    func options(for track: Track, own: [AudioQualityOption]) async -> [AudioQualityOption] {
        let mode = SettingsManager.shared.qualityBridgeMode
        guard mode != .off else { return own }
        let current = MusicProviderContext.shared.current
        let origin = AudioSourceID(platform: current.canonical)

        var all: [AudioQualityOption] = own.map { option in
            var tagged = option
            if tagged.sourceName == nil { tagged.sourceName = current.name }
            return tagged
        }
        let candidates: [AudioSourceID] = [.pyncmd, .lxMusic, .parsePool, .lxScript, .netease, .qq, .kugou, .qishui]
            .filter { $0 != origin && SettingsManager.shared.isUnblockSourceEnabled($0.rawValue) }
        guard !candidates.isEmpty else { return Self.merged(all) }

        // 并发起跑，按顺序收：总耗时等于最慢的那个源，而不是全部相加。
        let jobs = candidates.map { source in
            (source, Task { await UnblockResolver.qualityOptions(for: track, source: source) })
        }
        var answers: [(AudioSourceID, [AudioQualityOption])] = []
        for (source, job) in jobs { answers.append((source, await job.value)) }

        for (source, options) in answers {
            for option in options {
                var tagged = option
                tagged.sourceID = source
                tagged.sourceName = source.displayName
                all.append(tagged)
            }
        }
        return Self.merged(all)
    }

    /// One row per tier: the highest measured bitrate wins, and the track's own
    /// platform wins a tie (no cross-source jump when nothing is better).
    static func merged(_ options: [AudioQualityOption]) -> [AudioQualityOption] {
        var best: [AudioQuality: AudioQualityOption] = [:]
        for option in options where [.standard, .higher, .exhigh, .lossless, .hires].contains(option.quality) {
            guard let current = best[option.quality] else {
                best[option.quality] = option
                continue
            }
            let candidateBits = option.bitrate ?? 0
            let currentBits = current.bitrate ?? 0
            if candidateBits > currentBits {
                best[option.quality] = option
            } else if candidateBits == currentBits, current.sourceID != nil, option.sourceID == nil {
                best[option.quality] = option
            }
        }
        return best.values.sorted { Self.rank($0.quality) > Self.rank($1.quality) }
    }

    static func rank(_ quality: AudioQuality) -> Int {
        AudioQuality.allCases.firstIndex(of: quality) ?? 0
    }

    /// The best tier above what is playing, for the automatic mode.
    func upgrade(for track: Track, above served: AudioQuality?) async -> AudioQualityOption? {
        let options = await options(for: track, own: [])
        guard let first = options.first else { return nil }
        guard Self.rank(first.quality) > Self.rank(served ?? .standard) else { return nil }
        return first
    }
}
