import SwiftUI
import SwiftData

/// Один список покупок: быстрый ввод, плитки или строки, группы, купленное внизу.
struct ShoppingListView: View {
    @Bindable var list: ShoppingList
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomProduct.createdAt) private var customs: [CustomProduct]
    @Query(sort: \ProductUsage.count, order: .reverse) private var usage: [ProductUsage]

    @State private var text = ""
    @State private var showCatalog = false
    @State private var showEdit = false
    @State private var editingItem: ShoppingItem?
    @State private var showDone = true
    @State private var confirmDelete = false

    private var gamma: Gamma { ShoppingCatalog.gammas[abs(list.colorIndex) % ShoppingCatalog.gammas.count] }
    private var openItems: [ShoppingItem] { list.allItems.filter { !$0.isChecked } }
    private var doneItems: [ShoppingItem] { list.allItems.filter { $0.isChecked }.sorted { ($0.checkedAt ?? .distantPast) > ($1.checkedAt ?? .distantPast) } }
    private var trimmed: String { text.trimmingCharacters(in: .whitespaces) }

    private var photos: [String: Data] {
        var d: [String: Data] = [:]
        for c in customs { if let p = c.photoData { d[c.key] = p } }
        return d
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.ink)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 0.8))
                }
                .buttonStyle(PressStyle())
                header
                AuroraHero(gamma: gamma, caption: "Осталось купить", value: "\(openItems.count)",
                           subtitle: heroSubtitle, progress: list.allItems.isEmpty ? nil : list.progress, icon: "cart")
                    .appear(0)
                quickAdd
                if trimmed.isEmpty { likelyChips } else { liveMatches }
                if list.allItems.isEmpty { emptyState } else { itemsContent }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showCatalog) { ShoppingCatalogSheet(list: list) }
        .sheet(isPresented: $showEdit) { NavigationStack { ShoppingListEditView(list: list) } }
        .sheet(item: $editingItem) { item in
            ShoppingItemEditView(item: item).presentationDetents([.medium, .large])
        }
        .confirmationDialog("Удалить список «\(list.name)»?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) { deleteList() }
        }
        .sensoryFeedback(.selection, trigger: list.doneCount)
    }

    // MARK: Шапка

    private var heroSubtitle: String {
        if list.allItems.isEmpty { return "список пока пуст" }
        return "из \(list.allItems.count) · куплено \(list.doneCount)"
    }

    private var header: some View {
        ScreenHeader(title: list.name.isEmpty ? "Список" : list.name, subtitle: list.emoji + " Покупки") {
            HStack(spacing: 8) {
                menu
                CircleIconButton(systemImage: "plus") { showCatalog = true }
            }
        }
    }

    private var menu: some View {
        Menu {
            Picker("Вид", selection: $list.viewMode) {
                Label("Плитки", systemImage: "square.grid.2x2").tag("tiles")
                Label("Список", systemImage: "list.bullet").tag("list")
            }
            Toggle(isOn: $list.groupByCategory) { Label("По категориям", systemImage: "square.stack.3d.up") }
            Picker("Сортировка", selection: $list.sortMode) {
                Text("По добавлению").tag("added")
                Text("По алфавиту").tag("name")
                Text("По категории").tag("category")
            }
            Divider()
            Button { ShoppingStore.uncheckAll(list); try? modelContext.save() } label: { Label("Снять все отметки", systemImage: "arrow.uturn.backward") }
            Button { ShoppingStore.clearChecked(list, context: modelContext) } label: { Label("Убрать купленное", systemImage: "checkmark.circle") }
            ShareLink(item: ShoppingStore.shareText(list)) { Label("Поделиться", systemImage: "square.and.arrow.up") }
            Button { showEdit = true } label: { Label("Оформление и напоминание", systemImage: "bell") }
            Button(role: .destructive) { confirmDelete = true } label: { Label("Удалить список", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(DS.ink)
                .frame(width: 40, height: 40)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 0.8))
        }
    }

    // MARK: Быстрый ввод

    private var quickAdd: some View {
        ShopSearchField(text: $text, prompt: "Я хочу купить…", onSubmit: submitText, trailing: AnyView(
            Button { showCatalog = true } label: {
                Image(systemName: "square.grid.2x2.fill").font(.system(size: 17)).foregroundStyle(DS.accent)
            }
            .buttonStyle(.plain)
        ))
    }

    private func submitText() {
        guard !trimmed.isEmpty else { return }
        ShoppingStore.addText(trimmed, customs: customs, to: list, context: modelContext)
        text = ""
    }

    private var liveMatches: some View {
        let found = ShoppingCatalog.search(trimmed, customs: customs.map { ShoppingStore.shop($0) }, limit: 6)
        return VStack(spacing: 0) {
            ForEach(found) { p in
                Button { addProduct(p) } label: { matchRow(p) }.buttonStyle(.plain)
                Divider().opacity(0.3)
            }
            Button { submitText() } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus.circle.fill").foregroundStyle(DS.accent).frame(width: 34)
                    Text("Добавить «\(trimmed)»").font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
                    Spacer()
                }
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
        }
        .card(padding: DS.s12)
    }

    private func matchRow(_ p: ShopProduct) -> some View {
        let inList = ShoppingStore.existing(p, in: list) != nil
        return HStack(spacing: 12) {
            Text(p.emoji).font(.system(size: 22)).frame(width: 34)
            Text(p.name).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink)
            if p.frozen { Image(systemName: "snowflake").font(.system(size: 11)).foregroundStyle(DS.blue) }
            Spacer()
            Image(systemName: inList ? "checkmark.circle.fill" : "plus.circle")
                .foregroundStyle(inList ? DS.green : DS.inkSoft)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private func addProduct(_ p: ShopProduct) {
        if let found = ShoppingStore.existing(p, in: list) {
            modelContext.delete(found)
            try? modelContext.save()
        } else {
            ShoppingStore.add(p, quantity: "", to: list, context: modelContext)
        }
        text = ""
    }

    @ViewBuilder private var likelyChips: some View {
        let inList = Set(list.allItems.map(\.key))
        let picks = usage.filter { !inList.contains($0.key) }.prefix(8).compactMap { ShoppingStore.product(forKey: $0.key, customs: customs) }
        if !picks.isEmpty {
            VStack(alignment: .leading, spacing: DS.s8) {
                Text("ВЕРОЯТНО, ВАМ НУЖНО")
                    .font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    .padding(.horizontal, 4)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(picks) { p in
                            Button { addProduct(p) } label: {
                                Text(p.emoji + " " + p.name)
                                    .font(.system(.footnote, weight: .semibold))
                                    .foregroundStyle(DS.ink)
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
        }
    }

    // MARK: Содержимое

    private var emptyState: some View {
        VStack(spacing: DS.s16) {
            EmptyHint(systemImage: "cart", text: "Список пуст. Напиши, что нужно купить, или выбери товары в каталоге.")
            PillButton(title: "Открыть каталог", systemImage: "square.grid.2x2", prominent: true) { showCatalog = true }
        }
        .frame(maxWidth: .infinity)
        .card()
    }

    private func catIndex(_ item: ShoppingItem) -> Int {
        ShoppingCatalog.categories.firstIndex { $0.id == item.categoryID } ?? 999
    }

    private func ordered(_ items: [ShoppingItem]) -> [ShoppingItem] {
        switch list.sortMode {
        case "name":
            return items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case "category":
            return items.sorted { catIndex($0) == catIndex($1) ? $0.addedAt < $1.addedAt : catIndex($0) < catIndex($1) }
        default:
            return items.sorted { $0.addedAt < $1.addedAt }
        }
    }

    private var groups: [(ShopCategory, [ShoppingItem])] {
        var result: [(ShopCategory, [ShoppingItem])] = []
        let all = ordered(openItems)
        let known = Set(ShoppingCatalog.categories.map(\.id))
        for cat in ShoppingCatalog.categories {
            let part = all.filter { $0.categoryID == cat.id }
            if !part.isEmpty { result.append((cat, part)) }
        }
        let rest = all.filter { !known.contains($0.categoryID) }
        if !rest.isEmpty { result.append((ShoppingCatalog.other, rest)) }
        return result
    }

    @ViewBuilder private var itemsContent: some View {
        if list.groupByCategory {
            ForEach(groups, id: \.0.id) { g in
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text((g.0.emoji + " " + g.0.title).uppercased())
                        .font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        .padding(.horizontal, 4)
                    itemsView(g.1)
                }
            }
        } else {
            itemsView(ordered(openItems))
        }
        if !doneItems.isEmpty { doneSection }
    }

    @ViewBuilder private func itemsView(_ items: [ShoppingItem]) -> some View {
        if list.viewMode == "list" {
            VStack(spacing: 8) { ForEach(items) { rowView($0) } }
        } else {
            tilesGrid(items)
        }
    }

    private func tilesGrid(_ items: [ShoppingItem]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 98, maximum: 150), spacing: 12)], spacing: 14) {
            ForEach(items) { item in
                Button { toggle(item) } label: {
                    ProductTile(product: ShoppingStore.product(for: item, photos: photos), checked: item.isChecked, quantity: item.quantity)
                }
                .buttonStyle(PressStyle())
                .contextMenu { itemMenu(item) }
            }
        }
    }

    private func rowView(_ item: ShoppingItem) -> some View {
        let c = tileCorners(item.key)
        return HStack(spacing: 12) {
            Button { toggle(item) } label: {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26))
                    .foregroundStyle(item.isChecked ? DS.green : DS.inkSoft)
            }
            .buttonStyle(.plain)
            Text(item.emoji).font(.system(size: 22)).frame(width: 42, height: 42)
                .glowTile(ShoppingCatalog.category(item.categoryID).gamma, tl: c.0 / 2, tr: c.1 / 2, br: c.2 / 2, bl: c.3 / 2)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.name).font(.system(.body, weight: .medium)).strikethrough(item.isChecked).foregroundStyle(DS.ink)
                    if item.isFrozen { Image(systemName: "snowflake").font(.system(size: 11)).foregroundStyle(DS.blue) }
                }
                if !item.note.isEmpty { Text(item.note).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(2) }
            }
            Spacer(minLength: 0)
            if !item.quantity.isEmpty {
                Text(item.quantity).font(.system(size: 12, weight: .bold)).foregroundStyle(DS.onLime)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(DS.lime, in: Capsule())
            }
            Button { editingItem = item } label: {
                Image(systemName: "ellipsis").foregroundStyle(DS.inkSoft).frame(width: 28, height: 36)
            }
            .buttonStyle(.plain)
        }
        .opacity(item.isChecked ? 0.55 : 1)
        .card(padding: 10)
        .contextMenu { itemMenu(item) }
    }

    @ViewBuilder private func itemMenu(_ item: ShoppingItem) -> some View {
        Button { toggle(item) } label: {
            Label(item.isChecked ? "Вернуть в список" : "Куплено", systemImage: item.isChecked ? "arrow.uturn.backward" : "checkmark")
        }
        Button { editingItem = item } label: { Label("Количество и заметка", systemImage: "pencil") }
        Button(role: .destructive) { remove(item) } label: { Label("Удалить", systemImage: "trash") }
    }

    private var doneSection: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                Button { withAnimation(DS.Motion.move) { showDone.toggle() } } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right").rotationEffect(.degrees(showDone ? 90 : 0)).font(.system(size: 11, weight: .bold))
                        Text("КУПЛЕНО · \(doneItems.count)").font(.system(.caption, weight: .semibold)).tracking(0.8)
                    }
                    .foregroundStyle(DS.inkSoft)
                }
                .buttonStyle(.plain)
                Spacer()
                Button("Очистить") { ShoppingStore.clearChecked(list, context: modelContext) }
                    .font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.accent)
            }
            .padding(.horizontal, 4)
            if showDone { itemsView(doneItems) }
        }
        .padding(.top, DS.s8)
    }

    // MARK: Действия

    private func toggle(_ item: ShoppingItem) {
        withAnimation(DS.Motion.move) { ShoppingStore.toggleChecked(item, context: modelContext) }
    }

    private func remove(_ item: ShoppingItem) {
        modelContext.delete(item)
        try? modelContext.save()
    }

    private func deleteList() {
        NotificationManager.shared.scheduleShoppingReminder(listID: list.id, title: list.name, date: nil)
        modelContext.delete(list)
        try? modelContext.save()
        dismiss()
    }
}

