import SwiftUI
import PhotosUI
import UIKit

enum ImageStore {
    /// Уменьшает фото до разумного размера и сжимает в JPEG.
    static func compress(_ data: Data, maxSide: CGFloat = 1400) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxSide ? maxSide / longest : 1
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let out = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return out.jpegData(compressionQuality: 0.8)
    }
}

/// Картинка из Data, заполняющая отведённую рамку.
struct CoverImage: View {
    let data: Data
    var height: CGFloat = 160

    var body: some View {
        Color.clear
            .frame(height: height)
            .overlay {
                if let ui = UIImage(data: data) {
                    Image(uiImage: ui).resizable().scaledToFill()
                }
            }
            .clipped()
    }
}

/// Кнопка выбора фото из галереи, результат пишется в `data`.
struct CoverPicker<Label: View>: View {
    @Binding var data: Data?
    @ViewBuilder var label: () -> Label
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) { label() }
            .onChange(of: item) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let raw = try? await newItem.loadTransferable(type: Data.self) {
                        data = ImageStore.compress(raw)
                    }
                    item = nil
                }
            }
    }
}
