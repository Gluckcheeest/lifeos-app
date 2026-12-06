import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import QuickLook

/// "Файлы" (ТЗ §4.3) — personal file/folder hierarchy. Browsing starts at
/// the root (items with no parent) and drills into subfolders; adding a
/// real file goes through `UIDocumentPicker` so its security-scoped
/// bookmark can be resolved again later, per the ТЗ note on iCloud Drive
/// integration.
struct FilesView: View {
    @State private var documents = false
    var body: some View {
        Group {
            FileFolderView(folder: nil, documents: documents)
                .id(documents)
                .navigationDestination(for: FileItem.self) { folder in
                    FileFolderView(folder: folder, documents: documents)
                }
        }
        .safeAreaInset(edge: .top) {
            Picker("", selection: $documents) {
                Text("Файлы").tag(false)
                Text("Документы").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, DS.s16)
            .padding(.top, 4)
        }
    }
}

private struct FileFolderView: View {
    @Environment(\.modelContext) private var modelContext
    let folder: FileItem?
    var documents = false

    @Query private var allItems: [FileItem]
    @Query(sort: \Client.name) private var clients: [Client]
    @State private var isPresentingNewFolder = false
    @State private var newFolderName = ""
    @State private var isPresentingImporter = false
    @State private var isPresentingLink = false
    @State private var linkName = ""
    @State private var linkURL = ""
    @State private var renaming: FileItem?
    @State private var renameText = ""
    @State private var search = ""
    @State private var preview: URL?

    init(folder: FileItem?, documents: Bool = false) {
        self.folder = folder
        self.documents = documents
        _allItems = Query(sort: \FileItem.name)
    }

