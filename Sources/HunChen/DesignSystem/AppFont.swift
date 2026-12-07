import SwiftUI

/// 全局字体：设置里导入并选中的字体通过环境变量下发，
/// 所有 `.appFont(size:weight:)` 的文本都会跟着换，空着时仍是系统字体。
private struct AppFontNameKey: EnvironmentKey {
    static let defaultValue = ""
}

extension EnvironmentValues {
    var appFontName: String {
        get { self[AppFontNameKey.self] }
        set { self[AppFontNameKey.self] = newValue }
    }
}

private struct AppFontModifier: ViewModifier {
    @Environment(\.appFontName) private var name
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    func body(content: Content) -> some View {
        content.font(resolved)
    }

    private var resolved: Font {
        guard !name.isEmpty else { return .system(size: size, weight: weight, design: design) }
        return .custom(name, size: size).weight(weight)
    }
}

extension View {
    func appFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(AppFontModifier(size: size, weight: weight, design: design))
    }
}

extension Font {
    /// 给需要直接拿 Font 值的地方用；不随环境刷新，优先用 `.appFont`。
    static func app(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name = UIStyleStore.shared.fontName
        guard !name.isEmpty else { return .system(size: size, weight: weight) }
        return .custom(name, size: size).weight(weight)
    }
}
