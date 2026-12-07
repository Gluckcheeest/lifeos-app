import SwiftUI
import SwiftData

/// Ингредиент или товар шаблона: ключ товара и количество.
struct IngItem: Identifiable, Hashable {
    var id = UUID()
    var key: String
    var qty: String

    static func parse(_ raws: [String]) -> [IngItem] {
        raws.map { raw in
            let (k, q) = PipePair.split(raw)
            return IngItem(key: k, qty: q)
        }
    }

    static func raw(_ items: [IngItem]) -> [String] { items.map { PipePair.join($0.key, $0.qty) } }
}

/// Список товаров с количеством и кнопкой «Добавить продукты» (каталог в листе).
struct IngredientsEditor: View {
    @Binding var items: [IngItem]
    let customs: [CustomProduct]
    @State private var picking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach($items) { $item in row($item) }
            Button { picking = true } label: {
                Label("Добавить продукты", systemImage: "plus")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DS.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
            }
            .buttonStyle(PressStyle())
        }
        .sheet(isPresented: $picking) { ProductPickerSheet(items: $items, customs: customs) }
    }

    private func row(_ item: Binding<IngItem>) -> some View {
        let p = ShoppingStore.product(forKey: item.wrappedValue.key, customs: customs)
        let cat = ShoppingCatalog.category(p?.categoryID ?? "other")
        return HStack(spacing: 10) {
            Text(p?.emoji ?? "🛒").font(.system(size: 22)).frame(width: 40, height: 40)
                .glowTile(cat.gamma, tl: 14, tr: 8, br: 14, bl: 14)
            Text(p?.name ?? "Товар").font(.system(.body, weight: .medium)).foregroundStyle(DS.ink).lineLimit(1)
            Spacer(minLength: 4)
            TextField("кол-во", text: item.qty)
                .multilineTextAlignment(.trailing)
                .frame(width: 92)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(DS.accent)
            Button { remove(item.wrappedValue.id) } label: {
                Image(systemName: "minus.circle.fill").font(.system(size: 22)).foregroundStyle(DS.red)
            }
            .buttonStyle(.plain)
        }
    }

    private func remove(_ id: UUID) {
        withAnimation(DS.Motion.tap) { items.removeAll { $0.id == id } }
    }
}

/// Лист с каталогом для выбора товаров в шаблон или рецепт.
struct ProductPickerSheet: View {
    @Binding var items: [IngItem]
    let customs: [CustomProduct]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CatalogBrowser(
                customs: customs,
                isOn: { p in items.contains { $0.key == p.key } },
                qty: { p in items.first { $0.key == p.key }?.qty ?? "" },
                onTap: toggle
            )
            .navigationTitle("Добавить продукты")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private func toggle(_ p: ShopProduct) {
        if let i = items.firstIndex(where: { $0.key == p.key }) {
            items.remove(at: i)
        } else {
            items.append(IngItem(key: p.key, qty: ""))
        }
    }
}

/// Создание и изменение шаблона.
struct TemplateEditView: View {
    let template: ShoppingTemplate?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomProduct.createdAt) private var customs: [CustomProduct]
    @State private var name = ""
    @State private var items: [IngItem] = []
    @State private var confirmDelete = false

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: template == nil ? "Новый шаблон" : "Шаблон")
                FieldCard(title: "Название") {
                    TextField("Например, жаркое из индейки", text: $name).font(.system(.body, weight: .medium))
                }
                FieldCard(title: "Продукты · \(items.count)") {
                    IngredientsEditor(items: $items, customs: customs)
                }
                if template != nil {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Удалить шаблон", systemImage: "trash").frame(maxWidth: .infinity)
                    }
                    .padding(.top, DS.s8)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Сохранить") { save() }.disabled(!canSave) }
        }
        .confirmationDialog("Удалить шаблон?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let template { modelContext.delete(template); try? modelContext.save() }
                dismiss()
            }
        }
        .onAppear {
            guard let template else { return }
            name = template.name
            items = IngItem.parse(template.items)
        }
    }

    private func save() {
        let target = template ?? ShoppingTemplate(name: name)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.items = IngItem.raw(items)
        if template == nil { modelContext.insert(target) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}

/// Вкладка «Шаблоны»: пустое состояние или карточки с добавлением в список одним касанием.
struct ShoppingTemplatesSection: View {
    let templates: [ShoppingTemplate]
    let lists: [ShoppingList]
    let customs: [CustomProduct]
    let onEdit: (ShoppingTemplate) -> Void
    let onCreate: () -> Void
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            if templates.isEmpty { empty }
            ForEach(Array(templates.enumerated()), id: \.element.id) { i, t in card(t, index: i) }
        }
    }

    private var empty: some View {
        VStack(spacing: DS.s16) {
            Text("📋").font(.system(size: 52))
            Text("Часто покупаешь одно и то же?")
                .font(.system(.title3, weight: .bold)).multilineTextAlignment(.center)
            Text("Собери набор товаров и добавляй его в список в один клик.")
                .font(.subheadline).foregroundStyle(DS.inkSoft).multilineTextAlignment(.center)
            PillButton(title: "Создать шаблон", systemImage: "plus", prominent: true, action: onCreate)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s16)
        .card()
    }

    private func card(_ t: ShoppingTemplate, index: Int) -> some View {
        HStack(spacing: 12) {
            Button { onEdit(t) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(t.name).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(2)
                    EmojiStrip(keys: t.items.map { PipePair.split($0).0 })
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            addMenu(t)
        }
        .card()
        .appear(index)
    }

    private func addMenu(_ t: ShoppingTemplate) -> some View {
        Menu {
            ForEach(lists) { list in
                Button { add(t, to: list) } label: { Label(list.name, systemImage: "cart") }
            }
        } label: {
            Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(DS.onLime)
                .frame(width: 40, height: 40)
                .background(DS.lime, in: Circle())
                .shadow(color: DS.lime.opacity(0.4), radius: 8, y: 3)
        }
        .disabled(lists.isEmpty)
    }

    private func add(_ t: ShoppingTemplate, to list: ShoppingList) {
        let n = ShoppingStore.addAll(t.items, to: list, customs: customs, context: modelContext)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("\(n) в «\(list.name)»", icon: "cart.fill")
    }
}
