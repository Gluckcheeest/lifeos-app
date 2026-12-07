import SwiftUI
import SwiftData

/// «Заметки»: категории, избранное, группировка по месяцам.
struct NotesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Note.createdAt, order: .reverse) private var notes: [Note]
    @State private var category = ""
    @State private var editing: Note?

    private var shown: [Note] { category.isEmpty ? notes : notes.filter { $0.category == category } }

    private var months: [(key: String, items: [Note])] {
        let f = Date.FormatStyle.dateTime.locale(DS.ru).month(.wide).year()
        var order: [String] = []
        var map: [String: [Note]] = [:]
        for n in shown {
            let k = n.createdAt.formatted(f).capitalized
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
                        ForEach(Note.categories, id: \.self) { c in Button(c) { newNote(c) } }
                    } label: {
                        Image(systemName: "plus").font(.system(size: 16, weight: .semibold)).foregroundStyle(DS.ink)
                            .frame(width: 40, height: 40).background(.ultraThinMaterial, in: Circle())
                    }
                }
                AuroraHero(gamma: .ideas, caption: "Заметки", value: "\(notes.count)", subtitle: "\(notes.filter(\.isFavorite).count) в избранном", icon: "note.text")
                    .appear(0)
                chips
                if shown.isEmpty { EmptyHint(systemImage: "note.text", text: "Заметок пока нет.").card() }
                ForEach(months, id: \.key) { group in
                    Text(group.key).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    ForEach(Array(group.items.enumerated()), id: \.element.id) { index, note in
                        Button { editing = note } label: { row(note, index) }.buttonStyle(PressStyle())
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing, onDismiss: removeBlank) { note in NavigationStack { NoteEditView(note: note) } }
    }

    /// Пустые заметки (без названия и текста, либо с нетронутым шаблоном) не сохраняем.
    private func removeBlank() {
        for note in notes where note.title.trimmingCharacters(in: .whitespaces).isEmpty
            && (note.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || note.body == Note.gratitudeTemplate) {
            modelContext.delete(note)
        }
        try? modelContext.save()
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Все", value: "")
                ForEach(Note.categories, id: \.self) { c in chip("\(c) \(notes.filter { $0.category == c }.count)", value: c) }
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
    }

    private func newNote(_ cat: String) {
        let note = Note(title: "", body: cat == "Ежедневная благодарность" ? Note.gratitudeTemplate : "", category: cat)
        modelContext.insert(note)
        editing = note
    }
}

struct NoteEditView: View {
    @Bindable var note: Note
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            TextField("Название", text: $note.title)
            Picker("Категория", selection: $note.category) {
                Text("Без категории").tag("")
                ForEach(Note.categories, id: \.self) { Text($0).tag($0) }
            }
            Toggle("Избранное", isOn: $note.isFavorite)
            TextEditor(text: $note.body).frame(minHeight: 220)
            Button("Удалить", role: .destructive) { modelContext.delete(note); try? modelContext.save(); dismiss() }
        }
        .glassForm()
        .navigationTitle("Заметка")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { UINotificationFeedbackGenerator().notificationOccurred(.success); FlightCenter.shared.fire("Заметка сохранена", icon: "note.text"); try? modelContext.save(); dismiss() } } }
    }
}
