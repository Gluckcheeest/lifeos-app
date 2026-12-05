import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// "Файлы" (ТЗ §4.3) — personal file/folder hierarchy. Browsing starts at
/// the root (items with no parent) and drills into subfolders; adding a
/// real file goes through `UIDocumentPicker` so its security-scoped
/// bookmark can be resolved again later, per the ТЗ note on iCloud Drive
/// integration.
struct FilesView: View {
    var body: some View {
        NavigationStack {
            FileFolderView(folder: nil)
                .navigationDestination(for: FileItem.self) { folder in
                    FileFolderView(folder: folder)
                }
        }
    }
}

private struct FileFolderView: View {
    @Environment(\.modelContext) private var modelContext
    let folder: FileItem?

    @Query private var allItems: [FileItem]
    @State private var isPresentingNewFolder = false
    @State private var newFolderName = ""
    @State private var isPresentingImporter = false

    init(folder: FileItem?) {
        self.folder = folder
        _allItems = Query(sort: \FileItem.name)
    }

    private var items: [FileItem] {
        allItems.filter { $0.parent?.id == folder?.id }
    }

    var body: some View {
        List {
            ForEach(items) { item in
                if item.isFolder {
                    NavigationLink(value: item) {
                        Label(item.name, systemImage: "folder")
                    }
                } else {
                    HStack {
                        Label(item.name, systemImage: iconName(for: item))
                        Spacer()
                        if item.isFavorite {
                            Image(systemName: "star.fill").foregroundStyle(.yellow)
                        }
                    }
                }
            }
            .onDelete(perform: deleteItems)
        }
        .navigationTitle(folder?.name ?? "Файлы")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Новая папка", systemImage: "folder.badge.plus") {
                        isPresentingNewFolder = true
                    }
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
