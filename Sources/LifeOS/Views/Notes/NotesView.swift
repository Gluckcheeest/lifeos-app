import SwiftUI
import SwiftData

private enum NoteSort: String, CaseIterable, Identifiable {
    case newest, oldest, title
    var id: String { rawValue }
    var title: String {
        switch self {
        case .newest: return "Сначала новые"
        case .oldest: return "Сначала старые"
        case .title: return "По названию"
        }
    }
}

/// «Заметки»: папки, закрепление, сортировка, поиск и корзина на 30 дней.
struct NotesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Note.createdAt, order: .reverse) private var allNotes: [Note]
    @AppStorage("noteFolders") private var folderStore = ""
    @AppStorage("noteSort") private var sortRaw = NoteSort.newest.rawValue
    @State private var category = ""
    @State private var search = ""
    @State private var editing: Note?
    @State private var newFolderName = ""
    @State private var askFolder = false
    @State private var showTrash = false

    private var sort: NoteSort { NoteSort(rawValue: sortRaw) ?? .newest }
    private var notes: [Note] { allNotes.filter { $0.trashedAt == nil } }
    private var trashed: [Note] { allNotes.filter { $0.trashedAt != nil } }
    private var folders: [String] { Note.categories + Note.customFolders(folderStore) }

    private var shown: [Note] {
        var list = category.isEmpty ? notes : notes.filter { $0.category == category }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(q) || $0.body.localizedCaseInsensitiveContains(q) }
        }
        switch sort {
        case .newest: return list
        case .oldest: return list.reversed()
        case .title: return list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
    }

    private var pinned: [Note] { shown.filter(\.isPinned) }
    private var rest: [Note] { shown.filter { !$0.isPinned } }

    private var months: [(key: String, items: [Note])] {
        let f = Date.FormatStyle.dateTime.locale(DS.ru).month(.wide).year()
        var order: [String] = []
        var map: [String: [Note]] = [:]
        for n in rest {
            let k = sort == .title ? "" : n.createdAt.formatted(f).prefix(1).uppercased() + n.createdAt.formatted(f).dropFirst()
            if map[k] == nil { order.append(k) }
            map[k, default: []].append(n)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Заметки", subtitle: "\(notes.count) записей") {
                    Menu {
                        ForEach(folders, id: \.self) { c in Button(c) { newNote(c) } }
                        Divider()
                        Button { newNote("") } label: { Label("Без папки", systemImage: "note.text") }
                    } label: {
                        Image(systemName: "plus").font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.ink)
                            .frame(width: 40, height: 40).background(.ultraThinMaterial, in: Circle())
                    }
                }
                AuroraHero(gamma: .ideas, caption: "Заметки", value: "\(notes.count)", subtitle: "\(notes.filter(\.isFavorite).count) в избранном", icon: "note.text")
                    .appear(0)

                HStack(spacing: DS.s8) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
                        TextField("Найти заметку", text: $search)
                    }
                    .padding(.horizontal, DS.s16).frame(height: 44)
                    .background(GlassSurface(radius: 22))
                    Menu {
                        Picker("Порядок", selection: $sortRaw) {
                            ForEach(NoteSort.allCases) { Text($0.title).tag($0.rawValue) }
                        }
                        Button { showTrash = true } label: { Label("Корзина (\(trashed.count))", systemImage: "trash") }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down").font(.system(size: 15, weight: .semibold)).foregroundStyle(DS.ink)
                            .frame(width: 44, height: 44).background(GlassSurface(radius: 22))
                    }
                }

                chips

                if shown.isEmpty { EmptyHint(systemImage: "note.text", text: search.isEmpty ? "Заметок пока нет." : "Ничего не нашлось.").card() }

                if !pinned.isEmpty {
                    Label("Закреплённые", systemImage: "pin.fill").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    ForEach(Array(pinned.enumerated()), id: \.element.id) { index, note in
                        Button { editing = note } label: { row(note, index) }.buttonStyle(PressStyle())
                    }
                }
                ForEach(months, id: \.key) { group in
                    if !group.key.isEmpty {
                        Text(group.key).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    }
                    ForEach(Array(group.items.enumerated()), id: \.element.id) { index, note in
                        Button { editing = note } label: { row(note, index) }.buttonStyle(PressStyle())
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $editing, onDismiss: removeBlank) { note in NavigationStack { NoteEditView(note: note, folders: folders) } }
        .navigationDestination(isPresented: $showTrash) { NotesTrashView().warmScreen() }
        .alert("Новая папка", isPresented: $askFolder) {
            TextField("Название", text: $newFolderName)
            Button("Создать") { addFolder() }
            Button("Отмена", role: .cancel) { newFolderName = "" }
        }
        .onAppear { purgeOld() }
    }

    private func purgeOld() {
        let limit = Calendar.current.date(byAdding: .day, value: -Note.trashDays, to: Date()) ?? Date()
        for n in trashed where (n.trashedAt ?? Date()) < limit { modelContext.delete(n) }
    }

    private func addFolder() {
        let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        newFolderName = ""
        guard !name.isEmpty, !folders.contains(name) else { return }
        folderStore += (folderStore.isEmpty ? "" : "\n") + name
        category = name
    }

    /// Пустые заметки (без названия и текста, либо с нетронутым шаблоном) не сохраняем.
    private func removeBlank() {
        for note in allNotes where note.title.trimmingCharacters(in: .whitespaces).isEmpty
            && (note.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || note.body == Note.gratitudeTemplate) {
            modelContext.delete(note)
        }
        try? modelContext.save()
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Все", value: "")
                ForEach(folders, id: \.self) { c in chip("\(c) \(notes.filter { $0.category == c }.count)", value: c) }
                Button { askFolder = true } label: {
                    AuroraChip(text: "+ Папка", active: false)
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private func chip(_ text: String, value: String) -> some View {
        Button { withAnimation(DS.Motion.tap) { category = value } } label: {
            AuroraChip(text: text, active: category == value)
        }
        .buttonStyle(PressStyle())
    }

    private func row(_ note: Note, _ index: Int) -> some View {
        AuroraRow(gamma: note.isFavorite ? .energy : .ideas, index: index) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(note.title.isEmpty ? "Без названия" : note.title).font(.system(.headline, weight: .semibold))
                    if !note.body.isEmpty { Text(note.body).font(.footnote).opacity(0.88).lineLimit(2) }
                    if !note.category.isEmpty { Text(note.category).font(.caption2).opacity(0.8) }
                }
                Spacer()
                Button {
                    withAnimation(DS.Motion.tap) { note.isFavorite.toggle() }; try? modelContext.save()
                } label: {
                    Image(systemName: note.isFavorite ? "star.fill" : "star").symbolEffect(.bounce, value: note.isFavorite)
                }
                .buttonStyle(.plain)
            }
        }
        .contextMenu {
            Button { withAnimation(DS.Motion.tap) { note.isPinned.toggle() } } label: {
                Label(note.isPinned ? "Открепить" : "Закрепить", systemImage: note.isPinned ? "pin.slash" : "pin")
            }
            Button(role: .destructive) { withAnimation(DS.Motion.tap) { note.trashedAt = Date() } } label: {
                Label("В корзину", systemImage: "trash")
            }
        }
    }

    private func newNote(_ cat: String) {
        let note = Note(title: "", body: cat == "Ежедневная благодарность" ? Note.gratitudeTemplate : "", category: cat)
        modelContext.insert(note)
        editing = note
    }
}

