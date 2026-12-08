import SwiftUI

/// 悬浮胶囊 Dock，按录屏/参考图的形态来：
/// 常态就是上下两块玻璃——上面一条更宽的歌曲胶囊（封面·歌名·上一首/播放/下一首），
/// 下面一条 tab 胶囊（推荐 / 探索 / 我的），两块轻微叠在一起，像系统 Dock 那样浮在内容上。
/// 向下拖：歌曲胶囊收进中间，留下左圆「推荐」+ 中胶囊 + 右圆「搜索」（录屏里拆开那一幕）。
/// 向上推 / 滑回顶部：再合回常态。
/// 横滑切歌是胶囊内部轮播，外框不动。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    @Binding var compact: Bool
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var morph
    @Namespace private var tabNS

    @State private var cardX: CGFloat = 0
    @State private var ghostTrack: Track?
    @State private var ghostX: CGFloat = 0
    @State private var ghostOpacity: Double = 1
    @State private var slotWidth: CGFloat = 260
    @State private var dragY: CGFloat = 0
    @State private var isSliding = false

    private var settle: Animation {
        reduceMotion ? .easeOut(duration: 0.16)
                    : .spring(response: 0.46, dampingFraction: 0.74, blendDuration: 0.12)
    }

    private var swapAnim: Animation {
        reduceMotion ? .easeOut(duration: 0.18)
                    : .spring(response: 0.42, dampingFraction: 0.86)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if compact { compactDock } else { stackedDock }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 20)
        .offset(y: dragY)
        .animation(settle, value: compact)
    }

    // MARK: 常态：歌条压着 tab 条

    private var stackedDock: some View {
        VStack(spacing: -16) {
            songCard(compact: false)
                .matchedGeometryEffect(id: "songCard", in: morph)
                .zIndex(1)
            tabStrip
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .bottom)),
                    removal: .opacity.combined(with: .scale(scale: 0.94, anchor: .bottom))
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

    // MARK: 歌曲胶囊（外框固定，内容轮播）

    private func songCard(compact: Bool) -> some View {
        HStack(spacing: 10) {
            ZStack(alignment: .leading) {
                if let ghostTrack {
                    songInfo(ghostTrack, compact: compact)
                        .offset(x: ghostX)
                        .opacity(ghostOpacity)
                }
                songInfo(player.currentTrack, compact: compact)
                    .offset(x: cardX)
                    .scaleEffect(cardX == 0 ? 1 : 0.985)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .task(id: proxy.size.width) { slotWidth = max(proxy.size.width, 160) }
                }
            }

            controls(compact: compact)
        }
        .padding(.horizontal, 12)
        .frame(height: compact ? 62 : 74)
        .frame(maxWidth: .infinity)
        .background(glass(Capsule()))
        .contentShape(Capsule())
        .scaleEffect(isSliding ? 0.972 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.7), value: isSliding)
        .simultaneousGesture(cardSwipe)
        .gesture(dockSwipe, including: .all)
        .onTapGesture {
            guard player.hasCurrentTrack else { return }
            player.showNowPlaying = true
        }
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

    private func songInfo(_ track: Track?, compact: Bool) -> some View {
        HStack(spacing: 10) {
            CachedAsyncImage(url: track?.album.picUrl?.resizedImageURL(200)) {
                Color.primary.opacity(0.09)
            }
            .frame(width: compact ? 38 : 46, height: compact ? 38 : 46)
            .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous))

            VStack(alignment: .leading, spacing: compact ? 2 : 3) {
                Text(track?.name ?? String(localized: "未在播放"))
                    .appFont(size: compact ? 15 : 17, weight: .semibold)
                    .lineLimit(1)
                if track != nil {
                    Text(track?.artistNames ?? "HunChen")
                        .appFont(size: compact ? 11 : 12)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func controls(compact: Bool) -> some View {
        if compact {
            PlayerPlayPauseButton(
                isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                size: 16, width: 30, tint: Color.primary, height: 30,
                action: player.togglePlayPause
            )
            .disabled(!player.hasCurrentTrack)
        } else {
            PlayerTransportButton(icon: "backward.fill", label: "上一首", size: 17,
                                  width: 34, tint: Color.primary, height: 34,
                                  disabled: player.isFMMode, action: player.previous)
            PlayerPlayPauseButton(
                isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                size: 19, width: 36, tint: Color.primary, height: 36,
                action: player.togglePlayPause
            )
            .disabled(!player.hasCurrentTrack)
            PlayerTransportButton(icon: "forward.fill", label: "下一首", size: 17,
                                  width: 34, tint: Color.primary, height: 34,
                                  action: player.next)
        }
    }

    /// 一条更宽的 tab 胶囊，选中态是可以用动画滑过去的高亮胶囊（系统 Dock 那种）。
    private var tabStrip: some View {
        HStack(spacing: 0) {
            stripTab(.home, icon: "house.fill", label: "主页")
            stripTab(.search, icon: "magnifyingglass", label: "搜索")
            stripTab(.library, icon: "person.fill", label: "我的")
        }
        .padding(.horizontal, 8)
        .frame(height: 74)
        .background(glass(Capsule()))
    }

    private func stripTab(_ tab: IOSTab, icon: String, label: LocalizedStringKey) -> some View {
        let isSelected = selection == tab
        return Button {
            if selection == tab { onSelect(tab) }
            else { withAnimation(settle) { selection = tab } }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .appFont(size: 21, weight: .semibold)
                Text(label)
                    .appFont(size: 10.5, weight: .semibold)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.72)))
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Theme.accent.opacity(0.16))
                        .matchedGeometryEffect(id: "tabPill", in: tabNS)
                }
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

    // MARK: 手势

    /// 横滑切歌：旧歌往一侧滑出、新歌从另一侧推进来，胶囊外框不动。
    private var cardSwipe: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard player.hasCurrentTrack, ghostTrack == nil,
                      abs(value.translation.width) > abs(value.translation.height) else { return }
                isSliding = true
                cardX = value.translation.width
            }
            .onEnded { value in
                isSliding = false
                let dx = value.translation.width
                guard abs(dx) > abs(value.translation.height),
                      player.hasCurrentTrack, ghostTrack == nil else {
                    withAnimation(swapAnim) { cardX = 0 }
                    return
                }
                if abs(dx) > 56 {
                    slide(toLeft: dx < 0)
                } else {
                    withAnimation(swapAnim) { cardX = 0 }
                }
            }
    }

    private func slide(toLeft: Bool) {
        let width = max(slotWidth, 200)

        ghostTrack = player.currentTrack
        ghostX = cardX
        ghostOpacity = 1

        if toLeft { player.next() } else { player.previous() }

        cardX = toLeft ? width : -width

        withAnimation(swapAnim) {
            cardX = 0
            ghostX = toLeft ? -width : width
            ghostOpacity = 0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            ghostTrack = nil
            ghostX = 0
            ghostOpacity = 1
        }
    }

    /// 竖向：向下拖 → 收成左圆 / 歌 / 右圆；向上拖 → 回常态。
    private var dockSwipe: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                dragY = max(-10, min(10, value.translation.height * 0.12))
            }
            .onEnded { value in
                dragY = 0
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                let dy = value.translation.height
                let velocity = value.predictedEndTranslation.height
                let wantsCompact: Bool
                if abs(dy) < 18 {
                    guard abs(velocity) > 60 else { return }
                    wantsCompact = velocity > 0
                } else {
                    wantsCompact = dy > 0
                }
                guard wantsCompact != compact else { return }
                withAnimation(settle) { compact = wantsCompact }
            }
    }

    private func glass<S: InsettableShape>(_ shape: S) -> some View {
        DockGlassBackground(shape: shape)
            .shadow(color: .black.opacity(0.2), radius: 16, y: 8)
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
