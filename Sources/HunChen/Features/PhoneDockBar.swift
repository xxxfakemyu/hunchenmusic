import SwiftUI

/// 悬浮胶囊 Dock，两种形态：
/// - 常态（compact = false）：上面一条歌曲胶囊，下面「推荐 / 探索 / 我的」那条胶囊，
///   跟原来底栏一样，只是变成悬浮。
/// - 下拉后（compact = true）：左圆「推荐」+ 中间歌曲胶囊 + 右圆「搜索」，录屏里拆开那一幕。
/// 再往上推、或滑回顶部，就收回常态。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    @Binding var compact: Bool
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var cardOffset: CGFloat = 0

    private var settle: Animation {
        reduceMotion ? .easeOut(duration: 0.15)
                    : .spring(response: 0.42, dampingFraction: 0.8)
    }

    var body: some View {
        Group {
            if compact { compactDock } else { stackedDock }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 22)
        .animation(settle, value: compact)
        .simultaneousGesture(dockSwipe)
    }

    // MARK: 常态：歌曲在上，三个 tab 在下

    private var stackedDock: some View {
        VStack(spacing: 8) {
            songBar
            tabStrip
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
    }

    /// 一条独立的歌曲胶囊：封面、歌名歌手、上一首 / 播放 / 下一首。
    private var songBar: some View {
        HStack(spacing: 9) {
            cover(size: 34, radius: 8)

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

            PlayerTransportButton(icon: "backward.fill", label: "上一首", size: 13,
                                  width: 26, tint: Color.primary, height: 26,
                                  disabled: player.isFMMode, action: player.previous)
            PlayerPlayPauseButton(
                isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                size: 15, width: 30, tint: Color.primary, height: 30,
                action: player.togglePlayPause
            )
            .disabled(!player.hasCurrentTrack)
            PlayerTransportButton(icon: "forward.fill", label: "下一首", size: 13,
                                  width: 26, tint: Color.primary, height: 26,
                                  action: player.next)
        }
        .padding(.horizontal, 10)
        .frame(height: 54)
        .frame(maxWidth: .infinity)
        .background(glass(Capsule()))
        .contentShape(Capsule())
        .offset(x: cardOffset)
        .highPriorityGesture(cardSwipe)
        .onTapGesture {
            guard player.hasCurrentTrack else { return }
            player.showNowPlaying = true
        }
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

    /// 原来那三个 tab，收进一条胶囊里。
    private var tabStrip: some View {
        HStack(spacing: 0) {
            stripTab(.home, icon: "house.fill", label: "推荐")
            stripTab(.search, icon: "magnifyingglass", label: "探索")
            stripTab(.library, icon: "person.fill", label: "我的")
        }
        .padding(.horizontal, 6)
        .frame(height: 56)
        .background(glass(Capsule()))
    }

    private func stripTab(_ tab: IOSTab, icon: String, label: LocalizedStringKey) -> some View {
        let isSelected = selection == tab
        return Button {
            if selection == tab { onSelect(tab) }
            else { withAnimation(settle) { selection = tab } }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .appFont(size: 17, weight: .semibold)
                Text(label)
                    .appFont(size: 9.5, weight: .semibold)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.72)))
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background {
                if isSelected { Capsule().fill(Theme.accent.opacity(0.14)) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: 下拉后：左圆 + 中歌 + 右圆

    private var compactDock: some View {
        HStack(spacing: 10) {
            circleTab(.home, icon: "house", label: "推荐")
            songPill
            circleTab(.search, icon: "magnifyingglass", label: "搜索")
        }
        .transition(.opacity.combined(with: .scale(scale: 1.04, anchor: .bottom)))
    }

    private func circleTab(_ tab: IOSTab, icon: String, label: LocalizedStringKey) -> some View {
        let isSelected = selection == tab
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
                cover(size: 38, radius: 10)

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.currentTrack?.name ?? String(localized: "未在播放"))
                        .appFont(size: 15, weight: .semibold)
                        .lineLimit(1)
                    if player.hasCurrentTrack {
                        Text(player.currentTrack?.artistNames ?? "HunChen")
                            .appFont(size: 11)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                PlayerPlayPauseButton(
                    isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                    size: 16, width: 30, tint: Color.primary, height: 30,
                    action: player.togglePlayPause
                )
                .disabled(!player.hasCurrentTrack)
            }
            .padding(.horizontal, 9)
            .frame(height: 62)
            .frame(maxWidth: .infinity)
            .background(glass(Capsule()))
            .contentShape(Capsule())
            .offset(x: cardOffset)
            .gesture(cardSwipe)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

    // MARK: 手势

    /// Dock 上往下拖 → 拆成左圆 / 中间歌 / 右圆；往上推 → 回常态。
    private var dockSwipe: some Gesture {
        DragGesture(minimumDistance: 14)
            .onEnded { value in
                guard abs(value.translation.height) > abs(value.translation.width),
                      abs(value.translation.height) > 34 else { return }
                withAnimation(settle) {
                    compact = value.translation.height > 0
                }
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

    // MARK: 组件

    private func cover(size: CGFloat, radius: CGFloat) -> some View {
        CachedAsyncImage(url: player.currentTrack?.album.picUrl?.resizedImageURL(160)) {
            Color.primary.opacity(0.09)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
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
