import SwiftUI

/// 播放页「⋯」→「音效」：淡入淡出、均衡器、夜间模式、空间环绕。
struct AudioEffectsPanel: View {
    @ObservedObject private var store = AudioEffectsStore.shared
    @ObservedObject private var settings = SettingsManager.shared

    private var lyricsScale: Binding<Double> {
        Binding(get: { settings.lyricsFontScale },
                set: { settings.lyricsFontScale = $0 })
    }
    @Environment(\.dismiss) private var dismiss

    private var percentage: (Double) -> String {
        { value in String(format: "%.0f%%", value * 100) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $store.fadeEnabled) {
                        Label("淡入淡出", systemImage: "speaker.wave.2")
                    }
                    if store.fadeEnabled {
                        HStack {
                            Text("时长")
                            Slider(value: $store.fadeSeconds, in: 0.3...5, step: 0.1)
                            Text(String(format: "%.1fs", store.fadeSeconds))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                } footer: {
                    Text("切歌时音量从 0 渐入，暂停时渐出，避免“啪”一下的爆音。")
                }

                Section {
                    Toggle(isOn: $store.eqEnabled) {
                        Label("均衡器", systemImage: "slider.horizontal.3")
                    }
                    if store.eqEnabled {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(AudioEffectsStore.Preset.allCases) { preset in
                                    Button(preset.rawValue) {
                                        withAnimation(.easeOut(duration: 0.18)) { store.apply(preset) }
                                    }
                                    .buttonStyle(.plain)
                                    .appFont(size: 13, weight: .semibold)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule().fill(store.eqBands == preset.gains
                                                       ? Theme.accent.opacity(0.28)
                                                       : Color.primary.opacity(0.07))
                                    )
                                }
                            }
                            .padding(.vertical, 2)
                        }

                        ForEach(Array(AudioEffectsStore.frequencies.indices), id: \.self) { index in
                            HStack(spacing: 10) {
                                Text(AudioEffectsStore.frequencyLabel(index))
                                    .appFont(size: 12, weight: .medium)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 38, alignment: .leading)
                                Slider(value: Binding(
                                    get: { store.eqBands.indices.contains(index) ? store.eqBands[index] : 0 },
                                    set: { newValue in
                                        guard store.eqBands.indices.contains(index) else { return }
                                        store.eqBands[index] = newValue
                                    }
                                ), in: -12...12, step: 0.5)
                                Text(String(format: "%+.1f", store.eqBands.indices.contains(index) ? store.eqBands[index] : 0))
                                    .appFont(size: 11)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .frame(width: 42, alignment: .trailing)
                            }
                        }
                        Button("恢复默认") { store.apply(.flat) }
                            .disabled(store.eqBands.allSatisfy { $0 == 0 })
                    }
                } footer: {
                    Text("31Hz–8kHz 九段，六个预设一键套用，改动立即作用到当前这首。")
                }

                Section {
                    HStack {
                        Text("歌词字号")
                        Slider(value: lyricsScale, in: 0.8...1.6, step: 0.05)
                        Text(String(format: "%.0f%%", settings.lyricsFontScale * 100))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 48, alignment: .trailing)
                    }
                    Text("示例歌词")
                        .appFont(size: 20 * CGFloat(settings.lyricsFontScale), weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                } header: {
                    Text("歌词")
                } footer: {
                    Text("0.8 到 1.6 倍，播放页歌词与翻译一起缩放。")
                }

                Section {
                    Toggle(isOn: $store.nightEnabled) {
                        Label("音量均衡（夜间）", systemImage: "moon.stars")
                    }
                    if store.nightEnabled {
                        slider("强度", value: $store.nightAmount, range: 0...1, display: percentage(store.nightAmount))
                    }
                } footer: {
                    Text("压住突然变大的声音，夜里听歌不会一段时间很轻、一段炸耳。")
                }

                Section {
                    Toggle(isOn: $store.spatialEnabled) {
                        Label("空间环绕", systemImage: "wave.3.right")
                    }
                    if store.spatialEnabled {
                        slider("空间感", value: $store.spatialAmount, range: 0...1, display: percentage(store.spatialAmount))
                    }
                } footer: {
                    Text("在立体声流上叠一层混响，做出包围感；幅度太大时会发闷，建议 30%–50%。")
                }
            }
            .navigationTitle("音效")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func slider(_ title: String, value: Binding<Double>,
                        range: ClosedRange<Double>, display: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(display)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }
}
