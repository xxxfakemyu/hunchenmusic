import SwiftUI

/// 悬浮胶囊 Dock，两种形态之间用 matchedGeometry 连续变形：
/// - 常态：上面一条歌曲胶囊（封面 / 歌名 / 上一首·播放·下一首），
///   下面一条胶囊装「推荐 / 探索 / 我的」，跟原来底栏一样，只是悬浮起来。
/// - 向下拖：歌曲条滑进中间变成一颗胶囊，左边剩「推荐」圆、右边剩「搜索」圆（录屏里那一幕）。
/// - 向上推 / 滑回顶部：再合回常态。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    @Binding var compact: Bool
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var morph

    @State private var cardOffset: CGFloat = 0
    @State private var dragY: CGFloat = 0
    @State private var dragging = false

    private var settle: Animation {
        reduceMotion ? .easeOut(duration: 0.16)
                    : .spring(response: 0.46, dampingFraction: 0.74, blendDuration: 0.12)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if compact { compactDock } else { stackedDock }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 22)
        .offset(y: dragY)
        .animation(settle, value: compact)
        .gesture(dockSwipe, including: .all)
    }

    // MARK: 常态：歌条在上 + 三个 tab

    private var stackedDock: some View {
        VStack(spacing: 8) {
            songCard(compact: false)
                .matchedGeometryEffect(id: "songCard", in: morph)
            tabStrip
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.86, anchor: .bottom)),
                    removal: .opacity.combined(with: .scale(scale: 0.86, anchor: .bottom))
                ))
        }
    }

    private var compactDock: some View {
        HStack(spacing: 10) {
            circleTab(.home, icon: "house", label: "推荐")
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.7, anchor: .leading)),
                    removal: .opacity.combined(with: .scale(scale: 0.7, anchor: .leading))
                ))
            songCard(compact: true)
                .matchedGeometryEffect(id: "songCard", in: morph)
            circleTab(.search, icon: "magnifyingglass", label: "搜索")
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.7, anchor: .trailing)),
                    removal: .opacity.combined(with: .scale(scale: 0.7, anchor: .trailing))
                ))
        }
    }

    /// 两个形态共用的一张歌曲卡，靠 matchedGeometry 连续缩放位移。
    private func songCard(compact: Bool) -> some View {
        HStack(spacing: compact ? 9 : 9) {
            cover(size: compact ? 38 : 34, radius: compact ? 10 : 8)

            VStack(alignment: .leading, spacing: compact ? 2 : 1) {
                Text(player.currentTrack?.name ?? String(localized: "未在播放"))
                    .appFont(size: compact ? 15 : 14, weight: .semibold)
                    .lineLimit(1)
                if player.hasCurrentTrack {
                    Text(player.currentTrack?.artistNames ?? "HunChen")
                        .appFont(size: compact ? 11 : 10)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if compact {
                PlayerPlayPauseButton(
                    isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                    size: 16, width: 30, tint: Color.primary, height: 30,
                    action: player.togglePlayPause
                )
                .disabled(!player.hasCurrentTrack)
            } else {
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
        }
        .padding(.horizontal, 10)
        .frame(height: compact ? 62 : 54)
        .frame(maxWidth: .infinity)
        .background(glass(Capsule()))
        .contentShape(Capsule())
        .offset(x: cardOffset)
        .simultaneousGesture(cardSwipe)
        .onTapGesture {
            guard player.hasCurrentTrack else { return }
            player.showNowPlaying = true
        }
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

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

    // MARK: 手势：向下拖进去，向上拖出来

    private var dockSwipe: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                dragging = true
                // 跟手位移，给一点拖动反馈；最多 10pt，别飘。
                dragY = max(-10, min(10, value.translation.height * 0.12))
            }
            .onEnded { value in
                guard abs(value.translation.height) > abs(value.translation.width) else {
                    dragY = 0
                    dragging = false
                    return
                }
                let dy = value.translation.height
                let velocity = value.predictedEndTranslation.height
                dragY = 0
                dragging = false

                // 向下（dy > 0）→ 收成左圆 / 歌 / 右圆；向上 → 回到常态。
                let wantsCompact: Bool
                if abs(dy) < 18 {
                    // 甩动为主：用手指预测落点判断方向，避免小抖动改变状态。
                    guard abs(velocity) > 60 else { return }
                    wantsCompact = velocity > 0
                } else {
                    wantsCompact = dy > 0
                }
                guard wantsCompact != compact else { return }
                withAnimation(settle) { compact = wantsCompact }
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
            .shadow(color: .black.opacity(0.2), radius: 14, y: 6)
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