/// Количество и заметка к позиции.
struct ShoppingItemEditView: View {
    @Bindable var item: ShoppingItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    HStack(spacing: 14) {
                        Text(item.emoji).font(.system(size: 36)).frame(width: 64, height: 64)
                            .glowTile(ShoppingCatalog.category(item.categoryID).gamma, tl: 22, tr: 12, br: 22, bl: 22)
                        Text(item.name).font(DS.title(24))
                        Spacer()
                    }
                    FieldCard(title: "Количество") {
                        TextField("1 или 200 г и т. д.", text: $item.quantity).font(.system(.body, weight: .medium))
                    }
                    FieldCard(title: "Заметка") {
                        TextField("Например, без лактозы", text: $item.note, axis: .vertical).lineLimit(1...4)
                    }
                    Button(role: .destructive) {
                        modelContext.delete(item)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        Label("Удалить из списка", systemImage: "trash").frame(maxWidth: .infinity)
                    }
                    .padding(.top, DS.s8)
                }
                .padding(.horizontal, DS.s16)
                .padding(.top, DS.s16)
            }
            .warmScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Готово") { try? modelContext.save(); dismiss() } }
            }
        }
    }
}

/// Новый список или оформление существующего: название, значок, цвет, напоминание.
struct ShoppingListEditView: View {
    let list: ShoppingList?
    var nextOrder = 0
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var emoji = "🛒"
    @State private var colorIndex = 0
    @State private var hasReminder = false
    @State private var reminder = Date.now.addingTimeInterval(3600)

