import SwiftUI
import SwiftData

/// "Библиотека" (ТЗ §3.6, §4.1, §6) — segmented between the resource
/// library (Категории → Ресурсы) and Книги.
struct LibraryView: View {
    private enum Segment: String, CaseIterable, Identifiable {
        case resources = "Ресурсы"
        case books = "Книги"
        var id: String { rawValue }
    }

    @State private var segment: Segment = .resources

    var body: some View {
        NavigationStack {
            VStack {
                Picker("Раздел", selection: $segment) {
                    ForEach(Segment.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                switch segment {
                case .resources: CategoriesListView()
                case .books: BooksListView()
                }
            }
            .navigationTitle("Библиотека")
        }
    }
}

private struct CategoriesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.name) private var categories: [Category]
    @State private var isPresentingNewCategory = false
    @State private var newCategoryName = ""

    var body: some View {
        List {
            ForEach(categories) { category in
                NavigationLink(value: category) {
                    VStack(alignment: .leading) {
                        Text(category.name).font(.headline)
                        Text(category.infoText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete(perform: deleteCategories)
        }
        .navigationDestination(for: Category.self) { category in
            ResourcesListView(category: category)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { isPresentingNewCategory = true }) {
                    Image(systemName: "plus")
                }
            }
        }
        .alert("Новая категория", isPresented: $isPresentingNewCategory) {
            TextField("Название", text: $newCategoryName)
            Button("Отмена", role: .cancel) { newCategoryName = "" }
            Button("Добавить", action: addCategory)
        }
    }

    private func addCategory() {
        guard !newCategoryName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        modelContext.insert(Category(name: newCategoryName))
        try? modelContext.save()
        newCategoryName = ""
    }

    private func deleteCategories(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(categories[index])
        }
        try? modelContext.save()
    }
}

private struct ResourcesListView: View {
    @Environment(\.modelContext) private var modelContext
    let category: Category
    @State private var isPresentingNewResource = false

    var body: some View {
        List {
            ForEach(category.resources) { resource in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(resource.title).font(.headline)
                        Spacer()
                        if resource.isFavorite {
                            Image(systemName: "heart.fill").foregroundStyle(.pink)
                        }
                    }
                    if !resource.author.isEmpty {
                        Text(resource.author).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(resource.status.title)
                        .font(.caption)
                        .foregroundStyle(resource.status.group.color)
                }
            }
            .onDelete(perform: deleteResources)
        }
        .navigationTitle(category.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { isPresentingNewResource = true }) {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingNewResource) {
            NavigationStack {
                ResourceEditView(category: category)
            }
        }
    }

    private func deleteResources(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(category.resources[index])
        }
        try? modelContext.save()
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

private struct BooksListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Book.title) private var books: [Book]
    @State private var isPresentingNewBook = false

    var body: some View {
        List {
            ForEach(books) { book in
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title).font(.headline)
                    if !book.author.isEmpty {
                        Text(book.author).font(.caption).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text(book.progress.title)
                            .font(.caption)
                            .foregroundStyle(book.progress.group.color)
                        if let rating = book.rating {
                            Text(String(repeating: "★", count: rating))
                                .font(.caption)
                        }
                    }
                }
            }
            .onDelete(perform: deleteBooks)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { isPresentingNewBook = true }) {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingNewBook) {
            NavigationStack {
                BookEditView()
            }
        }
    }

    private func deleteBooks(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(books[index])
        }
        try? modelContext.save()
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
