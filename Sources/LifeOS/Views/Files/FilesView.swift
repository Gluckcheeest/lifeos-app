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
        Group {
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
        ScrollView {
            VStack(spacing: DS.s8) {
                if items.isEmpty {
                    EmptyHint(systemImage: "folder", text: "Здесь пусто. Нажми «+», чтобы создать папку или добавить файл.").card()
                }
                ForEach(items) { item in
                    Group {
                        if item.isFolder {
                            NavigationLink(value: item) { row(item, icon: "folder.fill", tint: DS.blue, chevron: true) }
                                .buttonStyle(PressStyle())
                        } else {
                            row(item, icon: iconName(for: item), tint: DS.brown, chevron: false)
                        }
                    }
                    .contextMenu {
                        if !item.isFolder {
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

    private func row(_ item: FileItem, icon: String, tint: Color, chevron: Bool) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: icon).foregroundStyle(tint).frame(width: 36, height: 36)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
            Text(item.name).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink).lineLimit(1)
            Spacer()
            if item.isFavorite { Image(systemName: "star.fill").foregroundStyle(DS.yellow) }
            if chevron { Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft) }
        }
        .card(padding: 12)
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
