import SwiftUI
import SwiftData

struct CategoryRoute: Hashable { let id: String }

/// Карточка с подписью для экранов-редакторов.
struct FieldCard<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title.uppercased())
                .font(.system(.caption, weight: .semibold)).tracking(0.8)
                .foregroundStyle(DS.inkSoft)
            content()
        }
        .card()
    }
}

/// Каталог: поиск, недавние, категории. Работает и для списка, и для выбора товаров в шаблон или рецепт.
struct CatalogBrowser: View {
    let customs: [CustomProduct]
    var recents: [ShopProduct] = []
    var templates: [ShoppingTemplate] = []
    var onTemplate: ((ShoppingTemplate) -> Void)? = nil
    let isOn: (ShopProduct) -> Bool
    let qty: (ShopProduct) -> String
    let onTap: (ShopProduct) -> Void
    var onFreeText: ((String) -> Void)? = nil

    @State private var query = ""

    private var trimmed: String { query.trimmingCharacters(in: .whitespaces) }
    private var customShop: [ShopProduct] { customs.map { ShoppingStore.shop($0) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ShopSearchField(text: $query, prompt: "Найти товар", onSubmit: submit)
                if trimmed.isEmpty { browse } else { results }
            }
            .padding(.horizontal, DS.s16)
            .padding(.top, DS.s8)
            .padding(.bottom, 60)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationDestination(for: CategoryRoute.self) { route in destination(route.id) }
    }

    private func submit() {
        guard let onFreeText, !trimmed.isEmpty else { return }
        onFreeText(trimmed)
        query = ""
    }

    // MARK: Обзор

    private var browse: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            if !recents.isEmpty {
                VStack(alignment: .leading, spacing: DS.s8) {
                    sectionTitle("Недавние")
                    ProductGrid(products: Array(recents.prefix(6)), isOn: isOn, qty: qty, onTap: onTap)
                }
            }
            VStack(alignment: .leading, spacing: DS.s8) {
                sectionTitle("Категории")
                VStack(spacing: 2) {
                    if onTemplate != nil {
                        NavigationLink(value: CategoryRoute(id: "templates")) {
                            CategoryRow(emoji: "📋", title: "Мои шаблоны", count: templates.count, gamma: .tasks, index: 0)
                        }
                        .buttonStyle(.plain)
                    }
                    NavigationLink(value: CategoryRoute(id: "mine")) {
                        CategoryRow(emoji: "⭐️", title: "Мои товары", count: customs.count, gamma: .energy, index: 1)
                    }
                    .buttonStyle(.plain)
                    ForEach(Array(ShoppingCatalog.categories.enumerated()), id: \.element.id) { i, cat in
                        NavigationLink(value: CategoryRoute(id: cat.id)) {
                            CategoryRow(emoji: cat.emoji, title: cat.title, count: 0, gamma: cat.gamma, index: i + 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DS.s12).frame(maxWidth: .infinity, alignment: .leading).background(GlassSurface())
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(.caption, weight: .semibold)).tracking(0.8)
            .foregroundStyle(DS.inkSoft)
            .padding(.horizontal, 4)
    }

    // MARK: Поиск

    private var results: some View {
        let found = ShoppingCatalog.search(trimmed, customs: customShop)
        return VStack(alignment: .leading, spacing: DS.s16) {
            if let onFreeText {
                Button { onFreeText(trimmed); query = "" } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill").foregroundStyle(DS.accent)
                        Text("Добавить «\(trimmed)»").font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
                        Spacer()
                    }
                    .card(padding: 14)
                }
                .buttonStyle(PressStyle())
            }
            if found.isEmpty {
                EmptyHint(systemImage: "magnifyingglass", text: "Такого товара нет в каталоге.")
            } else {
                ProductGrid(products: found, isOn: isOn, qty: qty, onTap: onTap)
            }
        }
    }

    // MARK: Назначения

