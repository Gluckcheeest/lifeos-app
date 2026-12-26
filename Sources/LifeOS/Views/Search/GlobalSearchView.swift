import SwiftUI
import SwiftData

/// Поиск сразу по задачам, целям, идеям, ресурсам, поездкам и клиентам.
struct GlobalSearchView: View {
    @Query private var tasks: [TaskItem]
    @Query private var goals: [Goal]
    @Query private var ideas: [Idea]
    @Query private var resources: [Resource]
    @Query private var trips: [Trip]
    @Query private var clients: [Client]
    @Query private var notes: [Note]
    @Query private var wishes: [WishItem]
    @Query private var courses: [Course]
    @Query private var contents: [ContentItem]
    @Query private var areas: [LifeArea]
    @Query private var shopItems: [ShoppingItem]
    @Query private var shopRecipes: [ShoppingRecipe]
    @Query private var petRecs: [PetRecord]
    @Query private var allPets: [Pet]
    @State private var text = ""
    @FocusState private var focused: Bool

    private var q: String { text.trimmingCharacters(in: .whitespaces) }
    private func hit(_ s: String...) -> Bool { s.contains { $0.localizedCaseInsensitiveContains(q) } }

    private var foundTasks: [TaskItem] { tasks.filter { $0.parentTask == nil && hit($0.title, $0.notes) }.prefix(15).map { $0 } }
    private var foundGoals: [Goal] { goals.filter { hit($0.title) } }
    private var foundIdeas: [Idea] { ideas.filter { hit($0.title, $0.ideaDescription, $0.hypothesis) } }
    private var foundResources: [Resource] { resources.filter { hit($0.title) } }
    private var foundTrips: [Trip] { trips.filter { hit($0.title) } }
    private var foundClients: [Client] { clients.filter { hit($0.name) } }

    private var foundNotes: [Note] { notes.filter { $0.trashedAt == nil && hit($0.title, $0.body) } }
    private var foundWishes: [WishItem] { wishes.filter { hit($0.title, $0.notes) } }
    private var foundCourses: [Course] { courses.filter { hit($0.title) } }
    private var foundContents: [ContentItem] { contents.filter { hit($0.topic, $0.postText) } }
    private var foundAreas: [LifeArea] { areas.filter { hit($0.name) } }

    private var foundShop: [ShoppingItem] { shopItems.filter { hit($0.name, $0.note) }.prefix(15).map { $0 } }
    private var foundPets: [PetRecord] { petRecs.filter { !$0.title.isEmpty && hit($0.title, $0.subtitle, $0.notes) && $0.kind != PetKind.routineLog.rawValue && $0.kind != PetKind.habitLog.rawValue }.prefix(15).map { $0 } }
    private func petName(_ r: PetRecord) -> String { allPets.first { $0.id == r.petID }?.name ?? "" }
    private var foundRecipes: [ShoppingRecipe] { shopRecipes.filter { hit($0.title) } }

    private var totalFound: Int {
        foundPets.count + foundShop.count + foundRecipes.count + foundNotes.count + foundWishes.count + foundCourses.count + foundContents.count + foundAreas.count + foundTasks.count
            + foundGoals.count + foundIdeas.count + foundResources.count + foundTrips.count + foundClients.count
    }

