import SwiftUI
import SwiftData

/// Круглое фото рецепта или градиент со значком первого ингредиента.
struct RecipeCircle: View {
    let recipe: ShoppingRecipe

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { content }
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
    }

    @ViewBuilder private var content: some View {
        if let data = recipe.photoData, let ui = UIImage(data: data) {
            Image(uiImage: ui).resizable().scaledToFill()
        } else {
            let first = recipe.ingredients.first.map { PipePair.split($0).0 } ?? ""
            let emoji = ShoppingCatalog.byKey[first]?.emoji ?? "🍽️"
            ZStack {
                LinearGradient(colors: Gamma.forName(recipe.title).colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(emoji).font(.system(size: 54))
            }
        }
    }
}

/// Вкладка «Рецепты»: две колонки карточек.
struct ShoppingRecipesSection: View {
    let recipes: [ShoppingRecipe]
    let onOpen: (ShoppingRecipe) -> Void
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            if recipes.isEmpty { empty }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Array(recipes.enumerated()), id: \.element.id) { i, r in
                    Button { onOpen(r) } label: { card(r) }
                        .buttonStyle(PressStyle())
                        .appear(i)
                }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: DS.s16) {
            Text("🍳").font(.system(size: 52))
            Text("Рецепты с ингредиентами").font(.system(.title3, weight: .bold))
            Text("Сохрани рецепт, а продукты из него добавляй в список одним касанием.")
                .font(.subheadline).foregroundStyle(DS.inkSoft).multilineTextAlignment(.center)
            PillButton(title: "Новый рецепт", systemImage: "plus", prominent: true, action: onCreate)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s16)
        .card()
    }

    private func card(_ r: ShoppingRecipe) -> some View {
        VStack(spacing: 10) {
            RecipeCircle(recipe: r).padding(.horizontal, 6)
            Text(r.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                .multilineTextAlignment(.center).lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 38, alignment: .top)
            EmojiStrip(keys: r.ingredients.map { PipePair.split($0).0 }, limit: 3)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial, in: Capsule())
        }
        .card(padding: 14)
    }
}

