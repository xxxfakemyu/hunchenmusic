// SPDX-License-Identifier: GPL-3.0-only
// Adapted from MeloX a41ea0e1 (GPL-3.0-only). See ThirdPartyNotices/MeloX.md.
#if os(iOS) || HUNCHEN_STREAMING_TESTS
@preconcurrency import AVFoundation

enum AudioPlaybackState: Equatable { case idle, loading, paused, playing }

@MainActor
final class AudioPlaybackDeck: NSObject, @preconcurrency AudioPlayerDelegate {
    var onStateChanged: (() -> Void)?
    var onSeekCompleted: (() -> Void)?
    var onEnded: (() -> Void)?
    var onFailure: ((Error) -> Void)?
    /// 引擎重试多次仍然起不来（会话被电话/别的 App 收走、硬件占用）。
    /// 上层据此重新装配资源，而不是把用户扔在“界面在播、其实没声”的状态里。
    var onPlaybackStalled: (() -> Void)?

    private(set) var state: AudioPlaybackState = .idle
    private(set) var itemIdentifier: Int?
    private(set) var itemID: UUID?
    private(set) var error: Error?
    private(set) var channelCount: AVAudioChannelCount = 2
    private var player: AudioPlayer?
    private var loadContinuation: CheckedContinuation<Bool, Never>?
    private var source: URL?
    private var finishedPosition: TimeInterval?
    private var currentEntryID: AudioEntryId?
    private var initialSeek: TimeInterval?
    private var isSeeking = false
    private var wantsPlayback = false
    private var resumeAttempt = 0
    private var resumeRetryWork: DispatchWorkItem?
    private var playbackRate: Float = 1
    private var outputVolume: Float = 1
    private var eqNode: AVAudioUnitEQ?
    private var dynamicsNode: AVAudioUnitEffect?
    private var reverbNode: AVAudioUnitReverb?
    private var fadeTimer: Timer?
    private var pendingFadeTarget: Float?
    var httpDataSink: ((HTTPAudioDataChunk) -> Void)?
    var sampleSink: ((AVAudioPCMBuffer) -> Void)?

    var hasCurrentItem: Bool { itemID != nil }
    var sourceURL: URL? { source }
    var isReady: Bool { state == .playing || state == .paused }
    var currentPlaybackTime: TimeInterval? {
        guard let player, !isSeeking, initialSeek == nil else { return nil }
        return finishedPosition ?? max(player.progress, 0)
    }
    func playbackDuration(referenceDuration: TimeInterval) -> TimeInterval? {
        Self.validatedDuration(player?.exactDuration, referenceDuration: referenceDuration)
    }

    /// Some external streams contain bogus packet/frame counts. Even a parser's
    /// "exact" duration must agree with the catalog before replacing its clock.
    /// Shorter media remains valid (for example a 30-second preview).
    static func validatedDuration(_ duration: TimeInterval?, referenceDuration: TimeInterval) -> TimeInterval? {
        guard let duration, duration.isFinite, duration > 0 else { return nil }
        if referenceDuration.isFinite, referenceDuration > 0,
           duration > referenceDuration + max(30, referenceDuration * 0.2) {
            return nil
        }
        return duration
    }
    var rate: Float {
        get { state == .playing ? playbackRate : 0 }
        set {
            if newValue == 0 { pause() }
            else {
                playbackRate = newValue
                player?.rate = newValue
                play()
            }
        }
    }
    var volume: Float {
        get { outputVolume }
        set {
            outputVolume = newValue
            if isReady { player?.volume = newValue }
        }
    }

    func load(_ source: URL, identifier: Int? = nil,
              startAt: TimeInterval = 0, autoplay: Bool = false, bufferDuration: TimeInterval = 8) async -> Bool {
        clear()
        let id = UUID()
        itemID = id
        itemIdentifier = identifier
        self.source = source
        wantsPlayback = autoplay
        initialSeek = max(startAt, 0)
        isSeeking = true
        transition(to: .loading)
        let format = await AudioPlaybackFormat.load(from: source)
        guard itemID == id, !Task.isCancelled else { return false }
        let player = AudioPlayer(
            configuration: AudioPlayerConfiguration(
                bufferSizeInSeconds: max(bufferDuration, 8),
                secondsRequiredToStartPlaying: 0.3, gracePeriodAfterSeekInSeconds: 0.1),
            outputFormat: format, httpDataSink: httpDataSink)
        self.player = player
        channelCount = format?.channelCount ?? 2
        player.volume = 0
        player.delegate = self
        installAudioEffects(on: player)
        if let sampleSink {
            player.frameFiltering.add(entry: "hunchen.spectrum") { buffer, _ in sampleSink(buffer) }
        }
        return await withCheckedContinuation { continuation in
            loadContinuation = continuation
            player.play(url: source)
        }
    }

