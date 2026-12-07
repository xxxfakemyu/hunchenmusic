#if os(iOS)
import SwiftUI
import PhotosUI

/// 选背景图用系统相册选择器（进程外，不需要相册权限，也不会卡在授权弹窗里）。
/// 选中后只把原始 Data 交出去，解码和缩放都在后台按目标尺寸做。
struct BackdropPhotoPicker: UIViewControllerRepresentable {
    let onPick: (Data) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .images
        configuration.selectionLimit = 1
        configuration.preferredAssetRepresentationMode = .current
        let controller = PHPickerViewController(configuration: configuration)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let onPick: (Data) -> Void

        init(onPick: @escaping (Data) -> Void) { self.onPick = onPick }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider else { return }
            let type = provider.registeredTypeIdentifiers.first {
                $0.contains("jpeg") || $0.contains("heic") || $0.contains("png") || $0.contains("image")
            }
            guard let type else {
                provider.loadObject(ofClass: UIImage.self) { object, _ in
                    guard let image = object as? UIImage,
                          let data = image.jpegData(compressionQuality: 0.9) else { return }
                    DispatchQueue.main.async { self.onPick(data) }
                }
                return
            }
            provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
                guard let data else { return }
                DispatchQueue.main.async { self.onPick(data) }
            }
        }
    }
}
#endif
