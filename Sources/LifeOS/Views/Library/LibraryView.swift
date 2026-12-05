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
                Picker("Раздел", selection: $segment) {
                    ForEach(Segment.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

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
            ForEach(categories) { category in
                NavigationLink(value: category) {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Image(systemName: "folder.fill").foregroundStyle(DS.blue).font(.title3)
                        Text(category.name).font(.system(.headline, design: .serif)).foregroundStyle(DS.ink)
                        Text(category.infoText).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
                    .card()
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

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(alignment: .firstTextBaseline) {
                Text(resource.title).font(.system(.headline, design: .serif)).foregroundStyle(DS.ink)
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
        .contextMenu {
            Button("Удалить", systemImage: "trash", role: .destructive) {
                modelContext.delete(resource); try? modelContext.save()
            }
        }
    }
}

private struct BooksSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Book.title) private var books: [Book]

    var body: some View {
        if books.isEmpty {
            EmptyHint(systemImage: "books.vertical", text: "Добавь книги, которые хочешь прочесть или уже читаешь.").card()
        }
        ForEach(books) { book in
            VStack(alignment: .leading, spacing: DS.s8) {
                Text(book.title).font(.system(.headline, design: .serif)).foregroundStyle(DS.ink)
                if !book.author.isEmpty { Text(book.author).font(.footnote).foregroundStyle(DS.inkSoft) }
                FlowLayout(spacing: 6) {
                    ForEach(BookProgress.allCases) { p in
                        Button {
                            withAnimation(DS.Motion.tap) { book.progress = p }
                            try? modelContext.save()
                        } label: {
                            Chip(text: p.title, color: p.group.tint, filled: book.progress == p)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                if let rating = book.rating { Text(String(repeating: "★", count: rating)).foregroundStyle(DS.yellow) }
            }
            .card()
            .contextMenu {
                Button("Удалить", systemImage: "trash", role: .destructive) {
                    modelContext.delete(book); try? modelContext.save()
                }
            }
        }
    }
}

private struct ResourceEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let category: Category

    @State private var title = ""
    @State private var author = ""
    @State private var status: ResourceStatus = .toWatch
    @State private var rating: Int?
    @State private var isFavorite = false

    var body: some View {
        Form {
            TextField("Название", text: $title)
            TextField("Автор / канал", text: $author)
            Picker("Статус", selection: $status) {
                ForEach(ResourceStatus.allCases) { Text($0.title).tag($0) }
            }
            Picker("Оценка", selection: $rating) {
                Text("Нет").tag(Int?.none)
                ForEach(1...5, id: \.self) { Text(String(repeating: "★", count: $0)).tag(Int?.some($0)) }
            }
            Toggle("Любимое", isOn: $isFavorite)
        }
        .navigationTitle("Новый ресурс")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let resource = Resource(title: title, author: author, status: status, rating: rating, isFavorite: isFavorite, category: category)
        modelContext.insert(resource)
        try? modelContext.save()
        dismiss()
    }
}

private struct BookEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var author = ""
    @State private var progress: BookProgress = .wishlist
    @State private var rating: Int?

    var body: some View {
        Form {
            TextField("Название", text: $title)
            TextField("Автор", text: $author)
            Picker("Прогресс", selection: $progress) {
                ForEach(BookProgress.allCases) { Text($0.title).tag($0) }
            }
            Picker("Оценка", selection: $rating) {
                Text("Нет").tag(Int?.none)
                ForEach(1...5, id: \.self) { Text(String(repeating: "★", count: $0)).tag(Int?.some($0)) }
            }
        }
        .navigationTitle("Новая книга")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let book = Book(title: title, author: author, progress: progress, rating: rating)
        modelContext.insert(book)
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    LibraryView()
        .modelContainer(PreviewData.container)
}
