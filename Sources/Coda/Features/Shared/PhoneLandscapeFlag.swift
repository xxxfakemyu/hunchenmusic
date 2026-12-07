import SwiftUI
#if os(iOS)
import UIKit
#endif

/// iPhone 横屏判定：竖排 size class 变成 compact 就是横着拿。
struct PhoneLandscapeFlag: DynamicProperty {
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var isOn: Bool {
        #if os(iOS)
        return UIDevice.current.userInterfaceIdiom == .phone && verticalSizeClass == .compact
        #else
        return false
        #endif
    }
}
