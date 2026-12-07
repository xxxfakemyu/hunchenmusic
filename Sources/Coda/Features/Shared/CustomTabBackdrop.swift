import SwiftUI

#if os(iOS)
import PhotosUI
import UIKit
import CoreImage
import ImageIO
#else
import AppKit
#endif

/// Photos the user picked for the main tabs (推荐 / 探索 / 我的): one for
/// portrait, an optional one for landscape. Both live in Application Support,
/// so they survive relaunches and never sit in `UserDefaults`.
final class CustomTabBackdropStore: ObservableObject, @unchecked Sendable {
    static let shared = CustomTabBackdropStore()

    /// The portrait photo, and the one used when no landscape photo was picked.
    @Published private(set) var image: PlatformImage?
    /// Used only while the window is wider than it is tall.
    @Published private(set) var landscapeImage: PlatformImage?
    /// 预糊好的版本，给底部栏玻璃切片用，避免每帧现算模糊把主线程拖死。
    @Published private(set) var frostedImage: PlatformImage?
    @Published private(set) var frostedLandscapeImage: PlatformImage?

    private static let folderName = "Backdrop"
    private static let portraitFile = "tab-background.jpg"
    private static let landscapeFile = "tab-background-landscape.jpg"

    private init() {
        image = Self.loadStoredImage(named: Self.portraitFile)
        landscapeImage = Self.loadStoredImage(named: Self.landscapeFile)
        rebuildFrosted(landscape: false)
        rebuildFrosted(landscape: true)
    }

    /// 只做一次的高斯模糊。切片的成本就剩贴图，滚页面不会反复重算。
    private func rebuildFrosted(landscape: Bool) {
        guard let source = landscape ? (landscapeImage ?? image) : image else {
            if landscape { frostedLandscapeImage = nil } else { frostedImage = nil }
            return
        }
        #if os(iOS)
        let small = Self.downscaled(source, maxSide: 700)
        Task.detached(priority: .utility) {
            let blurred = Self.blurred(small)
            await MainActor.run {
                if landscape { self.frostedLandscapeImage = blurred } else { self.frostedImage = blurred }
            }
        }
        #else
        if landscape { frostedLandscapeImage = source } else { frostedImage = source }
        #endif
    }

    func frosted(forWideLayout wide: Bool) -> PlatformImage? {
        wide ? (frostedLandscapeImage ?? frostedImage) : frostedImage
    }

    var hasImage: Bool { image != nil || landscapeImage != nil }

    func setImage(from data: Data, landscape: Bool = false) {
        // 解码、缩放、转码、存盘都挪到后台，选完图界面立刻回来。
        let url = Self.fileURL(named: landscape ? Self.landscapeFile : Self.portraitFile)
        Task.detached(priority: .userInitiated) {
            // 直接按目标尺寸解码：不要先整张 HEIC 解成 48MP 再缩，那一步就是卡死和闪退的来源。
            guard let prepared = Self.thumbnail(data, maxSide: landscape ? 2200 : 1600) else { return }
            if let url, let encoded = Self.encode(prepared) {
                try? FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try? encoded.write(to: url, options: .atomic)
            }
            await MainActor.run {
                if landscape {
                    self.landscapeImage = prepared
                } else {
                    self.image = prepared
                }
                self.rebuildFrosted(landscape: landscape)
            }
        }
    }

    func remove(landscape: Bool = false) {
        if let url = Self.fileURL(named: landscape ? Self.landscapeFile : Self.portraitFile) {
            try? FileManager.default.removeItem(at: url)
        }
        if landscape {
            landscapeImage = nil
            frostedLandscapeImage = nil
        } else {
            image = nil
            frostedImage = nil
        }
    }

    /// The photo for the given layout, falling back to the portrait one.
    func image(forWideLayout wide: Bool) -> PlatformImage? {
        wide ? (landscapeImage ?? image) : image
    }

    private static func fileURL(named name: String) -> URL? {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent(folderName, isDirectory: true)
            .appendingPathComponent(name, isDirectory: false)
    }

    private static func loadStoredImage(named name: String) -> PlatformImage? {
        guard let url = fileURL(named: name), let data = try? Data(contentsOf: url) else { return nil }
        return decode(data)
    }

    #if os(iOS)
    /// ImageIO 缩略图解码：内存占用只有目标尺寸那一份。
    static func thumbnail(_ data: Data, maxSide: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func decode(_ data: Data) -> PlatformImage? {
        UIImage(data: data)?.preparingForDisplay() ?? UIImage(data: data)
    }

    private static func downscaled(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private static func encode(_ image: UIImage) -> Data? {
        image.jpegData(compressionQuality: 0.88)
    }

    static func blurred(_ image: UIImage) -> UIImage {
        guard let ci = CIImage(image: image) else { return image }
        let blurred = ci.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 24])
            .cropped(to: ci.extent)
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cg = context.createCGImage(blurred, from: ci.extent) else { return image }
        return UIImage(cgImage: cg)
    }
    #else
    private static func decode(_ data: Data) -> PlatformImage? {
        NSImage(data: data)
    }

    private static func downscaled(_ image: NSImage, maxSide: CGFloat) -> NSImage {
        image
    }

    private static func encode(_ image: NSImage) -> Data? {
        guard let cgImage = image.cgImageRef else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88])
    }
    #endif
}

/// Sits under the pages: they paint transparent while this is on, so the photo
/// never veils a title or a row the way an overlay would. The landscape photo
/// is swapped in by aspect ratio, so rotating is instant.
struct CustomTabBackdrop: View {
    let image: PlatformImage
    let landscapeImage: PlatformImage?
    let opacity: Double
    let blurRadius: Double
    let frosted: Bool

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height * 1.1
            let shown = wide ? (landscapeImage ?? image) : image
            ZStack {
                Image(platformImage: shown)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .blur(radius: min(max(blurRadius, 0), 40))
                    .clipped()
                // Darkens the photo itself, so white titles stay readable on a
                // bright picture. It belongs to the layer under the text.
                LinearGradient(
                    colors: [Color.black.opacity(0.38), Color.black.opacity(0.18), Color.black.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .opacity(min(max(opacity, 0), 1))
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
