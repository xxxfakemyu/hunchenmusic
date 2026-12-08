import SwiftUI

/// 悬浮胶囊 Dock：平时三个独立胶囊（推荐 / 歌曲 / 探索）浮在内容上；
/// 在 Dock 上往下拉一下，歌曲才收进同一块胶囊里，跟视频一样再拉回去。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    /// 由外层驱动：页面从顶部下拉时置 true，上推时置 false。
    @Binding var merged: Bool
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var cardOffset: CGFloat = 0
    @State private var pullOffset: CGFloat = 0

    private var settle: Animation {
        reduceMotion ? .easeOut(duration: 0.15)
                    : .spring(response: 0.42, dampingFraction: 0.8)
    }

    private var activeTab: IOSTab { selection }

    var body: some View {
        Group {
            if merged { mergedDock } else { floatingDock }
        }
        .animation(.spring(response: 0.40, dampingFraction: 0.82), value: merged)
        .padding(.horizontal, 18)
        .padding(.bottom, 26)
        .offset(y: min(0, pullOffset) * 0.35)
        .simultaneousGesture(mergeGesture)
    }

    // MARK: 分离态：三个独立胶囊

    private var floatingDock: some View {
        HStack(spacing: 10) {
            circleTab(.home, icon: "house", label: "推荐")
            songPill
            circleTab(.search, icon: "magnifyingglass", label: "探索")
        }
        .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .bottom)))
    }

    private func circleTab(_ tab: IOSTab, icon: String, label: LocalizedStringKey) -> some View {
        let isSelected = activeTab == tab
        return Button {
            if selection == tab { onSelect(tab) }
            else { withAnimation(settle) { selection = tab } }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .appFont(size: 19, weight: .semibold)
                    .symbolVariant(.fill)
                Text(label)
                    .appFont(size: 9, weight: .semibold)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.78)))
            .frame(width: 54, height: 54)
            .background(glass(Capsule()))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var songPill: some View {
        Button {
            guard player.hasCurrentTrack else { return }
            player.showNowPlaying = true
        } label: {
            HStack(spacing: 9) {
                CachedAsyncImage(url: player.currentTrack?.album.picUrl?.resizedImageURL(128)) {
                    Color.primary.opacity(0.09)
                }
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(player.currentTrack?.name ?? String(localized: "未在播放"))
                        .appFont(size: 14, weight: .semibold)
                        .lineLimit(1)
                    if player.hasCurrentTrack {
                        Text(player.currentTrack?.artistNames ?? "HunChen")
                            .appFont(size: 10)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                PlayerPlayPauseButton(
                    isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                    size: 15, width: 30, tint: Color.primary, height: 30,
                    action: player.togglePlayPause
                )
                .disabled(!player.hasCurrentTrack)
            }
            .padding(.horizontal, 9)
            .frame(height: 54)
            .frame(maxWidth: .infinity)
            .background(glass(Capsule()))
            .contentShape(Capsule())
            .offset(x: cardOffset)
            .gesture(cardSwipe)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

    // MARK: 融合态：一块胶囊，歌曲在上、tab 在下

    private var mergedDock: some View {
        VStack(spacing: 2) {
            HStack(spacing: 9) {
                CachedAsyncImage(url: player.currentTrack?.album.picUrl?.resizedImageURL(128)) {
                    Color.primary.opacity(0.09)
                }
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(player.currentTrack?.name ?? String(localized: "未在播放"))
                        .appFont(size: 14, weight: .semibold)
                        .lineLimit(1)
                    if player.hasCurrentTrack {
                        Text(player.currentTrack?.artistNames ?? "HunChen")
                            .appFont(size: 10)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                PlayerTransportButton(icon: "backward.fill", label: "上一首", size: 14,
                                      width: 28, tint: Color.primary, height: 28,
                                      disabled: player.isFMMode, action: player.previous)
                PlayerPlayPauseButton(
                    isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                    size: 17, width: 32, tint: Color.primary, height: 32,
                    action: player.togglePlayPause
                )
                PlayerTransportButton(icon: "forward.fill", label: "下一首", size: 14,
                                      width: 28, tint: Color.primary, height: 28,
                                      action: player.next)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .gesture(cardSwipe)

            Divider().opacity(0.25).padding(.horizontal, 12)

            HStack(spacing: 0) {
                mergedTab(.home, icon: "house", label: "推荐")
                mergedTab(.search, icon: "magnifyingglass", label: "探索")
                mergedTab(.library, icon: "person.fill", label: "我的")
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
        }
        .background(glass(RoundedRectangle(cornerRadius: 26, style: .continuous)))
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .transition(.opacity.combined(with: .scale(scale: 1.04, anchor: .bottom)))
    }

    private func mergedTab(_ tab: IOSTab, icon: String, label: LocalizedStringKey) -> some View {
        let isSelected = activeTab == tab
        return Button {
            if selection == tab { onSelect(tab) }
            else { withAnimation(settle) { selection = tab } }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .appFont(size: 14, weight: .semibold)
                    .symbolVariant(.fill)
                Text(label)
                    .appFont(size: 11, weight: .semibold)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.7)))
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background {
                if isSelected { Capsule().fill(Theme.accent.opacity(0.16)) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 手势

    /// 下拉融合、上推分开；水平方向留给横滑切歌。
    private var mergeGesture: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                pullOffset = value.translation.height
            }
            .onEnded { value in
                defer { withAnimation(settle) { pullOffset = 0 } }
                guard abs(value.translation.height) > abs(value.translation.width),
                      abs(value.translation.height) > 34 else { return }
                withAnimation(settle) { merged = value.translation.height > 0 }
            }
    }

    private var cardSwipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height),
                      player.hasCurrentTrack else { return }
                cardOffset = value.translation.width * 0.5
            }
            .onEnded { value in
                let dx = value.translation.width
                withAnimation(settle) { cardOffset = 0 }
                guard player.hasCurrentTrack, abs(dx) > abs(value.translation.height),
                      abs(dx) > 64 else { return }
                if dx < 0 { player.next() } else { player.previous() }
            }
    }

    private func glass<S: InsettableShape>(_ shape: S) -> some View {
        DockGlassBackground(shape: shape)
            .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
    }
}

/// 毛玻璃底：正常模式半透明，系统开了「降低透明度」就换成不透明底，
/// 两种情况文字都保持足够对比，不会糊成一团。
struct DockGlassBackground<S: InsettableShape>: View {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if reduceTransparency {
                shape.fill(solidColor)
            } else {
                shape.fill(.ultraThinMaterial)
                shape.fill(scrimColor)
            }
        }
        .overlay {
            shape.strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.35), lineWidth: 1)
        }
    }

    private var solidColor: Color {
        colorScheme == .dark
            ? Color(red: 0.12, green: 0.12, blue: 0.14)
            : Color(red: 0.97, green: 0.97, blue: 0.98)
    }

    /// 压一层同色薄纱，避免背景太花时字看不清。
    private var scrimColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.34)
    }
}
