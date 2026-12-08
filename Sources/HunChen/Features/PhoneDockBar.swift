import SwiftUI

/// 手机端贴底 Dock：左边「推荐」、中间正在播放、右边「探索」，同一块毛玻璃。
/// 左右横滑在推荐 / 探索之间切换，中间卡片横滑切歌。
struct PhoneDockBar: View {
    @Binding var selection: IOSTab
    var onSelect: (IOSTab) -> Void = { _ in }

    @EnvironmentObject private var player: PlayerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var cardOffset: CGFloat = 0
    @State private var highlighting: IOSTab?

    private var settle: Animation {
        reduceMotion ? .easeOut(duration: 0.15)
                    : .spring(response: 0.38, dampingFraction: 0.78)
    }

    private var activeTab: IOSTab {
        selection == .search ? .search : .home
    }

    var body: some View {
        HStack(spacing: 6) {
            tabButton(.home, title: "推荐", icon: "house")
            songCard
            tabButton(.search, title: "探索", icon: "magnifyingglass")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.22), radius: 18, y: 8)
        }
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .simultaneousGesture(tabSwipe)
        .padding(.horizontal, 10)
        .padding(.bottom, 2)
    }

    // MARK: 左右 tab

    private func tabButton(_ tab: IOSTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = activeTab == tab
        return Button {
            if selection == tab { onSelect(tab) }
            else { withAnimation(settle) { selection = tab } }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .appFont(size: 19, weight: .semibold)
                    .symbolVariant(.fill)
                Text(title)
                    .appFont(size: 10, weight: .semibold)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.72)))
            .frame(width: 56, height: 50)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(Theme.accent.opacity(0.16))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var tabSwipe: some Gesture {
        DragGesture(minimumDistance: 14)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height),
                      abs(value.translation.width) > 36 else { return }
                let target: IOSTab = value.translation.width < 0 ? .search : .home
                guard target != activeTab else { return }
                withAnimation(settle) { selection = target }
            }
    }

    // MARK: 中间歌曲卡

    private var songCard: some View {
        Button {
            guard player.hasCurrentTrack else { return }
            player.showNowPlaying = true
        } label: {
            HStack(spacing: 8) {
                CachedAsyncImage(url: player.currentTrack?.album.picUrl?.resizedImageURL(128))
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(player.currentTrack?.name ?? String(localized: "未在播放"))
                        .appFont(size: 14, weight: .semibold)
                        .lineLimit(1)
                    Text(player.currentTrack?.artistNames ?? "HunChen")
                        .appFont(size: 11)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                PlayerPlayPauseButton(
                    isPlaying: player.isPlaying,
                    isLoading: player.showsPlaybackLoading,
                    size: 17, width: 32, tint: Color.primary, height: 32,
                    action: player.togglePlayPause
                )
                .disabled(!player.hasCurrentTrack)
            }
            .padding(.horizontal, 8)
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.primary.opacity(0.07))
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .offset(x: cardOffset)
            .gesture(cardSwipe)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.currentTrack.map { "正在播放 \($0.name)，横滑切歌" } ?? "未在播放")
    }

    private var cardSwipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height),
                      player.hasCurrentTrack else { return }
                cardOffset = value.translation.width * 0.55
            }
            .onEnded { value in
                let dx = value.translation.width
                withAnimation(settle) { cardOffset = 0 }
                guard player.hasCurrentTrack, abs(dx) > abs(value.translation.height),
                      abs(dx) > 64 else { return }
                if dx < 0 { player.next() } else { player.previous() }
            }
    }
}