/// Рецепт: шаги и ингредиенты, добавление ингредиентов в список.
struct RecipeDetailView: View {
    let recipe: ShoppingRecipe
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ShoppingList.sortOrder) private var lists: [ShoppingList]
    @Query(sort: \CustomProduct.createdAt) private var customs: [CustomProduct]
    @State private var mode = 0
    @State private var excluded: Set<String> = []
    @State private var listID: UUID?
    @State private var added = false
    @State private var editing = false
    @State private var showActions = false
    @State private var confirmDelete = false

    private var ingredients: [IngItem] { IngItem.parse(recipe.ingredients) }
    private var selectedCount: Int { ingredients.filter { !excluded.contains($0.key) }.count }
    private var targetList: ShoppingList? { lists.first { $0.id == listID } ?? lists.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    hero
                    Text(recipe.title).font(DS.title(28)).tracking(-0.4)
                    AuroraSegmented(selection: $mode, items: [(0, "Шаги"), (1, "Ингредиенты")])
                    if mode == 0 { stepsView } else { ingredientsView }
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, 40)
            }
            .warmScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { editing = true } label: { Label("Изменить", systemImage: "pencil") }
                        Button(role: .destructive) { confirmDelete = true } label: { Label("Удалить", systemImage: "trash") }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .sheet(isPresented: $editing) { NavigationStack { RecipeEditView(recipe: recipe) } }
            .confirmationDialog("Удалить рецепт?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) {
                    modelContext.delete(recipe)
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }

    private var hero: some View {
        Group {
            if let data = recipe.photoData {
                CoverImage(data: data, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            } else {
                RecipeCircle(recipe: recipe).frame(width: 140).frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: Шаги

    private var stepsView: some View {
        VStack(spacing: 10) {
            if recipe.steps.isEmpty { EmptyHint(systemImage: "list.number", text: "Шагов пока нет.") }
            ForEach(Array(recipe.steps.enumerated()), id: \.offset) { i, raw in stepCard(i, raw) }
        }
    }

    private func stepCard(_ index: Int, _ raw: String) -> some View {
        let (key, text) = PipePair.split(raw)
        let product = ShoppingStore.product(forKey: key, customs: customs)
        let qty = ingredients.first { $0.key == key }?.qty ?? ""
        return HStack(alignment: .top, spacing: 12) {
            if let product {
                Text(product.emoji).font(.system(size: 28)).frame(width: 56, height: 56)
                    .glowTile(ShoppingCatalog.category(product.categoryID).gamma, tl: 18, tr: 10, br: 18, bl: 18)
            } else {
                AuroraBadge(text: "\(index + 1)", gamma: .goals).frame(width: 56, height: 56)
            }
            VStack(alignment: .leading, spacing: 5) {
                if let product { Text(product.name).font(.system(.headline, weight: .bold)).foregroundStyle(DS.ink) }
                if !qty.isEmpty {
                    Text(qty).font(.system(size: 12, weight: .bold)).foregroundStyle(DS.onLime)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(DS.lime, in: Capsule())
                }
                Text(text).font(.subheadline).foregroundStyle(DS.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 12)
    }

    // MARK: Ингредиенты

    private var ingredientsView: some View {
        let products = ingredients.compactMap { ShoppingStore.product(forKey: $0.key, customs: customs) }
        return VStack(alignment: .leading, spacing: DS.s16) {
            if products.isEmpty { EmptyHint(systemImage: "basket", text: "Ингредиентов пока нет.") }
            ProductGrid(
                products: products,
                isOn: { !excluded.contains($0.key) },
                qty: { p in ingredients.first { $0.key == p.key }?.qty ?? "" },
                onTap: { p in
                    if excluded.contains(p.key) { excluded.remove(p.key) } else { excluded.insert(p.key) }
                }
            )
            listPicker
            Button(action: addToList) {
                Text(added ? "Добавлено ✓" : "Добавить в список · \(selectedCount)")
                    .font(.system(.headline, weight: .bold))
                    .foregroundStyle(DS.onLime)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(DS.lime, in: Capsule())
                    .shadow(color: DS.lime.opacity(0.4), radius: 12, y: 5)
            }
            .buttonStyle(PressStyle())
            .disabled(selectedCount == 0)
        }
    }

    private var listPicker: some View {
        HStack {
            Text("Список").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.inkSoft)
            Spacer()
            Menu {
                ForEach(lists) { l in Button(l.name) { listID = l.id } }
            } label: {
                HStack(spacing: 6) {
                    Text(targetList?.name ?? "Новый список")
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                }
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(DS.ink)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(.ultraThinMaterial, in: Capsule())
            }
        }
    }

    private func addToList() {
        let list: ShoppingList
        if let t = targetList {
            list = t
        } else {
            list = ShoppingList(name: "Продукты")
            modelContext.insert(list)
        }
        let pairs = recipe.ingredients.filter { !excluded.contains(PipePair.split($0).0) }
        ShoppingStore.addAll(pairs, to: list, customs: customs, context: modelContext)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(DS.Motion.tap) { added = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            withAnimation(DS.Motion.tap) { added = false }
        }
    }
}

struct RecipeStepDraft: Identifiable, Hashable {
    var id = UUID()
    var key: String
    var text: String
}

/// Создание и изменение рецепта.
struct RecipeEditView: View {
    let recipe: ShoppingRecipe?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomProduct.createdAt) private var customs: [CustomProduct]
    @State private var title = ""
    @State private var photo: Data?
    @State private var ingredients: [IngItem] = []
    @State private var steps: [RecipeStepDraft] = []

    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: recipe == nil ? "Новый рецепт" : "Изменить рецепт")
                FieldCard(title: "Название") {
                    TextField("Например, жареная индейка", text: $title).font(.system(.body, weight: .medium))
                }
                FieldCard(title: "Фото") {
                    if let photo { CoverImage(data: photo, height: 160).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)) }
                    PhotoSourceRow(data: $photo)
                }
                FieldCard(title: "Ингредиенты · \(ingredients.count)") {
                    IngredientsEditor(items: $ingredients, customs: customs)
                }
                FieldCard(title: "Шаги") { stepsEditor }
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

    private var stepsEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach($steps) { $step in stepRow($step) }
            Button { steps.append(RecipeStepDraft(key: "", text: "")) } label: {
                Label("Добавить шаг", systemImage: "plus")
                    .font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
            }
            .buttonStyle(PressStyle())
        }
    }

    private func stepRow(_ step: Binding<RecipeStepDraft>) -> some View {
        let id = step.wrappedValue.id
        return HStack(alignment: .top, spacing: 8) {
            ingredientMenu(step)
            TextField("Добавить действие", text: step.text, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(spacing: 4) {
                Button { move(id, by: -1) } label: { Image(systemName: "chevron.up").font(.system(size: 12, weight: .bold)) }
                Button { move(id, by: 1) } label: { Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)) }
            }
            .buttonStyle(.plain).foregroundStyle(DS.inkSoft)
            Button { steps.removeAll { $0.id == id } } label: {
                Image(systemName: "minus.circle.fill").font(.system(size: 22)).foregroundStyle(DS.red)
            }
            .buttonStyle(.plain)
        }
    }

    private func ingredientMenu(_ step: Binding<RecipeStepDraft>) -> some View {
        let current = ShoppingStore.product(forKey: step.wrappedValue.key, customs: customs)
        return Menu {
            Button("Без ингредиента") { step.wrappedValue.key = "" }
            ForEach(ingredients) { ing in
                if let p = ShoppingStore.product(forKey: ing.key, customs: customs) {
                    Button(p.emoji + " " + p.name) { step.wrappedValue.key = ing.key }
                }
            }
        } label: {
            Group {
                if let current { Text(current.emoji).font(.system(size: 22)) }
                else { Image(systemName: "link.badge.plus").font(.system(size: 17)).foregroundStyle(DS.inkSoft) }
            }
            .frame(width: 42, height: 42)
            .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let i = steps.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard steps.indices.contains(j) else { return }
        withAnimation(DS.Motion.tap) { steps.swapAt(i, j) }
    }

    private func load() {
        guard let recipe else { return }
        title = recipe.title
        photo = recipe.photoData
        ingredients = IngItem.parse(recipe.ingredients)
        steps = recipe.steps.map { raw in
            let (k, t) = PipePair.split(raw)
            return RecipeStepDraft(key: k, text: t)
        }
    }

    private func save() {
        let target = recipe ?? ShoppingRecipe(title: title)
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.photoData = photo
        target.ingredients = IngItem.raw(ingredients)
        target.steps = steps
            .filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { PipePair.join($0.key, $0.text) }
        if recipe == nil { modelContext.insert(target) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}