    func play() {
        wantsPlayback = true
        #if os(iOS)
        zzTrace("deck.play playerState=\(String(describing: player?.state)) progress=\(String(describing: player?.progress))")
        #endif
        resumeAttempt = 0
        attemptPlayback()
    }

    /// 一次 resume 不等于起来了：系统会话被电话/别的 App 拿走时，`resume()`
    /// 只是安静地失败、播放器停在 paused，而队列层已经以为在播。
    /// 这里按 0.2/0.5/1/2 秒重试，都失败才通知上层重新装配。
    private func attemptPlayback() {
        resumeRetryWork?.cancel()
        resumeRetryWork = nil
        guard wantsPlayback, let player else { return }
        if state == .playing { resumeAttempt = 0; return }
        #if os(iOS)
        // 被打断之后系统可能已经把会话收回去了，先把会话要回来再起引擎。
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        if player.state == .stopped { seek(to: 0) }
        player.resume()
        // Only report playing once the underlying player accepted the resume.
        if isReady, player.state != .paused {
            resumeAttempt = 0
            transition(to: .playing)
            return
        }
        guard resumeAttempt < 4 else { onPlaybackStalled?(); return }
        let delay = [0.2, 0.5, 1.0, 2.0][resumeAttempt]
        resumeAttempt += 1
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.attemptPlayback() }
        }
        resumeRetryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func play(atRate rate: Float) { self.rate = rate }

    func pause() {
        wantsPlayback = false
        resumeAttempt = 0
        resumeRetryWork?.cancel()
        resumeRetryWork = nil
        // A muted seek keeps decoding until it can settle at the requested sample.
        if !isSeeking {
            if AudioEffectsStore.shared.fadeEnabled, let player, player.volume > 0.01 {
                fade(to: 0)
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(AudioEffectsStore.shared.fadeSeconds * 1_000_000_000))
                    guard let self, !self.wantsPlayback else { return }
                    player.pause()
                    player.volume = self.outputVolume
                    if self.hasCurrentItem { self.transition(to: .paused) }
                }
            } else {
                player?.pause()
                if hasCurrentItem { transition(to: .paused) }
            }
        }
    }

    func seek(to seconds: TimeInterval) {
        guard let player else { initialSeek = max(seconds, 0); return }
        isSeeking = true
        finishedPosition = nil
        player.volume = 0
        transition(to: .loading)
        if player.state == .stopped, let source {
            initialSeek = max(seconds, 0)
            currentEntryID = nil
            player.play(url: source)
            return
        }
        player.seek(to: max(seconds, 0))
        player.resume()
    }

    func clear() {
        fadeTimer?.invalidate()
        fadeTimer = nil
        eqNode = nil
        dynamicsNode = nil
        reverbNode = nil
        resumeAttempt = 0
        resumeRetryWork?.cancel()
        resumeRetryWork = nil
        itemID = nil
        itemIdentifier = nil
        source = nil
        finishedPosition = nil
        currentEntryID = nil
        player?.delegate = nil
        player?.stop()
        player = nil
        initialSeek = nil
        isSeeking = false
        wantsPlayback = false
        playbackRate = 1
        error = nil
        loadContinuation?.resume(returning: false)
        loadContinuation = nil
        transition(to: .idle)
    }

    // MARK: - 音效

    /// 每条音轨都会新建一个 `AudioPlayer`，音效节点跟着新建并串在
    /// rateNode 之后：EQ → 动态压缩（夜间）→ 混响（空间）。
    private func installAudioEffects(on player: AudioPlayer) {
        let eq = AVAudioUnitEQ(numberOfBands: AudioEffectsStore.frequencies.count)
        for (index, band) in eq.bands.enumerated() {
            let hz = Float(AudioEffectsStore.frequencies[index])
            band.filterType = index == 0 ? .lowShelf : (index == eq.bands.count - 1 ? .highShelf : .parametric)
            band.frequency = hz
            band.bandwidth = index == 0 || index == eq.bands.count - 1 ? 1.2 : 0.7
            band.bypass = false
        }
        eq.bypass = true

        let dynamics = Self.makeDynamicsNode()
        dynamics.bypass = true

        let reverb = AVAudioUnitReverb()
        reverb.loadFactoryPreset(.mediumRoom)
        reverb.wetDryMix = 0

        player.attach(nodes: [eq, dynamics, reverb])
        eqNode = eq
        dynamicsNode = dynamics
        reverbNode = reverb
        applyAudioEffects()
    }

    private static func makeDynamicsNode() -> AVAudioUnitEffect {
        let description = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: kAudioUnitSubType_DynamicsProcessor,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0)
        return AVAudioUnitEffect(audioComponentDescription: description)
    }

    /// 把面板里的开关和数值同步到当前音频图。
    func applyAudioEffects() {
        let settings = AudioEffectsStore.shared
        eqNode?.bypass = !settings.eqEnabled
        if let bands = eqNode?.bands {
            for (index, band) in bands.enumerated() where index < settings.eqBands.count {
                band.gain = Float(settings.eqBands[index])
            }
        }

        if let dynamics = dynamicsNode {
            dynamics.bypass = !settings.nightEnabled
            if let tree = dynamics.auAudioUnit.parameterTree {
                let amount = Float(min(max(settings.nightAmount, 0), 1))
                tree.parameter(withAddress: AUParameterAddress(0))?.value = -12 - amount * 18   // 阈值
                tree.parameter(withAddress: AUParameterAddress(1))?.value = 6 + amount * 10     // 余量
                tree.parameter(withAddress: AUParameterAddress(6))?.value = -amount * 2         // 总增益
            }
        }

        if let reverb = reverbNode {
            reverb.bypass = !settings.spatialEnabled
            reverb.wetDryMix = Float(min(max(settings.spatialAmount, 0), 1) * 55)
        }
    }

    /// 音量渐变：淡入淡出与暂停时共用一条 60fps 的定时 ramp。
    private func fade(to target: Float) {
        fadeTimer?.invalidate()
        pendingFadeTarget = target
        let duration = max(AudioEffectsStore.shared.fadeSeconds, 0.3)
        let start = player?.volume ?? 0
        let startTime = Date()
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self, let player = self.player else {
                    timer.invalidate()
                    return
                }
                let progress = min(1, Date().timeIntervalSince(startTime) / duration)
                player.volume = start + (target - start) * Float(progress)
                if progress >= 1 {
                    timer.invalidate()
                    self.fadeTimer = nil
                    self.pendingFadeTarget = nil
                }
            }
        }
    }

    private func transition(to newState: AudioPlaybackState) {
        guard state != newState else { return }
        state = newState
        onStateChanged?()
    }

    func audioPlayerDidStartPlaying(player: AudioPlayer, with entryId: AudioEntryId) {
        guard player === self.player else { return }
        currentEntryID = entryId
        guard let target = initialSeek else { return }
        initialSeek = nil
        player.seek(to: target)
    }

    func audioPlayerStateChanged(player: AudioPlayer,
                                 with newState: AudioPlayerState, previous: AudioPlayerState) {
        guard player === self.player else { return }
        switch newState {
        case .playing:
            guard initialSeek == nil, !player.isSeeking, player.state == .playing else { return }
            let completedSeek = isSeeking
            isSeeking = false
            if !wantsPlayback { player.pause() }
            if wantsPlayback, AudioEffectsStore.shared.fadeEnabled {
                fade(to: outputVolume)
            } else {
                player.volume = outputVolume
            }
            transition(to: wantsPlayback ? .playing : .paused)
            loadContinuation?.resume(returning: true)
            loadContinuation = nil
            if completedSeek { onSeekCompleted?() }
        case .bufferring, .running:
            transition(to: .loading)
        case .paused:
            guard !isSeeking else { break }
            transition(to: .paused)
            // 系统把播放器按停（会话被收走/硬件切换）时自己再拉一次。
            if wantsPlayback, resumeAttempt == 0 { attemptPlayback() }
        case .ready, .stopped, .error, .disposed:
            break
        }
    }

    func audioPlayerDidFinishPlaying(player: AudioPlayer, entryId: AudioEntryId,
                                     stopReason: AudioPlayerStopReason, progress: Double, duration: Double) {
        #if os(iOS)
        zzTrace("deck.didFinish reason=\(stopReason) progress=\(progress) duration=\(duration) same=\(player === self.player) entryMatch=\(currentEntryID == entryId)")
        #endif
        guard player === self.player, currentEntryID == entryId, stopReason == .eof else { return }
        finishedPosition = progress
        isSeeking = false
        wantsPlayback = false
        loadContinuation?.resume(returning: false)
        loadContinuation = nil
        transition(to: .paused)
        onEnded?()
    }
    func audioPlayerUnexpectedError(player: AudioPlayer, error: AudioPlayerError) {
        guard player === self.player else { return }
        self.error = error
        isSeeking = false
        wantsPlayback = false
        transition(to: .paused)
        loadContinuation?.resume(returning: false)
        loadContinuation = nil
        onFailure?(error)
    }
    func audioPlayerDidFinishBuffering(player: AudioPlayer, with entryId: AudioEntryId) {}
    func audioPlayerDidCancel(player: AudioPlayer, queuedItems: [AudioEntryId]) {}
    func audioPlayerDidReadMetadata(player: AudioPlayer, metadata: [String: String]) {}
}

#endif
