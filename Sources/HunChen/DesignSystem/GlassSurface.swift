import SwiftUI
#if os(iOS)
import UIKit
#endif

/// One material recipe for navigation and playback chrome on every platform.
/// Native Liquid Glass owns its lighting on OS 26+. Older systems use a live
/// backdrop material with a translucent face and directional edge highlights.
enum GlassSurfaceStyle {
    static let lightFaceOpacity = 0.10
    static let darkFaceOpacity = 0.14
    static let lightHighlightOpacity = 0.58
    static let darkHighlightOpacity = 0.28

    static func faceOpacity(dark: Bool) -> Double {
        dark ? darkFaceOpacity : lightFaceOpacity
    }

    static func highlightOpacity(dark: Bool) -> Double {
        dark ? darkHighlightOpacity : lightHighlightOpacity
    }
}

struct LegacyGlassBackground<S: Shape>: View {
    let shape: S
    @Environment(\.colorScheme) private var colorScheme
    /// 设置里的「底部栏毛玻璃」开关：开=玻璃，关=实色底。
    @AppStorage("settings.customTabBackdropFrosted") private var frostedGlass = true
    @AppStorage("settings.customTabBackdropEnabled") private var backdropEnabled = false
    @StateObject private var backdropStore = CustomTabBackdropStore.shared
    /// 系统打开「降低透明度」时，UIVisualEffectView 会直接退化成不透明色块。
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Group {
            // 系统开了「降低透明度」就老老实实给一块不透明色块：
            // 自己画的毛玻璃在这个模式下比色块还难看。
            if reduceTransparency {
                solidBlock
            } else {
                glassPanel
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var solidFill: Color {
        #if os(iOS)
        return Color(uiColor: .secondarySystemBackground)
        #else
        return Platform.windowBackgroundColor
        #endif
    }

    /// 不透明色块，只留一条细分隔线跟内容分开。
    private var solidBlock: some View {
        shape
            .fill(solidFill)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07))
                    .frame(height: 0.5)
            }
            .clipShape(shape)
    }

    private var glassPanel: some View {
        GeometryReader { geo in
            glass(size: geo.size, frame: geo.frame(in: .global))
        }
        .clipShape(shape)
        .overlay {
            shape.stroke(LinearGradient(
                colors: [.white.opacity(colorScheme == .dark ? 0.30 : 0.55),
                         .white.opacity(0.02),
                         .white.opacity(colorScheme == .dark ? 0.14 : 0.22)],
                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .clipShape(shape)
        }
        .overlay(alignment: .top) {
            // 顶部一道高光，玻璃的“厚度”靠它撑起来
            shape
                .stroke(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.35), lineWidth: 1)
                .mask(Rectangle().frame(height: 12).blur(radius: 6))
                .clipShape(shape)
        }
    }

    @ViewBuilder
    private func glass(size: CGSize, frame: CGRect) -> some View {
        if frostedGlass {
            #if os(iOS)
            ZStack {
                FrostedBlurBackdrop(style: colorScheme == .dark
                                    ? .systemThinMaterialDark
                                    : .systemThinMaterialLight)
                Rectangle()
                    .fill(colorScheme == .dark
                          ? Color.black.opacity(0.18)
                          : Color.white.opacity(0.10))
            }
            #else
            Rectangle().fill(.ultraThinMaterial)
            #endif
        } else {
            Rectangle().fill(Platform.windowBackgroundColor)
        }
    }

    #if os(iOS)
    private func wallpaper(for frame: CGRect) -> PlatformImage? {
        let screen = UIScreen.main.bounds.size
        // 用预算好的糊图，滚页面时这里只剩裁切贴图。
        return backdropStore.frosted(forWideLayout: screen.width > screen.height)
    }

    /// 从整张背景图里裁出底栏所在的那一块，糊掉再贴回去：
    /// 内容是透明的，看到的就是这张图，所以糊它等于糊背后。
    /// 全部自己算，不引用系统材质，开不开「降低透明度」结果一致。
    private func slice(_ photo: PlatformImage, size: CGSize, frame: CGRect) -> some View {
        let screen = UIScreen.main.bounds.size
        return ZStack(alignment: .topLeading) {
            Color.clear
            Image(platformImage: photo)
                .resizable()
                .scaledToFill()
                .frame(width: screen.width, height: screen.height)
                .offset(x: -frame.minX, y: -frame.minY)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        // 整块厚度一致，不再越往下越透
        .overlay(Color.black.opacity(colorScheme == .dark ? 0.30 : 0.36))
        .overlay {
            LinearGradient(colors: [.white.opacity(colorScheme == .dark ? 0.05 : 0.12),
                                    .white.opacity(0.0),
                                    .white.opacity(colorScheme == .dark ? 0.03 : 0.06)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
    #endif
}

#if os(iOS)
/// 真材质的毛玻璃：UIVisualEffectView 糊的是它背后的一切，不依赖 iOS 26 液态玻璃。
struct FrostedBlurBackdrop: UIViewRepresentable {
    let style: UIBlurEffect.Style

    func makeUIView(context: Context) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: style))
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}
#endif

/// Shape and spacing belong to the caller; lighting, contrast and accessibility
/// belong here so the sidebar, dock, back control and phone capsules stay in sync.
struct FloatingGlassSurface<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(macOS)
        if #unavailable(macOS 26.0) {
            content
                .compatGlass(in: shape)
                .clipShape(shape)
                .background {
                    // Shadow only the outline behind the opaque fallback.
                    shape.fill(Color(nsColor: .windowBackgroundColor))
                        .shadow(color: .black.opacity(colorScheme == .dark ? 0.22 : 0.09),
                                radius: 12, y: 4)
                }
        } else {
            nativeSurface(content)
        }
        #else
        nativeSurface(content)
        #endif
    }

    private func nativeSurface(_ content: Content) -> some View {
        content.compatGlass(in: shape)
            .clipShape(shape)
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.22 : 0.09), radius: 12, y: 4)
    }
}

extension View {
    /// Floating chrome over scrolling content must own every touch inside its
    /// outline. The legacy glass material ignores hits, and on iOS 16/17 a bare
    /// hit shape still lets UIKit lists underneath receive the tap, so an empty
    /// gesture claims the gaps between controls. Apply it to a control
    /// container, never inside a Button's label, where it would win over the
    /// Button's own action.
    func blocksTouchPassThrough(in shape: some Shape) -> some View {
        background {
            shape.fill(Color.clear)
                .contentShape(shape)
                .onTapGesture {}
                #if os(iOS)
                // Before iOS 18 the root hosting view can return the page's
                // nested hosting view from UIKit hit testing even where
                // SwiftUI chrome sits on top, so a tap on a chrome Button also
                // reaches the row underneath. A real UIView behind the chrome
                // ends UIKit hit testing here; the chrome's SwiftUI controls
                // still receive the touch through their own hosting view.
                .background(UIKitTouchBarrier())
                #endif
                .accessibilityHidden(true)
        }
    }
}

#if os(iOS)
private struct UIKitTouchBarrier: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = true
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif
