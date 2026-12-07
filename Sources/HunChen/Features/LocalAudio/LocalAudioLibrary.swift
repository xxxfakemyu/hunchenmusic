import SwiftUI
import AVFoundation

struct LocalAudioTrack: Identifiable, Hashable {
    let id: String
    let url: URL
    let title: String
}

/// 本地音频导入：拷一份进沙盒，App 里有独立列表，删原文件也不影响。
@MainActor
final class LocalAudioStore: ObservableObject {
    static let shared = LocalAudioStore()

    @Published private(set) var tracks: [LocalAudioTrack] = []

    private var folder: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("LocalAudio", isDirectory: true)
    }

    private init() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        reload()
    }

    func reload() {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )) ?? []
        tracks = files
            .filter { ["mp3", "m4a", "flac", "wav", "aac", "aiff", "ogg"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { LocalAudioTrack(id: $0.lastPathComponent, url: $0,
                                   title: $0.deletingPathExtension().lastPathComponent) }
    }

    @discardableResult
    func importFile(from url: URL) -> Bool {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let target = folder.appendingPathComponent(url.lastPathComponent)
        do {
            if FileManager.default.fileExists(atPath: target.path) {
                try FileManager.default.removeItem(at: target)
            }
            try FileManager.default.copyItem(at: url, to: target)
            reload()
            return true
        } catch {
            return false
        }
    }

    func remove(_ track: LocalAudioTrack) {
        try? FileManager.default.removeItem(at: track.url)
        reload()
    }
}

/// 一个够用的本地播放器：播放/暂停、进度拖动、循环、下一首。
@MainActor
final class LocalAudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var current: LocalAudioTrack?
    @Published var isPlaying = false
    @Published var progress: Double = 0
    @Published var duration: Double = 0
    @Published var loops = false

    private var player: AVAudioPlayer?
    private var timer: Timer?

    func play(_ track: LocalAudioTrack) {
        if current == track, player != nil { toggle(); return }
        stop()
        guard let audio = try? AVAudioPlayer(contentsOf: track.url) else { return }
        audio.delegate = self
        audio.prepareToPlay()
        audio.numberOfLoops = loops ? -1 : 0
        audio.play()
        player = audio
        current = track
        duration = audio.duration
        isPlaying = true
        startTimer()
    }

    func toggle() {
        guard let player else { return }
        if player.isPlaying { player.pause(); isPlaying = false; stopTimer() }
        else { player.play(); isPlaying = true; startTimer() }
    }

    func seek(to ratio: Double) {
        guard let player else { return }
        player.currentTime = player.duration * min(max(ratio, 0), 1)
        progress = ratio
    }

    func stop() {
        player?.stop()
        player = nil
        stopTimer()
        isPlaying = false
        progress = 0
    }

    func setLoops(_ on: Bool) {
        loops = on
        player?.numberOfLoops = on ? -1 : 0
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let player = self.player, player.duration > 0 else { return }
                self.progress = player.currentTime / player.duration
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isPlaying = false
            self.stopTimer()
            self.progress = 0
        }
    }
}

struct LocalAudioView: View {
    @StateObject private var store = LocalAudioStore.shared
    @StateObject private var player = LocalAudioPlayer()
    @State private var showsImporter = false
    @State private var importFailed = false

    var body: some View {
        List {
            if store.tracks.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "music.note.list").appFont(size: 22)
                        Text("还没有本地歌").appFont(size: 17, weight: .semibold)
                        Text("点右上角加号，从「文件」里挑 mp3 / m4a / flac / wav")
                            .appFont(size: 12).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            } else {
                Section("本机文件") {
                    ForEach(store.tracks) { track in
                        Button {
                            player.play(track)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: player.current == track && player.isPlaying
                                      ? "pause.circle.fill" : "play.circle.fill")
                                    .foregroundStyle(UIStyleStore.shared.accent)
                                Text(track.title).lineLimit(1)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("删除", role: .destructive) { store.remove(track) }
                        }
                    }
                }
            }

            if let current = player.current {
                Section("正在播") {
                    Text(current.title).appFont(size: 17, weight: .semibold)
                    Slider(value: Binding(get: { player.progress },
                                          set: { player.seek(to: $0) }), in: 0...1)
                    HStack {
                        Text(time(player.progress * player.duration)).appFont(size: 12).monospacedDigit()
                        Spacer()
                        Text(time(player.duration)).appFont(size: 12).monospacedDigit()
                    }
                    Toggle("单曲循环", isOn: Binding(get: { player.loops },
                                                  set: { player.setLoops($0) }))
                    Button(player.isPlaying ? "暂停" : "播放") { player.toggle() }
                }
            }
        }
        .navigationTitle("本地音乐")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsImporter = true } label: { Image(systemName: "plus") }
            }
        }
        .fileImporter(isPresented: $showsImporter,
                      allowedContentTypes: [.audio],
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                urls.forEach { _ = store.importFile(from: $0) }
            case .failure:
                importFailed = true
            }
        }
        .alert("导入失败", isPresented: $importFailed) { Button("好", role: .cancel) {} }
    }

    private func time(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
