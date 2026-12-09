import Foundation

/// 跨平台音质互通：把一首歌在各个源能给的档位汇总到一张菜单里。
/// 每个档位带来源和实测码率，播放时可以直接指定“就从这个源播这一档”。
@MainActor
final class QualityBridge {
    static let shared = QualityBridge()

    /// Every tier the sources can serve, tagged and de-duplicated by tier:
    /// one row per quality, holding the source that measures highest.
    func options(for track: Track, own: [AudioQualityOption],
                 budget: TimeInterval = 8) async -> [AudioQualityOption] {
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
        guard !candidates.isEmpty else { return Self.merged(all.map(Self.normalized)) }

        // 并发起跑，按顺序收；整体有一个预算，超时就只用已经回来的那些。
        let jobs = candidates.map { source in
            (source, Task { await UnblockResolver.qualityOptions(for: track, source: source) })
        }
        let collected = await withTaskGroup(of: (Int, [AudioQualityOption]?).self) { group in
            for (index, job) in jobs.enumerated() {
                group.addTask { (index, await job.value) }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(budget * 1_000_000_000))
                return (-1, nil)
            }
            var collected: [Int: [AudioQualityOption]] = [:]
            while let next = await group.next() {
                if next.0 < 0 { break }
                collected[next.0] = next.1 ?? []
            }
            group.cancelAll()
            return collected
        }
        var answers: [(AudioSourceID, [AudioQualityOption])] = []
        for (index, _) in jobs.enumerated() where collected[index] != nil {
            answers.append((candidates[index], collected[index] ?? []))
        }
        for job in jobs { job.1.cancel() }

        for (source, options) in answers {
            for option in options {
                var tagged = option
                tagged.sourceID = source
                tagged.sourceName = source.displayName
                all.append(tagged)
            }
        }
        return Self.merged(all.map(Self.normalized))
    }

    /// 平台爱把 128k 报成「高品质」。既然我们有实测码率，就用码率定档：
    /// 低于 200k 一律降成标准，200k–900k 算高品质，900k 以上才算无损。
    static func normalized(_ option: AudioQualityOption) -> AudioQualityOption {
        guard let bits = option.bitrate, bits > 0, bits.isFinite else { return option }
        let measured: AudioQuality
        if bits >= 900_000 { measured = .lossless }
        else if bits >= 200_000 { measured = .exhigh }
        else { measured = .standard }
        guard measured != option.quality else { return option }
        // 只会按实测往下修，不把标成无损的降成高品质又反过来改高。
        guard rank(option.quality) > rank(measured) || (option.quality == .higher && measured == .exhigh) else { return option }
        let title = AudioQualityOption.unifiedTitle(quality: measured, bitrate: Double(bits))
        return AudioQualityOption(quality: measured, title: title,
                                   sourceID: option.sourceID, sourceName: option.sourceName,
                                   bitrate: option.bitrate)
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