    private var items: [FileItem] {
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty { return allItems.filter { !$0.isFolder && $0.name.localizedCaseInsensitiveContains(q) } }
        let list = allItems.filter { $0.parent?.id == folder?.id && (!$0.isArchived) && ($0.isFolder || $0.isDocument == documents) }
        return list.filter { $0.isFolder } + list.filter { !$0.isFolder && $0.isFavorite } + list.filter { !$0.isFolder && !$0.isFavorite }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.s8) {
                AuroraHero(gamma: .trips, caption: folder?.name ?? (documents ? "Документы" : "Файлы"), value: "\(items.count)",
                           subtitle: items.isEmpty ? "пока пусто" : "элементов здесь", icon: documents ? "doc.text.fill" : "folder.fill")
                    .padding(.bottom, DS.s8)
                    .appear(0)
                if items.isEmpty {
                    EmptyHint(systemImage: "folder", text: "Здесь пусто. Нажми «+», чтобы создать папку или добавить файл.").card()
                }
                ForEach(items) { item in
                    Group {
                        if item.isFolder {
                            NavigationLink(value: item) { row(item, icon: "folder.fill", tint: DS.blue, chevron: true) }
                                .buttonStyle(PressStyle())
                        } else {
                            Button { open(item) } label: { row(item, icon: iconName(for: item), tint: DS.brown, chevron: false) }
                                .buttonStyle(PressStyle())
                        }
                    }
                    .appear(abs(item.name.hashValue) % 8)
                    .contextMenu {
                        Button("Переименовать", systemImage: "pencil") { renameText = item.name; renaming = item }
                        if !item.isFolder {
                            Menu("Клиент", systemImage: "person") {
                                Button("Нет") { item.client = nil; try? modelContext.save() }
                                ForEach(clients) { c in Button(c.name) { item.client = c; try? modelContext.save() } }
                            }
                            Button("В архив", systemImage: "archivebox") { item.isArchived = true; try? modelContext.save() }
                            Menu("Тег", systemImage: "tag") {
                                Button("Без тега") { item.tag = nil; try? modelContext.save() }
                                ForEach(["Договор", "Счёт", "Акт", "Бриф", "Другое"], id: \.self) { t in Button(t) { item.tag = t; try? modelContext.save() } }
                            }
                            Button(item.isFavorite ? "Убрать из избранного" : "В избранное", systemImage: "star") {
                                item.isFavorite.toggle(); try? modelContext.save()
                            }
                        }
                        Button("Удалить", systemImage: "trash", role: .destructive) {
                            modelContext.delete(item); try? modelContext.save()
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .navigationTitle(folder?.name ?? "Файлы")
        .searchable(text: $search, prompt: "Поиск по файлам")
        .quickLookPreview($preview)
        .alert("Переименовать", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Название", text: $renameText)
            Button("Отмена", role: .cancel) { renaming = nil }
            Button("Сохранить") {
                if !renameText.trimmingCharacters(in: .whitespaces).isEmpty { renaming?.name = renameText; renaming?.updatedAt = .now; try? modelContext.save() }
                renaming = nil
            }
        }
        .alert("Новая ссылка", isPresented: $isPresentingLink) {
            TextField("Название", text: $linkName)
            TextField("https://", text: $linkURL).keyboardType(.URL).textInputAutocapitalization(.never)
            Button("Отмена", role: .cancel) { linkName = ""; linkURL = "" }
            Button("Добавить", action: addLink)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Новая папка", systemImage: "folder.badge.plus") {
                        isPresentingNewFolder = true
                    }
                    Button("Добавить ссылку", systemImage: "link.badge.plus") { isPresentingLink = true }
                    Button("Импортировать файл", systemImage: "doc.badge.plus") {
                        isPresentingImporter = true
                    }
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .alert("Новая папка", isPresented: $isPresentingNewFolder) {
            TextField("Название", text: $newFolderName)
            Button("Отмена", role: .cancel) { newFolderName = "" }
            Button("Создать", action: addFolder)
        }
        .fileImporter(isPresented: $isPresentingImporter, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result {
                importFile(at: url)
            }
        }
    }

    @ViewBuilder
    private func row(_ item: FileItem, icon: String, tint: Color, chevron: Bool) -> some View {
        if chevron {
            AuroraRow(gamma: Gamma.forName(item.name), index: abs(item.name.hashValue) % 4) {
                HStack(spacing: DS.s12) {
                    Image(systemName: icon).font(.system(size: 18, weight: .semibold)).frame(width: 36, height: 36)
                        .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                    Text(item.name).font(.system(.body, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote).opacity(0.85)
                }
            }
        } else {
            AuroraRow(gamma: item.isFavorite ? .energy : (item.isDocument ? .ideas : .goals), index: abs(item.name.hashValue) % 4) {
                HStack(spacing: DS.s12) {
                    Image(systemName: icon).frame(width: 36, height: 36)
                        .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                    Text(item.name).font(.system(.body, weight: .medium)).lineLimit(1)
                    Spacer()
                    if let tag = item.tag, !tag.isEmpty { Chip(text: tag, color: .white, onGlow: true) }
                    if item.isFavorite { Image(systemName: "star.fill") }
                }
            }
        }
    }

    private func addLink() {
        let url = linkURL.trimmingCharacters(in: .whitespaces)
        guard !url.isEmpty else { return }
        let name = linkName.trimmingCharacters(in: .whitespaces)
        let item = FileItem(name: name.isEmpty ? url : name, urlString: url.hasPrefix("http") ? url : "https://" + url, parent: folder)
        item.isDocument = documents
        modelContext.insert(item)
        try? modelContext.save()
        linkName = ""; linkURL = ""
    }

    private func open(_ item: FileItem) {
        if let url = item.url {
            UIApplication.shared.open(url)
        } else if let data = item.bookmarkData {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale) {
                _ = url.startAccessingSecurityScopedResource()
                preview = url
            }
        }
    }

    private func addFolder() {
        guard !newFolderName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        modelContext.insert(FileItem(name: newFolderName, parent: folder))
        try? modelContext.save()
        newFolderName = ""
    }

    private func importFile(at url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        let item = FileItem(name: url.lastPathComponent, parent: folder)
        item.isDocument = documents
        item.bookmarkData = try? url.bookmarkData()
        modelContext.insert(item)
        try? modelContext.save()
    }

    private func deleteItems(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(items[index])
        }
        try? modelContext.save()
    }

    private func iconName(for item: FileItem) -> String {
        item.url != nil ? "link" : "doc"
    }
}

#Preview {
    FilesView()
        .modelContainer(PreviewData.container)
}
