import SwiftUI
import SwiftData

/// «Библиотека»: ресурсы по категориям и книги.
struct LibraryView: View {
    private enum Segment: String, CaseIterable, Identifiable {
        case resources = "Ресурсы"
        case books = "Книги"
        var id: String { rawValue }
    }

    @State private var segment: Segment = .resources
    @Query private var allBooks: [Book]
    @Query private var allResources: [Resource]
    private var readThisYear: Int {
        allBooks.filter { $0.progress == .finished && ($0.finishedDate.map { Calendar.current.isDate($0, equalTo: .now, toGranularity: .year) } ?? false) }.count
    }
    @State private var isPresentingNewBook = false
    @State private var isPresentingNewCategory = false
    @State private var newCategoryName = ""
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Библиотека", subtitle: "Ресурсы и книги") {
                    CircleIconButton(systemImage: "plus") {
                        if segment == .books { isPresentingNewBook = true } else { isPresentingNewCategory = true }
                    }
                }
                AuroraHero(gamma: .goals, caption: segment == .books ? "Книги" : "Ресурсы", value: "\(segment == .books ? allBooks.count : allResources.count)",
                           subtitle: segment == .books ? "прочитано в этом году: \(readThisYear)" : "во всех категориях", icon: segment == .books ? "book.fill" : "books.vertical.fill")
                    .appear(0)
                AuroraSegmented(selection: $segment, items: Segment.allCases.map { ($0, $0.rawValue) })

                switch segment {
                case .resources: CategoriesSection()
                case .books: BooksSection()
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Category.self) { ResourcesListView(category: $0) }
        .sheet(isPresented: $isPresentingNewBook) { NavigationStack { BookEditView() } }
        .alert("Новая категория", isPresented: $isPresentingNewCategory) {
            TextField("Название", text: $newCategoryName)
            Button("Отмена", role: .cancel) { newCategoryName = "" }
            Button("Добавить") {
                let name = newCategoryName.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { modelContext.insert(Category(name: name)); try? modelContext.save() }
                newCategoryName = ""
            }
        }
    }
}

private struct CategoriesSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.name) private var categories: [Category]

    var body: some View {
        if categories.isEmpty {
            EmptyHint(systemImage: "square.stack.3d.up", text: "Создай категорию — например «Обучение» или «Подкасты».").card()
        }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
            ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                NavigationLink(value: category) {
                    CategoryTile(category: category, index: index)
                }
                .buttonStyle(PressStyle())
                .contextMenu {
                    Button("Удалить", systemImage: "trash", role: .destructive) {
                        modelContext.delete(category); try? modelContext.save()
                    }
                }
            }
        }
    }
}

private struct ResourcesListView: View {
    @Environment(\.modelContext) private var modelContext
    let category: Category
    @State private var isPresentingNewResource = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                ScreenHeader(title: category.name, subtitle: "\(category.resources.count) ресурсов") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewResource = true }
                }
                CoverPicker(data: Binding(get: { category.coverData }, set: { category.coverData = $0; try? modelContext.save() })) {
                    Label(category.coverData == nil ? "Добавить обложку" : "Сменить обложку", systemImage: "photo").font(.subheadline)
                }
                if category.resources.isEmpty {
                    EmptyHint(systemImage: "play.rectangle", text: "Пока пусто. Добавь первый ресурс.").card()
                }
                ForEach(category.resources) { resource in
                    ResourceCard(resource: resource)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isPresentingNewResource) {
            NavigationStack { ResourceEditView(category: category) }
        }
    }
}

