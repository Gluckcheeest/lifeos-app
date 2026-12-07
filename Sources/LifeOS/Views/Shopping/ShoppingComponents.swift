import SwiftUI
import SwiftData
import UIKit

/// Общая «сессия» каталога: последний добавленный товар для панели количества.
@Observable
final class CatalogSession {
    var last: ShoppingItem?
}

/// Углы плитки зависят от товара, но не меняются между запусками.
func tileCorners(_ seed: String) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
    let sum = seed.unicodeScalars.reduce(0) { $0 + Int($1.value) }
    switch sum % 3 {
    case 0: return (28, 14, 28, 28)
    case 1: return (14, 28, 28, 28)
    default: return (28, 28, 14, 28)
    }
}

/// Плитка товара: градиент категории, крупный значок или своё фото, подпись и количество.
struct ProductTile: View {
    let product: ShopProduct
    var gamma: Gamma? = nil
    var selected = false
    var checked = false
    var quantity = ""

    private var tint: Gamma { gamma ?? ShoppingCatalog.category(product.categoryID).gamma }

    var body: some View {
        VStack(spacing: 6) {
            face
            label
            if !quantity.isEmpty { qtyPill }
        }
        .opacity(checked ? 0.5 : 1)
        .scaleEffect(selected && !checked ? 0.97 : 1)
        .animation(DS.Motion.tap, value: selected)
    }

    private var shape: UnevenRoundedRectangle {
        let c = tileCorners(product.key)
        return UnevenRoundedRectangle(cornerRadii: RectangleCornerRadii(topLeading: c.0, bottomLeading: c.3, bottomTrailing: c.2, topTrailing: c.1), style: .continuous)
    }

    private var face: some View {
        let c = tileCorners(product.key)
        return Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { content }
            .glowTile(tint, tl: c.0, tr: c.1, br: c.2, bl: c.3)
            .overlay { if selected { shape.strokeBorder(DS.lime, lineWidth: 3) } }
            .overlay(alignment: .topTrailing) { badge }
    }

    @ViewBuilder private var content: some View {
        if let data = product.photo, let ui = UIImage(data: data) {
            Color.clear.overlay { Image(uiImage: ui).resizable().scaledToFill() }.clipShape(shape)
        } else {
            Text(product.emoji).font(.system(size: 44)).minimumScaleFactor(0.5)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
        }
    }

    @ViewBuilder private var badge: some View {
        if selected || checked {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(DS.onLime)
                .frame(width: 24, height: 24)
                .background(DS.lime, in: Circle())
                .shadow(color: DS.lime.opacity(0.5), radius: 6)
                .padding(8)
                .transition(.scale.combined(with: .opacity))
        }
    }

    private var label: some View {
        HStack(spacing: 3) {
            Text(product.name)
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(DS.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.78)
            if product.frozen {
                Image(systemName: "snowflake").font(.system(size: 10, weight: .semibold)).foregroundStyle(DS.blue)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 34, alignment: .top)
    }

    private var qtyPill: some View {
        Text(quantity)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(DS.onLime)
            .lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(DS.lime, in: Capsule())
    }
}

/// Сетка плиток: 3 колонки на телефоне.
struct ProductGrid: View {
    let products: [ShopProduct]
    let isOn: (ShopProduct) -> Bool
    let qty: (ShopProduct) -> String
    let onTap: (ShopProduct) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 98, maximum: 150), spacing: 12)], spacing: 14) {
            ForEach(Array(products.enumerated()), id: \.element.id) { index, p in
                Button { onTap(p) } label: {
                    ProductTile(product: p, selected: isOn(p), quantity: qty(p))
                }
                .buttonStyle(PressStyle())
                .appear(index < 12 ? index : 0)
            }
        }
    }
}

/// Панель количества над клавиатурой: миниатюра, поле «1 или 200 г» и крестик.
struct QuantityBar: View {
    @Bindable var item: ShoppingItem
    var onClose: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(item.emoji).font(.system(size: 26))
                .frame(width: 46, height: 46)
                .glowTile(ShoppingCatalog.category(item.categoryID).gamma, tl: 16, tr: 10, br: 16, bl: 16)
            TextField("1 или 200 г и т. д.", text: $item.quantity)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { focused = false; onClose() }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DS.inkSoft).frame(width: 40, height: 40)
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, DS.s16).padding(.vertical, DS.s8)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider().opacity(0.4) }
    }
}

/// Поле поиска в стеклянной капсуле.
struct ShopSearchField: View {
    @Binding var text: String
    var prompt = "Я хочу купить…"
    var onSubmit: () -> Void = {}
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
            TextField(prompt, text: $text)
                .submitLabel(.done)
                .onSubmit(onSubmit)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(DS.inkSoft) }
                    .buttonStyle(.plain)
            }
            trailing
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
    }
}

/// Камера: снимок возвращается через onImage.
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

/// Три способа добавить картинку: камера, галерея, буфер обмена.
struct PhotoSourceRow: View {
    @Binding var data: Data?
    @State private var showCamera = false

    var body: some View {
        HStack(spacing: 10) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                source("camera", "Камера") { showCamera = true }
            }
            CoverPicker(data: $data) { chip("photo", "Галерея") }
            source("doc.on.clipboard", "Из буфера") { pasteFromClipboard() }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                if let raw = image.jpegData(compressionQuality: 0.9) { data = ImageStore.compress(raw, maxSide: 700) }
            }
            .ignoresSafeArea()
        }
    }

    private func source(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { chip(icon, title) }.buttonStyle(PressStyle())
    }

    private func chip(_ icon: String, _ title: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(.footnote, weight: .semibold))
            .foregroundStyle(DS.ink)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
    }

    private func pasteFromClipboard() {
        guard let image = UIPasteboard.general.image, let raw = image.jpegData(compressionQuality: 0.9) else { return }
        data = ImageStore.compress(raw, maxSide: 700)
    }
}

/// Строка категории: цветная миниатюра, название, число товаров и стрелка.
struct CategoryRow: View {
    let emoji: String
    let title: String
    let count: Int
    let gamma: Gamma
    var index = 0

    var body: some View {
        HStack(spacing: 14) {
            Text(emoji).font(.system(size: 26))
                .frame(width: 52, height: 52)
                .glowTile(gamma, tl: 18, tr: 12, br: 18, bl: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
                if count > 0 { Text("\(count)").font(.footnote).foregroundStyle(DS.inkSoft) }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DS.inkSoft)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .appear(index < 10 ? index : 0)
    }
}
