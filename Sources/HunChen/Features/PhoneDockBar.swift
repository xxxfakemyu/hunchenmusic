import SwiftUI

/// 悬浮胶囊 Dock，两种形态之间用 matchedGeometry 连续变形：
/// - 常态：上面一条歌曲胶囊（封面 / 歌名 / 上一首·播放·下一首），
///   下面一条胶囊装「推荐 / 探索 / 我的」，跟原来底栏一样，只是悬浮起来。
/// - 向下拖：歌曲条滑进中间变成一颗胶囊，左边剩「推荐」圆、右边剩「搜索」圆（录屏里那一幕）。
/// - 向上推 / 滑回顶部：再合回常态。
///
/// 歌曲胶囊外框固定在原位，横滑是内容在里面走：旧歌滑出去、新歌从另一侧滑进来。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    @Binding var compact: Bool
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var morph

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
        .padding(.horizontal, 16)
        .padding(.bottom, 22)
        .offset(y: dragY)
        .animation(settle, value: compact)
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

    // MARK: 歌曲胶囊（外框固定，内容轮播）

    private func songCard(compact: Bool) -> some View {
        HStack(spacing: 9) {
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
        .padding(.horizontal, 10)
        .frame(height: compact ? 62 : 54)
        .frame(maxWidth: .infinity)
        .background(glass(Capsule()))
        .contentShape(Capsule())
        // 滑动时整颗胶囊轻微“按下去”，像系统 Dock 被按住的手感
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
        HStack(spacing: 9) {
            CachedAsyncImage(url: track?.album.picUrl?.resizedImageURL(160)) {
                Color.primary.opacity(0.09)
            }
            .frame(width: compact ? 38 : 34, height: compact ? 38 : 34)
            .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 8, style: .continuous))

            VStack(alignment: .leading, spacing: compact ? 2 : 1) {
                Text(track?.name ?? String(localized: "未在播放"))
                    .appFont(size: compact ? 15 : 14, weight: .semibold)
                    .lineLimit(1)
                if track != nil {
                    Text(track?.artistNames ?? "HunChen")
                        .appFont(size: compact ? 11 : 10)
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

        // 旧歌残影从当前位置继续滑出去
        ghostTrack = player.currentTrack
        ghostX = cardX
        ghostOpacity = 1

        if toLeft { player.next() } else { player.previous() }

        // 新歌先瞬移到外侧（这一步不带动画），再由弹簧推回中间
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