    @ViewBuilder private func destination(_ id: String) -> some View {
        switch id {
        case "mine":
            MyProductsScreen(customs: customs, isOn: isOn, qty: qty, onTap: onTap)
        case "templates":
            TemplatePickScreen(templates: templates, onTemplate: onTemplate ?? { _ in })
        default:
            CategoryScreen(category: ShoppingCatalog.category(id), customs: customs, isOn: isOn, qty: qty, onTap: onTap)
        }
    }
}

/// Одна категория: сетка плиток 3 в ряд.
struct CategoryScreen: View {
    let category: ShopCategory
    let customs: [CustomProduct]
    let isOn: (ShopProduct) -> Bool
    let qty: (ShopProduct) -> String
    let onTap: (ShopProduct) -> Void

    private var products: [ShopProduct] {
        let mine = customs.filter { $0.categoryID == category.id }.map { ShoppingStore.shop($0) }
        return (ShoppingCatalog.products(in: category.id) + mine)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: category.title, subtitle: "\(products.count) товаров")
                ProductGrid(products: products, isOn: isOn, qty: qty, onTap: onTap)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 60)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// «Мои товары»: плитка «Добавить» и свои товары с фото.
struct MyProductsScreen: View {
    let customs: [CustomProduct]
    let isOn: (ShopProduct) -> Bool
    let qty: (ShopProduct) -> String
    let onTap: (ShopProduct) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var creating = false
    @State private var editing: CustomProduct?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Мои товары", subtitle: "\(customs.count) товаров")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 98, maximum: 150), spacing: 12)], spacing: 14) {
                    addTile
                    ForEach(customs) { c in
                        Button { onTap(ShoppingStore.shop(c)) } label: {
                            ProductTile(product: ShoppingStore.shop(c), selected: isOn(ShoppingStore.shop(c)), quantity: qty(ShoppingStore.shop(c)))
                        }
                        .buttonStyle(PressStyle())
                        .contextMenu {
                            Button { editing = c } label: { Label("Изменить", systemImage: "pencil") }
                            Button(role: .destructive) { delete(c) } label: { Label("Удалить", systemImage: "trash") }
                        }
                    }
                }
                if customs.isEmpty {
                    EmptyHint(systemImage: "star", text: "Добавь свой товар с фото: снимок с камеры, из галереи или из буфера обмена.")
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 60)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $creating) { NavigationStack { ProductEditView(product: nil) } }
        .sheet(item: $editing) { c in NavigationStack { ProductEditView(product: c) } }
    }

    private var addTile: some View {
        Button { creating = true } label: {
            VStack(spacing: 6) {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        Image(systemName: "plus").font(.system(size: 30, weight: .semibold)).foregroundStyle(DS.ink)
                    }
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(DS.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                Text("Добавить").font(.system(.footnote, weight: .medium)).foregroundStyle(DS.ink)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .top)
            }
        }
        .buttonStyle(PressStyle())
    }

    private func delete(_ c: CustomProduct) {
        modelContext.delete(c)
        try? modelContext.save()
    }
}

/// Новый или изменённый свой товар: название, категория, картинка.
struct ProductEditView: View {
    let product: CustomProduct?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var categoryID = "other"
    @State private var emoji = ""
    @State private var photo: Data?

