import Foundation
import SwiftData

/// "Файлы" (ТЗ §4.3) — personal file/folder hierarchy. `fileURLString`
/// points at a security-scoped bookmark resolved via `UIDocumentPicker`
/// (ТЗ: "интеграция с UIDocumentPicker"); `urlString` is for a plain web link
/// instead of an on-device file. Folders are plain `FileItem`s with no
/// `fileURLString`/`urlString` of their own and only `children`.
@Model
final class FileItem {
    var id: UUID
    var name: String
    var tag: String?
    var urlString: String?
    var bookmarkData: Data?
    var isFavorite: Bool
    var createdAt: Date
    var updatedAt: Date

    var idea: Idea?
    var client: Client?
    var isDocument: Bool = false
    var isArchived: Bool = false

    var parent: FileItem?
    @Relationship(deleteRule: .cascade, inverse: \FileItem.parent)
    var children: [FileItem] = []

    init(
        name: String,
        tag: String? = nil,
        urlString: String? = nil,
        isFavorite: Bool = false,
        parent: FileItem? = nil,
        idea: Idea? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.tag = tag
        self.urlString = urlString
        self.isFavorite = isFavorite
        self.createdAt = .now
        self.updatedAt = .now
        self.parent = parent
        self.idea = idea
    }

    var isFolder: Bool {
        urlString == nil && bookmarkData == nil
    }

    var url: URL? {
        urlString.flatMap(URL.init(string:))
    }
}