    private var isEmpty: Bool {
        foundPets.isEmpty && foundShop.isEmpty && foundRecipes.isEmpty && foundNotes.isEmpty && foundWishes.isEmpty && foundCourses.isEmpty && foundContents.isEmpty && foundAreas.isEmpty && foundTasks.isEmpty && foundGoals.isEmpty && foundIdeas.isEmpty && foundResources.isEmpty && foundTrips.isEmpty && foundClients.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
                    TextField("Искать везде", text: $text).focused($focused).submitLabel(.search)
                    if !text.isEmpty {
                        Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(DS.inkSoft) }
                    }
                }
                .padding(14)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous)
                    .strokeBorder(focused ? AnyShapeStyle(DS.accentGradient) : AnyShapeStyle(DS.line), lineWidth: focused ? 1.5 : 0.5))
                .animation(DS.Motion.tap, value: focused)

                if q.isEmpty {
                    EmptyHint(systemImage: "magnifyingglass", text: "Поиск по задачам, целям, идеям, ресурсам, поездкам, клиентам, заметкам и желаниям")
                } else if isEmpty {
                    EmptyHint(systemImage: "questionmark.circle", text: "Ничего не найдено")
                } else {
                    AuroraHero(gamma: .habits, caption: "Найдено", value: "\(totalFound)", subtitle: "по запросу «\(q)»", icon: "magnifyingglass")
                        .appear(0)
                    group("Задачи", "checkmark.circle", DS.accent, foundTasks) { t in
                        NavigationLink(value: t) { line(t.title, t.date?.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated))) }
                    }
                    group("Цели", "target", DS.green, foundGoals) { g in
                        NavigationLink(value: g) { line(g.title, g.scope.title) }
                    }
                    group("Идеи", "lightbulb", DS.yellow, foundIdeas) { i in
                        NavigationLink(value: i) { line(i.title, i.status.title) }
                    }
                    group("Ресурсы", "books.vertical", DS.blue, foundResources) { r in line(r.title, nil) }
                    group("Поездки", "airplane", DS.purple, foundTrips) { t in line(t.title, nil) }
                    group("Клиенты", "person.2", DS.pink, foundClients) { c in line(c.name, nil) }
                    group("Покупки", "cart", DS.green, foundShop) { i in
                        if let l = i.list { NavigationLink(value: l) { line(i.emoji + " " + i.name, l.name) } }
                        else { line(i.emoji + " " + i.name, nil) }
                    }
                    group("Питомцы", "pawprint", DS.accent, foundPets) { r in line(r.title, petName(r) + " · " + r.kindValue.single) }
                    group("Рецепты", "fork.knife", DS.green, foundRecipes) { r in line(r.title, nil) }
                    group("Заметки", "note.text", DS.blue, foundNotes) { n in line(n.title.isEmpty ? "Без названия" : n.title, n.category) }
                    group("Wishlist", "gift", DS.pink, foundWishes) { w in line(w.title, w.category) }
                    group("Курсы", "graduationcap", DS.blue, foundCourses) { c in line(c.title, c.statusRaw) }
                    group("Контент", "mic", DS.pink, foundContents) { c in line(c.topic, c.status) }
                    group("Сферы жизни", "chart.pie", DS.green, foundAreas) { a in line(a.name, nil) }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Поиск")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: TaskItem.self) { TaskEditView(task: $0) }
        .navigationDestination(for: Goal.self) { GoalEditView(goal: $0) }
        .navigationDestination(for: ShoppingList.self) { ShoppingListView(list: $0).warmScreen() }
        .navigationDestination(for: Idea.self) { IdeaEditView(idea: $0) }
        .onAppear { focused = true }
    }

    @ViewBuilder
    private func group<T: PersistentModel, R: View>(_ title: String, _ icon: String, _ tint: Color, _ items: [T], @ViewBuilder row: @escaping (T) -> R) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: DS.s8) {
                Label(title.uppercased(), systemImage: icon)
                    .font(.system(.caption, weight: .bold)).tracking(0.8).foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(tint.gradient, in: Capsule())
                ForEach(Array(items.enumerated()), id: \.element.persistentModelID) { index, item in
                    AuroraRow(gamma: Gamma.forName(title), index: index) { row(item) }
                }
            }
            .appear(abs(title.hashValue) % 8)
        }
    }

    private func line(_ title: String, _ sub: String?) -> some View {
        HStack {
            Text(title).foregroundStyle(.white).multilineTextAlignment(.leading)
            Spacer()
            if let sub { Text(sub).font(.footnote).foregroundStyle(.white.opacity(0.85)) }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