private struct ResourceCard: View {
    @Bindable var resource: Resource
    @Environment(\.modelContext) private var modelContext
    @State private var editing = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(alignment: .firstTextBaseline) {
                Text(resource.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                Spacer()
                Button {
                    withAnimation(DS.Motion.tap) { resource.isFavorite.toggle() }
                    try? modelContext.save()
                } label: {
                    Image(systemName: resource.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(resource.isFavorite ? DS.pink : DS.inkSoft)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PressStyle())
            }
            if !resource.author.isEmpty { Text(resource.author).font(.footnote).foregroundStyle(DS.inkSoft) }
            HStack(spacing: 6) {
                ForEach(ResourceStatus.allCases.filter { $0 != .notRelevant }) { st in
                    Button {
                        withAnimation(DS.Motion.tap) { resource.status = st }
                        try? modelContext.save()
                    } label: {
                        Chip(text: st.title, color: st.group.tint, filled: resource.status == st)
                    }
                    .buttonStyle(PressStyle())
                }
                if let minutes = resource.durationMinutes { Chip(text: "\(minutes) мин", color: DS.inkSoft) }
            }
            if let url = resource.url { Link(destination: url) { Label("Открыть", systemImage: "arrow.up.right") }.font(.footnote) }
        }
        .card()
        .sheet(isPresented: $editing) {
            if let c = resource.category { NavigationStack { ResourceEditView(category: c, resource: resource) } }
        }
        .contextMenu {
            Button("Изменить", systemImage: "pencil") { editing = true }
            Button("Удалить", systemImage: "trash", role: .destructive) {
                modelContext.delete(resource); try? modelContext.save()
            }
        }
    }
}

private struct BooksSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Book.title) private var books: [Book]
    @State private var editing: Book?

    private var reading: [Book] { books.filter { $0.progress == .reading } }
    private var wishlist: [Book] { books.filter { $0.progress == .wishlist } }
    private var finished: [(String, [Book])] {
        let done = books.filter { $0.progress == .finished }
        let cal = Calendar.current
        let g = Dictionary(grouping: done) { b -> Date in
            let d = b.finishedDate ?? b.createdAt
            return cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? d
        }
        return g.keys.sorted(by: >).map { ($0.formatted(.dateTime.locale(DS.ru).month(.wide).year()).capitalized, g[$0] ?? []) }
    }

    var body: some View {
        Group {
            if books.isEmpty {
                EmptyHint(systemImage: "books.vertical", text: "Добавь книги, которые хочешь прочесть или уже читаешь.").card()
            }
            section("Читаю", reading)
            section("Вишлист", wishlist)
            ForEach(finished, id: \.0) { month, list in section("Прочитано · " + month, list) }
        }
        .sheet(item: $editing) { book in NavigationStack { BookEditView(book: book) } }
    }

    @ViewBuilder
    private func section(_ title: String, _ list: [Book]) -> some View {
        if !list.isEmpty {
            Text(title).font(DS.title(18)).foregroundStyle(DS.inkSoft).padding(.top, 4)
            ForEach(list) { book in
                Button { editing = book } label: {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(book.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).multilineTextAlignment(.leading)
                                if !book.author.isEmpty { Text(book.author).font(.footnote).foregroundStyle(DS.inkSoft) }
                            }
                            Spacer()
                            if let r = book.rating { Text(String(repeating: "★", count: r)).font(.footnote).foregroundStyle(DS.yellow) }
                        }
                        if !book.genres.isEmpty || book.language != nil {
                            FlowLayout(spacing: 6) {
                                ForEach(book.genres, id: \.self) { Chip(text: $0.capitalized, color: DS.blue) }
                                if let l = book.language { Chip(text: l.capitalized, color: DS.inkSoft) }
                            }
                        }
                        HStack(spacing: 6) {
                            ForEach(BookProgress.allCases) { p in
                                Button {
                                    withAnimation(DS.Motion.tap) {
                                        book.progress = p
                                        if p == .finished, book.finishedDate == nil { book.finishedDate = .now }
                                    }
                                    try? modelContext.save()
                                } label: { Chip(text: p.title, color: p.group.tint, filled: book.progress == p) }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }
                .buttonStyle(PressStyle())
                .contextMenu {
                    Button("Удалить", systemImage: "trash", role: .destructive) {
                        modelContext.delete(book); try? modelContext.save()
                    }
                }
            }
        }
    }
}

