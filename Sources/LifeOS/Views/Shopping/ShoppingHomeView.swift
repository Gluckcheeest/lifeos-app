import SwiftUI
import SwiftData

/// Раздел «Покупки»: списки, рецепты, шаблоны.
struct ShoppingHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ShoppingList.sortOrder) private var lists: [ShoppingList]
    @Query(sort: \ShoppingTemplate.createdAt) private var templates: [ShoppingTemplate]
    @Query(sort: \ShoppingRecipe.createdAt) private var recipes: [ShoppingRecipe]
    @Query(sort: \CustomProduct.createdAt) private var customs: [CustomProduct]

    @State private var tab = 0
    @State private var newList = false
    @State private var editList: ShoppingList?
    @State private var editTemplate: ShoppingTemplate?
    @State private var newTemplate = false
    @State private var openRecipe: ShoppingRecipe?
    @State private var newRecipe = false
    @State private var seeded = false

    private var remaining: Int { lists.reduce(0) { $0 + $1.openCount } }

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
                ScreenHeader(title: "Список покупок", subtitle: "Списки, рецепты, шаблоны") {
                    CircleIconButton(systemImage: "plus") { addTapped() }
                }
                AuroraHero(gamma: .tasks, caption: "Осталось купить", value: "\(remaining)",
                           subtitle: "в \(lists.count) \(lists.count == 1 ? "списке" : "списках")", progress: nil, icon: "cart")
                    .appear(0)
                AuroraSegmented(selection: $tab, items: [(0, "Списки"), (1, "Рецепты"), (2, "Шаблоны")])
                switch tab {
                case 0: listsSection
                case 1: ShoppingRecipesSection(recipes: recipes, onOpen: { openRecipe = $0 }, onCreate: { newRecipe = true })
                default: ShoppingTemplatesSection(templates: templates, lists: lists, customs: customs,
                                                  onEdit: { editTemplate = $0 }, onCreate: { newTemplate = true })
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: ShoppingList.self) { ShoppingListView(list: $0).warmScreen() }
        .sheet(isPresented: $newList) { NavigationStack { ShoppingListEditView(list: nil, nextOrder: (lists.last?.sortOrder ?? 0) + 1) } }
        .sheet(item: $editList) { l in NavigationStack { ShoppingListEditView(list: l) } }
        .sheet(isPresented: $newTemplate) { NavigationStack { TemplateEditView(template: nil) } }
        .sheet(item: $editTemplate) { t in NavigationStack { TemplateEditView(template: t) } }
        .sheet(isPresented: $newRecipe) { NavigationStack { RecipeEditView(recipe: nil) } }
        .sheet(item: $openRecipe) { RecipeDetailView(recipe: $0) }
        .onAppear(perform: seedIfNeeded)
    }

    private func addTapped() {
        switch tab {
        case 0: newList = true
        case 1: newRecipe = true
        default: newTemplate = true
        }
    }

    private func seedIfNeeded() {
        guard !seeded else { return }
        seeded = true
        if lists.isEmpty {
            modelContext.insert(ShoppingList(name: "Продукты"))
            try? modelContext.save()
        }
    }

    // MARK: Списки

    private var listsSection: some View {
        VStack(spacing: DS.s12) {
            ForEach(Array(lists.enumerated()), id: \.element.id) { i, list in
                NavigationLink(value: list) { card(list, index: i) }
                    .buttonStyle(PressStyle())
                    .contextMenu { menu(list, index: i) }
                    .draggable(list.id.uuidString)
                    .dropDestination(for: String.self) { ids, _ in drop(ids, onto: list) }
            }
        }
    }

    private func card(_ list: ShoppingList, index: Int) -> some View {
        let gamma = ShoppingCatalog.gammas[abs(list.colorIndex) % ShoppingCatalog.gammas.count]
        return AuroraRow(gamma: gamma, index: index) {
            HStack(spacing: 14) {
                Text(list.emoji).font(.system(size: 28)).frame(width: 54, height: 54)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(list.name).font(.system(.headline, weight: .bold)).lineLimit(1)
                    Text(list.allItems.isEmpty ? "Пока пусто" : "\(list.openCount) осталось · \(list.doneCount) куплено")
                        .font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
                if list.reminder != nil { Image(systemName: "bell.fill").font(.system(size: 13)).opacity(0.85) }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).opacity(0.7)
            }
        }
    }

    @ViewBuilder private func menu(_ list: ShoppingList, index: Int) -> some View {
        Button { editList = list } label: { Label("Оформление", systemImage: "paintpalette") }
        Button { duplicate(list) } label: { Label("Дублировать", systemImage: "plus.square.on.square") }
        if index > 0 { Button { move(list, to: index - 1) } label: { Label("Выше", systemImage: "arrow.up") } }
        if index < lists.count - 1 { Button { move(list, to: index + 1) } label: { Label("Ниже", systemImage: "arrow.down") } }
        Button { ShoppingStore.clearChecked(list, context: modelContext) } label: { Label("Убрать купленное", systemImage: "checkmark.circle") }
        Button(role: .destructive) { delete(list) } label: { Label("Удалить", systemImage: "trash") }
    }

    private func duplicate(_ list: ShoppingList) {
        let copy = ShoppingList(name: list.name + " (копия)", colorIndex: list.colorIndex, emoji: list.emoji)
        copy.sortOrder = (lists.last?.sortOrder ?? 0) + 1
        modelContext.insert(copy)
        for item in list.allItems {
            let n = ShoppingItem(product: ShopProduct(key: item.key, name: item.name, emoji: item.emoji, categoryID: item.categoryID, frozen: item.isFrozen, photo: nil), list: copy)
            n.quantity = item.quantity
            n.note = item.note
            modelContext.insert(n)
        }
        try? modelContext.save()
    }

    private func move(_ list: ShoppingList, to index: Int) {
        var arr = lists
        guard let from = arr.firstIndex(where: { $0.id == list.id }) else { return }
        arr.remove(at: from)
        arr.insert(list, at: index)
        withAnimation(DS.Motion.move) {
            for (i, l) in arr.enumerated() { l.sortOrder = i }
        }
        try? modelContext.save()
    }

    private func drop(_ ids: [String], onto target: ShoppingList) -> Bool {
        guard let raw = ids.first, let dragged = lists.first(where: { $0.id.uuidString == raw }),
              dragged.id != target.id, let to = lists.firstIndex(where: { $0.id == target.id }) else { return false }
        move(dragged, to: to)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        return true
    }

    private func delete(_ list: ShoppingList) {
        NotificationManager.shared.scheduleShoppingReminder(listID: list.id, title: list.name, date: nil)
        modelContext.delete(list)
        try? modelContext.save()
    }
}
