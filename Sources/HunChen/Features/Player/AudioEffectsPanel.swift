import SwiftUI

/// 播放页「⋯」→「音效」：淡入淡出、均衡器、夜间模式、空间环绕。
struct AudioEffectsPanel: View {
    @ObservedObject private var store = AudioEffectsStore.shared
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
                        slider("低频", value: $store.eqLow, range: -12...12, display: String(format: "%+.0f dB", store.eqLow))
                        slider("中频", value: $store.eqMid, range: -12...12, display: String(format: "%+.0f dB", store.eqMid))
                        slider("高频", value: $store.eqHigh, range: -12...12, display: String(format: "%+.0f dB", store.eqHigh))
                        Button("恢复默认") {
                            store.eqLow = 0
                            store.eqMid = 0
                            store.eqHigh = 0
                        }
                        .disabled(store.eqLow == 0 && store.eqMid == 0 && store.eqHigh == 0)
                    }
                } footer: {
                    Text("120Hz 低频、1kHz 中频、4.5kHz 高频三段，改动立即作用到当前这首。")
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