    private let emojis = ["🛒", "🥦", "🏠", "🎉", "🍳", "🧴", "🐾", "💊", "🎁", "🧺", "🥩", "🍰"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: list == nil ? "Новый список" : "Оформление")
                preview
                FieldCard(title: "Название") {
                    TextField("Например, Продукты на неделю", text: $name).font(.system(.body, weight: .medium))
                }
                FieldCard(title: "Значок") { emojiPicker }
                FieldCard(title: "Цвет") { colorPicker }
                FieldCard(title: "Напоминание") {
                    Toggle("Напомнить о покупках", isOn: $hasReminder.animation())
                    if hasReminder { DatePicker("Когда", selection: $reminder) }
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
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear(perform: load)
    }

    private var gamma: Gamma { ShoppingCatalog.gammas[colorIndex % ShoppingCatalog.gammas.count] }

    private var preview: some View {
        HStack(spacing: 14) {
            Text(emoji).font(.system(size: 30)).frame(width: 56, height: 56)
                .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(name.isEmpty ? "Название списка" : name).font(.system(.title3, weight: .bold)).lineLimit(1)
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .glowTile(gamma, tl: 28, tr: 14, br: 28, bl: 28)
    }

    private var emojiPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(emojis, id: \.self) { e in
                    Button { emoji = e } label: {
                        Text(e).font(.system(size: 26)).frame(width: 46, height: 46)
                            .background(emoji == e ? DS.lime.opacity(0.9) : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var colorPicker: some View {
        HStack(spacing: 10) {
            ForEach(0..<ShoppingCatalog.gammas.count, id: \.self) { i in
                Button { withAnimation(DS.Motion.tap) { colorIndex = i } } label: {
                    Circle()
                        .fill(LinearGradient(colors: ShoppingCatalog.gammas[i].colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 36, height: 36)
                        .overlay(Circle().strokeBorder(DS.lime, lineWidth: colorIndex == i ? 3 : 0))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func load() {
        guard let list else { return }
        name = list.name
        emoji = list.emoji
        colorIndex = list.colorIndex
        if let r = list.reminder { hasReminder = true; reminder = r }
    }

    private func save() {
        let target = list ?? ShoppingList(name: name, colorIndex: colorIndex, emoji: emoji)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.emoji = emoji
        target.colorIndex = colorIndex
        target.reminder = hasReminder ? reminder : nil
        if list == nil {
            target.sortOrder = nextOrder
            modelContext.insert(target)
        }
        try? modelContext.save()
        NotificationManager.shared.scheduleShoppingReminder(listID: target.id, title: target.name, date: target.reminder)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}