struct NoteEditView: View {
    @Bindable var note: Note
    var folders: [String] = Note.categories
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            TextField("Название", text: $note.title)
            Picker("Папка", selection: $note.category) {
                Text("Без папки").tag("")
                ForEach(folders, id: \.self) { Text($0).tag($0) }
            }
            Toggle("Избранное", isOn: $note.isFavorite)
            Toggle("Закрепить сверху", isOn: $note.isPinned)
            TextEditor(text: $note.body).frame(minHeight: 220)
            Button("В корзину", role: .destructive) {
                note.trashedAt = Date(); try? modelContext.save(); dismiss()
            }
        }
        .glassForm()
        .navigationTitle("Заметка")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { UINotificationFeedbackGenerator().notificationOccurred(.success); FlightCenter.shared.fire("Заметка сохранена", icon: "note.text"); try? modelContext.save(); dismiss() } } }
    }
}

/// Корзина заметок: вернуть или удалить навсегда.
struct NotesTrashView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Note.createdAt, order: .reverse) private var allNotes: [Note]
    private var trashed: [Note] { allNotes.filter { $0.trashedAt != nil }.sorted { ($0.trashedAt ?? .now) > ($1.trashedAt ?? .now) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Корзина", subtitle: "Хранится \(Note.trashDays) дней") {
                    if !trashed.isEmpty {
                        PillButton(title: "Очистить", systemImage: "trash") {
                            for n in trashed { modelContext.delete(n) }
                            try? modelContext.save()
                        }
                    }
                }
                if trashed.isEmpty {
                    EmptyHint(systemImage: "trash", text: "Корзина пуста.").card()
                }
                ForEach(trashed) { note in
                    HStack(spacing: DS.s12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title.isEmpty ? "Без названия" : note.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                            Text(left(note)).font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        Spacer()
                        Button { withAnimation(DS.Motion.tap) { note.trashedAt = nil } } label: {
                            Image(systemName: "arrow.uturn.backward").foregroundStyle(DS.onLime)
                                .frame(width: 40, height: 40).background(DS.lime, in: Circle())
                        }
                        .buttonStyle(PressStyle())
                        Button { modelContext.delete(note); try? modelContext.save() } label: {
                            Image(systemName: "xmark").foregroundStyle(DS.ink)
                                .frame(width: 40, height: 40).background(DS.surface, in: Circle())
                        }
                        .buttonStyle(PressStyle())
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
    }

    private func left(_ note: Note) -> String {
        let end = Calendar.current.date(byAdding: .day, value: Note.trashDays, to: note.trashedAt ?? .now) ?? .now
        let days = max(0, Calendar.current.dateComponents([.day], from: Date(), to: end).day ?? 0)
        return "Осталось \(days) дн."
    }
}
