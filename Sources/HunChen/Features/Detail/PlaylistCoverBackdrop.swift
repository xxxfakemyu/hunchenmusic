import SwiftUI

/// 歌单页背景：封面放大、模糊、压暗后铺满顶部，向下渐隐到纯深色。
/// 不再透出整张壁纸，滚动时也不会有一层灰雾。
struct PlaylistCoverBackdrop: View {
    let coverURL: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                base
                if let url = coverURL.flatMap(URL.init(string:)) {
                    CachedAsyncImage(url: url) {
                        Color.clear
                    }
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height * 0.72)
                    .clipped()
                    .blur(radius: 48, opaque: true)
                    .saturation(1.15)
                    .opacity(colorScheme == .dark ? 0.55 : 0.45)
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .clear, location: 0.42),
                                .init(color: baseColor.opacity(0.75), location: 0.72),
                                .init(color: baseColor, location: 1.0)
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                    }
                }
                LinearGradient(
                    colors: [Color.black.opacity(0.18), Color.clear],
                    startPoint: .top, endPoint: .center
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var baseColor: Color {
        colorScheme == .dark ? Color(red: 0.045, green: 0.045, blue: 0.055) : Color(red: 0.96, green: 0.96, blue: 0.97)
    }

    private var base: some View {
        baseColor
    }
}
