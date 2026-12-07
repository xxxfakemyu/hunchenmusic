import SwiftUI
import CoreText

#if os(iOS)
import UIKit
#endif

/// 字体全局替换：从「文件」里挑 ttf / otf，拷进沙盒后动态注册，
/// 注册成功的 PostScript 名存在本地，下次启动按名字重注册一遍。
@MainActor
final class FontManager: ObservableObject {
    static let shared = FontManager()

    @Published private(set) var installed: [String] = []
    @Published var lastError: String?

    private let key = "ui.installedFonts"
    private var folder: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Fonts", isDirectory: true)
    }

    private init() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        installed = UserDefaults.standard.stringArray(forKey: key) ?? []
        for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            _ = register(url: file)
        }
    }

    @discardableResult
    func importFont(from url: URL) -> String? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let target = folder.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: target)
        do {
            try FileManager.default.copyItem(at: url, to: target)
        } catch {
            lastError = "拷字体失败：\(error.localizedDescription)"
            return nil
        }
        guard let psName = register(url: target) else {
            lastError = "这个字体没注册上，可能文件不完整"
            return nil
        }
        if !installed.contains(psName) {
            installed.append(psName)
            UserDefaults.standard.set(installed, forKey: key)
        }
        lastError = nil
        return psName
    }

    func remove(_ name: String) {
        installed.removeAll { $0 == name }
        UserDefaults.standard.set(installed, forKey: key)
        if UIStyleStore.shared.fontName == name { UIStyleStore.shared.fontName = "" }
        for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            if let ps = postScriptName(of: file), ps == name {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    /// 当前选中字体对应的 SwiftUI 字体；空着返回 nil，不影响原样式。
    func font(_ size: CGFloat) -> Font? {
        let name = UIStyleStore.shared.fontName
        guard !name.isEmpty else { return nil }
        return .custom(name, size: size)
    }

    private func register(url: URL) -> String? {
        var error: Unmanaged<CFError>?
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        return postScriptName(of: url)
    }

    private func postScriptName(of url: URL) -> String? {
        guard let provider = CGDataProvider(url: url as CFURL),
              let font = CGFont(provider) else { return nil }
        return font.postScriptName as String?
    }
}
