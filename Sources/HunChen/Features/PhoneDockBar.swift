import SwiftUI

/// 照 Beans-Music 的底栏做法：
/// 上面一张圆角 18 的迷你播放卡（封面·歌名·上一首/播放/下一首），
/// 下面一条胶囊 tab 栏，选中态是一颗跟着手指走的胶囊——按住横着拖，
/// 胶囊会顺着拖动滑到对应 tab 上并切换，跟系统 Dock 一样。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService

    @State private var cardX: CGFloat = 0
    @State private var ghostTrack: Track?
    @State private var ghostX: CGFloat = 0
    @State private var ghostOpacity: Double = 1
    @State private var slotWidth: CGFloat = 260
    @State private var isSliding = false

    @State private var dragPillX: CGFloat?
    @State private var isDraggingTabs = false

    private let tabHeight: CGFloat = 56
    private let innerInset: CGFloat = 4
    private let controlSize: CGFloat = 32
    private let coverSize: CGFloat = 36

    private var settle: Animation { .spring(response: 0.35, dampingFraction: 0.82) }
    private var swapAnim: Animation { .spring(response: 0.42, dampingFraction: 0.86) }

    private var tabs: [(tab: IOSTab, title: LocalizedStringKey, icon: String)] {
        [
            (.home, "主页", "house"),
            (.search, "搜索", "magnifyingglass"),
            (.library, "我的", "person"),
        ]
    }

    var body: some View {
        VStack(spacing: 8) {
            miniPlayerCard
            tabCapsule
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    // MARK: 迷你播放卡

    private var miniPlayerCard: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .leading) {
                if let ghostTrack {
                    songInfo(ghostTrack).offset(x: ghostX).opacity(ghostOpacity)
                }
                songInfo(player.currentTrack).offset(x: cardX)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
            .background {
                GeometryReader { proxy in
                    Color.clear.task(id: proxy.size.width) { slotWidth = max(proxy.size.width, 160) }
                }
            }

            Button { player.previous() } label: {
                Image(systemName: "backward.fill")
                    .appFont(size: 13, weight: .semibold)
                    .foregroundStyle(.primary)
                    .frame(width: controlSize, height: controlSize)
                    .contentShape(Circle())
            }
            .buttonStyle(GlassPressButtonStyle())
            .disabled(player.isFMMode)

            Button { player.togglePlayPause() } label: {
                PlayerPlayPauseButton(
                    isPlaying: player.isPlaying, isLoading: player.showsPlaybackLoading,
                    size: 16, width: controlSize, tint: Color.primary, height: controlSize,
                    action: player.togglePlayPause
                )
            }
            .buttonStyle(.plain)
            .disabled(!player.hasCurrentTrack)

            Button { player.next() } label: {
                Image(systemName: "forward.fill")
                    .appFont(size: 13, weight: .semibold)
                    .foregroundStyle(.primary)
                    .frame(width: controlSize, height: controlSize)
                    .contentShape(Circle())
            }
            .buttonStyle(GlassPressButtonStyle())
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .background { DockGlassBackground(shape: RoundedRectangle(cornerRadius: 18, style: .continuous)) }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 12, y: 6)
        .scaleEffect(isSliding ? 0.985 : 1)
        .animation(swapAnim, value: isSliding)
        .simultaneousGesture(cardSwipe)
        .onTapGesture {
            guard player.hasCurrentTrack else { return }
            player.showNowPlaying = true
        }
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

    private func songInfo(_ track: Track?) -> some View {
        HStack(spacing: 9) {
            CachedAsyncImage(url: track?.album.picUrl?.resizedImageURL(160)) {
                Color.primary.opacity(0.09)
            }
            .frame(width: coverSize, height: coverSize)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(track?.name ?? String(localized: "未在播放"))
                    .appFont(size: 13, weight: .semibold)
                    .lineLimit(1)
                if track != nil {
                    Text(track?.artistNames ?? "HunChen")
                        .appFont(size: 10)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: tab 胶囊（选中胶囊可拖动）

    private var tabCapsule: some View {
        GeometryReader { geo in
            let count = max(tabs.count, 1)
            let cellW = geo.size.width / CGFloat(count)
            let selectedIndex = tabs.firstIndex(where: { $0.tab == selection }) ?? 0
            let restX = cellW * (CGFloat(selectedIndex) + 0.5)
            let pillX = isDraggingTabs
                ? min(max(dragPillX ?? restX, cellW / 2), geo.size.width - cellW / 2)
                : restX

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.22))
                    .frame(width: cellW - 8, height: tabHeight)
                    .position(x: pillX, y: geo.size.height / 2)
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)

                HStack(spacing: 0) {
                    ForEach(Array(tabs.enumerated()), id: \.offset) { _, item in
                        tabLabel(item.tab, title: item.title, icon: item.icon)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(tabDrag(cellW: cellW, count: count))
        }
        .frame(height: tabHeight)
        .padding(innerInset)
        .background { DockGlassBackground(shape: Capsule(style: .continuous)) }
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.3), lineWidth: 0.5)
        }
        .clipShape(Capsule(style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
    }

    private func tabLabel(_ tab: IOSTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = selection == tab
        return VStack(spacing: 3) {
            Image(systemName: icon)
                .appFont(size: 23, weight: .semibold)
                .symbolVariant(.fill)
            Text(title)
                .appFont(size: 10, weight: .semibold)
                .lineLimit(1)
        }
        .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.8)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private func tabDrag(cellW: CGFloat, count: Int) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isDraggingTabs && abs(value.translation.width) < 8 { return }
                isDraggingTabs = true
                dragPillX = value.location.x
                let idx = min(max(Int(value.location.x / cellW), 0), count - 1)
                let tab = tabs[idx].tab
                if tab != selection {
                    selection = tab
                    onSelect(tab)
                }
            }
            .onEnded { value in
                let idx = min(max(Int(value.location.x / cellW), 0), count - 1)
                withAnimation(settle) {
                    selection = tabs[idx].tab
                    onSelect(tabs[idx].tab)
                    dragPillX = nil
                }
                isDraggingTabs = false
                // 点一下（没明显拖动）也换过去
                if abs(value.translation.width) < 8 {
                    withAnimation(settle) { selection = tabs[idx].tab }
                }
            }
    }

    // MARK: 横滑切歌：胶囊内轮播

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
                if abs(dx) > 56 { slide(toLeft: dx < 0) }
                else { withAnimation(swapAnim) { cardX = 0 } }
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
}

/// 按压效果，和 Beans 的 GlassPressButtonStyle 一致。
struct GlassPressButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? 0.025 : 0)
            .animation(.spring(response: 0.24, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

/// 毛玻璃底：正常模式半透明，系统开了「降低透明度」就换成不透明底。
struct DockGlassBackground<S: InsettableShape>: View {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if reduceTransparency {
                shape.fill(solidColor)
            } else {
                shape.fill(.regularMaterial)
                shape.fill(scrimColor)
            }
        }
    }

    private var solidColor: Color {
        colorScheme == .dark
            ? Color(red: 0.12, green: 0.12, blue: 0.14)
            : Color(red: 0.97, green: 0.97, blue: 0.98)
    }

    private var scrimColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.24) : Color.white.opacity(0.28)
    }
}