private struct ResourceEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let category: Category
    var resource: Resource?

    @State private var title = ""
    @State private var author = ""
    @State private var status: ResourceStatus = .toWatch
    @State private var rating: Int?
    @State private var isFavorite = false
    @State private var link = ""
    @State private var language: String?
    @State private var minutes = ""

    static let languages = ["Английский", "Украинский", "Португальский", "Испанский"]

    init(category: Category, resource: Resource? = nil) {
        self.category = category
        self.resource = resource
        _title = State(initialValue: resource?.title ?? "")
        _author = State(initialValue: resource?.author ?? "")
        _status = State(initialValue: resource?.status ?? .toWatch)
        _rating = State(initialValue: resource?.rating)
        _isFavorite = State(initialValue: resource?.isFavorite ?? false)
        _link = State(initialValue: resource?.urlString ?? "")
        _language = State(initialValue: resource?.language)
        _minutes = State(initialValue: resource?.durationMinutes.map(String.init) ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Название", text: $title).font(DS.title(24))
                    Divider().overlay(DS.line)
                    TextField("Автор / канал", text: $author)
                    TextField("Ссылка", text: $link).keyboardType(.URL).textInputAutocapitalization(.never)
                    TextField("Длительность, мин", text: $minutes).keyboardType(.numberPad)
                }.card()
                VStack(alignment: .leading, spacing: DS.s8) {
                    FlowLayout(spacing: 6) {
                        ForEach(ResourceStatus.allCases) { st in
                            Button { withAnimation(DS.Motion.tap) { status = st } } label: {
                                Chip(text: st.title, color: st.group.tint, filled: status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    Divider().overlay(DS.line)
                    FlowLayout(spacing: 6) {
                        ForEach(Self.languages, id: \.self) { l in
                            Button { withAnimation(DS.Motion.tap) { language = language == l ? nil : l } } label: {
                                Chip(text: l, color: DS.blue, filled: language == l)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    Divider().overlay(DS.line)
                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { n in
                            Button { withAnimation(DS.Motion.tap) { rating = rating == n ? nil : n } } label: {
                                Image(systemName: (rating ?? 0) >= n ? "star.fill" : "star").font(.title3)
                                    .foregroundStyle((rating ?? 0) >= n ? DS.yellow : DS.inkSoft)
                            }.buttonStyle(PressStyle())
                        }
                        Spacer()
                        Toggle("Любимое", isOn: $isFavorite).labelsHidden().tint(DS.pink)
                        Image(systemName: "heart.fill").foregroundStyle(isFavorite ? DS.pink : DS.inkSoft)
                    }
                }.card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(resource == nil ? "Новый ресурс" : "Ресурс")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save).fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let r = resource ?? Resource(title: title, category: category)
        r.title = title.trimmingCharacters(in: .whitespaces)
        r.author = author
        r.status = status
        r.rating = rating
        r.isFavorite = isFavorite
        r.urlString = link.isEmpty ? nil : link
        r.language = language
        r.durationMinutes = Int(minutes)
        if resource == nil { modelContext.insert(r) }
        try? modelContext.save()
        dismiss()
    }
}

private struct BookEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var lifeAreas: [LifeArea]
    var book: Book?

    @State private var title = ""
    @State private var author = ""
    @State private var progress: BookProgress = .wishlist
    @State private var rating: Int?
    @State private var genres: Set<String> = []
    @State private var language: String?
    @State private var area: LifeArea?
    @State private var hasDate = false
    @State private var finished = Date.now

    static let genreOptions = ["ТРИЛЛЕР", "ХУДОЖЕСТВЕННЫЙ", "ИСТОРИЧЕСКИЙ", "НОН-ФИКШН", "ФАНТАСТИКА", "ФЭНТЕЗИ", "ДЕТЕКТИВ", "РОМАНТИКА", "БИОГРАФИЯ", "САМОРАЗВИТИЕ", "ПСИХОЛОГИЯ", "БИЗНЕС", "НАУКА", "КЛАССИКА"]
    static let languages = ["УКРАИНСКИЙ", "АНГЛИЙСКИЙ", "ИСПАНСКИЙ", "ПОРТУГАЛЬСКИЙ", "НЕМЕЦКИЙ", "ФРАНЦУЗСКИЙ"]

    init(book: Book? = nil) {
        self.book = book
        _title = State(initialValue: book?.title ?? "")
        _author = State(initialValue: book?.author ?? "")
        _progress = State(initialValue: book?.progress ?? .wishlist)
        _rating = State(initialValue: book?.rating)
        _genres = State(initialValue: Set(book?.genres ?? []))
        _language = State(initialValue: book?.language)
        _area = State(initialValue: book?.lifeArea)
        _hasDate = State(initialValue: book?.finishedDate != nil)
        _finished = State(initialValue: book?.finishedDate ?? .now)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Название", text: $title, axis: .vertical).font(DS.title(24))
                    Divider().overlay(DS.line)
                    TextField("Автор", text: $author)
                }.card()
                VStack(alignment: .leading, spacing: DS.s8) {
                    FlowLayout(spacing: 6) {
                        ForEach(BookProgress.allCases) { p in
                            Button { withAnimation(DS.Motion.tap) { progress = p } } label: {
                                Chip(text: p.title, color: p.group.tint, filled: progress == p)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    if progress == .finished {
                        Toggle(isOn: $hasDate.animation(DS.Motion.tap)) { Text("Дата прочтения").font(.subheadline) }.tint(DS.accent)
                        if hasDate { DatePicker("", selection: $finished, displayedComponents: .date).labelsHidden().tint(DS.accent) }
                    }
                    Divider().overlay(DS.line)
                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { n in
                            Button { withAnimation(DS.Motion.tap) { rating = rating == n ? nil : n } } label: {
                                Image(systemName: (rating ?? 0) >= n ? "star.fill" : "star").font(.title3)
                                    .foregroundStyle((rating ?? 0) >= n ? DS.yellow : DS.inkSoft)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }.card()
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text("ЖАНРЫ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    FlowLayout(spacing: 6) {
                        ForEach(Self.genreOptions, id: \.self) { g in
                            Button { withAnimation(DS.Motion.tap) { if genres.contains(g) { genres.remove(g) } else { genres.insert(g) } } } label: {
                                Chip(text: g.capitalized, color: DS.blue, filled: genres.contains(g))
                            }.buttonStyle(PressStyle())
                        }
                    }
                    Divider().overlay(DS.line)
                    Text("ЯЗЫК").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    FlowLayout(spacing: 6) {
                        ForEach(Self.languages, id: \.self) { l in
                            Button { withAnimation(DS.Motion.tap) { language = language == l ? nil : l } } label: {
                                Chip(text: l.capitalized, color: DS.green, filled: language == l)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    Divider().overlay(DS.line)
                    HStack {
                        Text("СФЕРА ЖИЗНИ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        Spacer()
                        Picker("Сфера", selection: $area) {
                            Text("Нет").tag(LifeArea?.none)
                            ForEach(lifeAreas) { Text($0.name).tag(LifeArea?.some($0)) }
                        }.labelsHidden().tint(DS.inkSoft)
                    }
                }.card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(book == nil ? "Новая книга" : "Книга")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save).fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let b = book ?? Book(title: title)
        b.title = title.trimmingCharacters(in: .whitespaces)
        b.author = author
        b.progress = progress
        b.rating = rating
        b.genres = Self.genreOptions.filter(genres.contains)
        b.language = language
        b.lifeArea = area
        b.finishedDate = progress == .finished ? (hasDate ? finished : (b.finishedDate ?? .now)) : nil
        if book == nil { modelContext.insert(b) }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    LibraryView()
        .modelContainer(PreviewData.container)
}

/// Плитка категории: с обложкой — фото на всю плитку, подпись и счётчики на стекле; без — градиент.
private struct CategoryTile: View {
    let category: Category
    let index: Int

    private var viewed: Int { category.resources.filter { $0.status.group == .complete }.count }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let data = category.coverData {
                CoverImage(data: data, height: 170)
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom))
            }
            VStack(alignment: .leading, spacing: 6) {
                if category.coverData == nil {
                    Image(systemName: "folder.fill").foregroundStyle(.white.opacity(0.9)).font(.title3)
                    Spacer(minLength: 0)
                }
                Text(category.name).font(.system(.headline, weight: .semibold)).foregroundStyle(.white).lineLimit(2)
                HStack(spacing: 6) {
                    Text("Всего: \(category.resources.count)")
                    Text("·")
                    Text("Просмотрено: \(viewed)").foregroundStyle(Color(red: 0.55, green: 0.85, blue: 0.6))
                }
                .font(.caption).foregroundStyle(.white.opacity(0.9))
            }
            .padding(DS.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 170, maxHeight: 170)
        .glowTile(Gamma.forName(category.name), tl: index % 2 == 0 ? 30 : 18, tr: index % 2 == 0 ? 18 : 30, br: 30, bl: 30)
        .clipShape(UnevenRoundedRectangle(cornerRadii: .init(topLeading: index % 2 == 0 ? 30 : 18, bottomLeading: 30, bottomTrailing: 30, topTrailing: index % 2 == 0 ? 18 : 30), style: .continuous))
    }
}