    private var cats: [ShopCategory] { ShoppingCatalog.categories + [ShoppingCatalog.other] }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: product == nil ? "Новый товар" : "Товар")
                preview
                FieldCard(title: "Название") {
                    TextField("Например, сыр с трюфелем", text: $name)
                        .font(.system(.body, weight: .medium))
                }
                FieldCard(title: "Категория") { categoryChips }
                FieldCard(title: "Картинка") {
                    PhotoSourceRow(data: $photo)
                    HStack {
                        TextField("или значок-эмодзи", text: $emoji).frame(maxWidth: 170)
                        Spacer()
                        if photo != nil {
                            Button("Убрать фото", role: .destructive) { photo = nil }.font(.footnote)
                        }
                    }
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
        .onAppear(perform: load)
    }

    private var preview: some View {
        let p = ShopProduct(key: "preview", name: name.isEmpty ? "Название" : name,
                            emoji: emoji.isEmpty ? ShoppingCatalog.category(categoryID).emoji : emoji,
                            categoryID: categoryID, frozen: false, photo: photo)
        return ProductTile(product: p)
            .frame(width: 120)
            .frame(maxWidth: .infinity)
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(cats) { c in
                    Button { withAnimation(DS.Motion.tap) { categoryID = c.id } } label: {
                        AuroraChip(text: c.emoji + " " + c.title, active: categoryID == c.id)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func load() {
        guard let product else { return }
        name = product.name
        categoryID = product.categoryID
        emoji = product.emoji
        photo = product.photoData
    }

    private func save() {
        let target = product ?? CustomProduct(name: name, categoryID: categoryID)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.categoryID = categoryID
        target.emoji = emoji.trimmingCharacters(in: .whitespaces)
        target.photoData = photo
        if product == nil { modelContext.insert(target) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}

/// Выбор шаблона в каталоге: нажатие добавляет весь набор в список.
struct TemplatePickScreen: View {
    let templates: [ShoppingTemplate]
    let onTemplate: (ShoppingTemplate) -> Void
    @State private var added: Set<UUID> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                ScreenHeader(title: "Мои шаблоны", subtitle: "Добавь набор в один клик")
                if templates.isEmpty {
                    EmptyHint(systemImage: "list.bullet.rectangle", text: "Шаблонов пока нет. Создай первый на вкладке «Шаблоны».")
                }
                ForEach(templates) { t in
                    Button {
                        onTemplate(t)
                        added.insert(t.id)
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(t.name).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                                EmojiStrip(keys: t.items.map { PipePair.split($0).0 })
                            }
                            Spacer()
                            Image(systemName: added.contains(t.id) ? "checkmark.circle.fill" : "plus.circle.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(added.contains(t.id) ? DS.green : DS.accent)
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 60)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Полоса значков товаров с «+N».
struct EmojiStrip: View {
    let keys: [String]
    var limit = 6

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(keys.prefix(limit).enumerated()), id: \.offset) { _, key in
                Text(emoji(key)).font(.system(size: 20))
            }
            if keys.count > limit {
                Text("+\(keys.count - limit)").font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft)
            }
        }
    }

    private func emoji(_ key: String) -> String {
        if let p = ShoppingCatalog.byKey[key] { return p.emoji }
        return key.hasPrefix("my:") ? "⭐️" : "🛒"
    }
}

/// Каталог в листе поверх списка: выбор товаров, количество в нижней панели.
struct ShoppingCatalogSheet: View {
    @Bindable var list: ShoppingList
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomProduct.createdAt) private var customs: [CustomProduct]
    @Query(sort: \ProductUsage.lastUsed, order: .reverse) private var usage: [ProductUsage]
    @Query(sort: \ShoppingTemplate.createdAt) private var templates: [ShoppingTemplate]
    @State private var session = CatalogSession()

    private var recents: [ShopProduct] {
        usage.prefix(8).compactMap { ShoppingStore.product(forKey: $0.key, customs: customs) }
    }

    var body: some View {
        NavigationStack {
            CatalogBrowser(
                customs: customs,
                recents: recents,
                templates: templates,
                onTemplate: { t in
                    ShoppingStore.addAll(t.items, to: list, customs: customs, context: modelContext)
                },
                isOn: { ShoppingStore.existing($0, in: list) != nil },
                qty: { ShoppingStore.existing($0, in: list)?.quantity ?? "" },
                onTap: tap,
                onFreeText: { text in
                    session.last = ShoppingStore.addText(text, customs: customs, to: list, context: modelContext)
                }
            )
            .navigationTitle("Каталог")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let item = session.last {
                QuantityBar(item: item) { session.last = nil }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(DS.Motion.sheet, value: session.last?.id)
        .sensoryFeedback(.selection, trigger: list.allItems.count)
        .presentationDetents([.large])
    }

    private func tap(_ product: ShopProduct) {
        if let found = ShoppingStore.existing(product, in: list) {
            if session.last?.id == found.id { session.last = nil }
            modelContext.delete(found)
            try? modelContext.save()
        } else {
            session.last = ShoppingStore.add(product, quantity: "", to: list, context: modelContext)
        }
    }
}
