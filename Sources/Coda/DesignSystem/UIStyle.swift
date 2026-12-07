import SwiftUI

/// 外观风格：原来的经典红黑，加上 Beans 那套的液态 / 磨砂 / 紧凑 / 原生简洁。
/// 只切视觉参数，不动功能与数据。
enum AppearanceStyle: String, CaseIterable, Identifiable {
    case classic, liquid, frosted, compact, nativeClean
    var id: String { rawValue }
    var name: String {
        switch self {
        case .classic: return "经典"
        case .liquid: return "液态"
        case .frosted: return "磨砂"
        case .compact: return "紧凑"
        case .nativeClean: return "原生"
        }
    }
    var detail: String {
        switch self {
        case .classic: return "原来的红黑配色，小圆角，信息密度高"
        case .liquid: return "琥珀强调色，大圆角，卡片透亮，留白最松"
        case .frosted: return "灰白磨砂卡片，圆角中等，配色最克制"
        case .compact: return "元素更小更紧，单屏塞得下更多行"
        case .nativeClean: return "跟随系统原生的观感，几乎不用强调色"
        }
    }
    var defaultAccent: Color {
        Color(hexString: defaultAccentHex) ?? .red
    }
    var defaultAccentHex: String {
        switch self {
        case .classic: return "#EC4949"
        case .liquid: return "#F2B94A"
        case .frosted: return "#8E9AA6"
        case .compact: return "#4F8DF7"
        case .nativeClean: return "#3B82F6"
        }
    }
    var cardCorner: CGFloat {
        switch self {
        case .classic: return 12
        case .liquid: return 22
        case .frosted: return 16
        case .compact: return 10
        case .nativeClean: return 14
        }
    }
    var sectionSpacing: CGFloat { self == .compact ? 12 : (self == .classic ? 20 : 26) }
    /// 卡片底色浓度，紧凑和原生更实一点。
    var cardOpacity: Double {
        switch self {
        case .classic: return 1
        case .liquid: return 0.92
        case .frosted: return 0.88
        case .compact: return 0.97
        case .nativeClean: return 1
        }
    }
    /// 控件整体缩放，紧凑风格统一按这个缩小。
    var densityScale: CGFloat { self == .compact ? 0.9 : 1 }
}

/// Beans 那 9 套强调色，抄过来做了色值适配。
struct AccentPreset: Identifiable, Hashable {
    var id: String { hex }
    let name: String
    let hex: String
    var color: Color { Color(hexString: hex) ?? .accentColor }
}

extension AccentPreset {
    static let all: [AccentPreset] = [
        AccentPreset(name: "琥珀暖金", hex: "#F2B94A"),
        AccentPreset(name: "青碧湖绿", hex: "#3FB6A8"),
        AccentPreset(name: "樱粉", hex: "#F27C9B"),
        AccentPreset(name: "星蓝", hex: "#4F8DF7"),
        AccentPreset(name: "罗兰紫", hex: "#8B6BF2"),
        AccentPreset(name: "赛博青", hex: "#22D3EE"),
        AccentPreset(name: "蜜桃粉", hex: "#FF9E80"),
        AccentPreset(name: "鎏金黑", hex: "#C9A227"),
        AccentPreset(name: "翡翠绿", hex: "#2FBF71"),
    ]
}

final class UIStyleStore: ObservableObject {
    static let shared = UIStyleStore()

    @AppStorage("ui.style") var styleRaw = AppearanceStyle.classic.rawValue
    /// 自定义强调色，十六进制；空着就用当前风格的默认色。
    @AppStorage("ui.accentHex") var accentHex = ""
    @AppStorage("ui.cardCorner") var cardCorner: Double = 0
    @AppStorage("ui.fontName") var fontName = ""

    var style: AppearanceStyle { AppearanceStyle(rawValue: styleRaw) ?? .classic }

    var accent: Color {
        Color(hexString: accentHex.isEmpty ? style.defaultAccentHex : accentHex) ?? style.defaultAccent
    }

    var accentDeep: Color { accent.opacity(0.72) }

    /// 强调色的深浅渐变，用于封面、按钮高光。
    var accentGradient: LinearGradient {
        LinearGradient(colors: [accent.opacity(0.95), accent.opacity(0.55)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var cornerRadius: CGFloat {
        cardCorner > 0 ? CGFloat(cardCorner) : style.cardCorner
    }

    /// 切风格时把自定义色复位，避免琥珀风格还挂着一个红。
    func select(_ next: AppearanceStyle) {
        guard next != style else { return }
        styleRaw = next.rawValue
        accentHex = ""
    }

    func apply(_ preset: AccentPreset) { accentHex = preset.hex }
}

extension Color {
    init?(hexString: String) {
        var text = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
