import SwiftUI
import SwiftData

/// «Кино»: фильмы и сериалы к просмотру, с датами выхода и оценками.
struct WatchlistView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WatchItem.createdAt, order: .reverse) private var items: [WatchItem]
    @State private var filter = "planned"
    @State private var newTitle = ""
    @State private var newKind = "movie"
    @State private var editing: WatchItem?
    @FocusState private var focused: Bool

    private var shown: [WatchItem] {
        items.filter { $0.status == filter }.sorted {
            ($0.daysToRelease ?? Int.max) < ($1.daysToRelease ?? Int.max)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Кино", subtitle: "\(items.filter { $0.status == "done" }.count) просмотрено") { EmptyView() }
                if let soon = items.filter({ $0.status != "done" && $0.daysToRelease != nil }).min(by: { ($0.daysToRelease ?? 0) < ($1.daysToRelease ?? 0) }), let d = soon.daysToRelease {
                    AuroraHero(gamma: .tasks, caption: "Скоро выйдет", value: "\(d) \(PetStore.plural(d, "день", "дня", "дней"))", subtitle: soon.title, icon: soon.isSeries ? "tv" : "film")
                        .appear(0)
                }
                addBar
                AuroraSegmented(selection: $filter, items: WatchItem.statuses.map { ($0.0, $0.1) })
                if shown.isEmpty {
                    EmptyHint(systemImage: "film", text: filter == "done" ? "Здесь появится то, что ты уже посмотрел." : "Добавь фильм или сериал в поле выше.").card()
                }
                ForEach(shown) { row($0) }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { WatchForm(item: $0) }
    }

    private var addBar: some View {
        HStack(spacing: DS.s8) {
            Button { newKind = newKind == "movie" ? "series" : "movie" } label: {
                Image(systemName: newKind == "movie" ? "film" : "tv")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.ink)
                    .frame(width: 44, height: 44)
                    .background(DS.surfaceHigh, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(newKind == "movie" ? "Фильм" : "Сериал")
            TextField(newKind == "movie" ? "Фильм" : "Сериал", text: $newTitle)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(add)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(DS.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(DS.line, lineWidth: 0.8))
        }
    }

    private func add() {
        let clean = newTitle.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        modelContext.insert(WatchItem(title: clean, kind: newKind))
        try? modelContext.save()
        newTitle = ""
        filter = "planned"
    }

    private func row(_ item: WatchItem) -> some View {
        HStack(spacing: 14) {
            Image(systemName: item.isSeries ? "tv" : "film")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(DS.accent)
                .frame(width: 44, height: 44)
                .background(DS.surfaceHigh, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.headline).foregroundStyle(DS.ink).lineLimit(2)
                if let d = item.daysToRelease {
                    Text("выходит через \(d) \(PetStore.plural(d, "день", "дня", "дней"))").font(.footnote).foregroundStyle(DS.accent)
                } else if item.rating > 0 {
                    HStack(spacing: 2) {
                        ForEach(1...5, id: \.self) { i in
                            Image(systemName: i <= item.rating ? "star.fill" : "star").font(.system(size: 11)).foregroundStyle(i <= item.rating ? DS.yellow : DS.inkSoft)
                        }
                    }
                } else if !item.note.isEmpty {
                    Text(item.note).font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if item.status != "done" {
                Button {
                    withAnimation(DS.Motion.tap) {
                        item.status = item.status == "planned" ? "watching" : "done"
                        try? modelContext.save()
                    }
                } label: {
                    Text(item.status == "planned" ? "Смотрю" : "Готово")
                        .font(.system(.footnote, weight: .semibold))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(DS.surfaceHigh, in: Capsule())
                        .foregroundStyle(DS.ink)
                }
                .buttonStyle(PressStyle())
            }
        }
        .card(padding: 14)
        .contentShape(Rectangle())
        .onTapGesture { editing = item }
        .contextMenu {
            Button("Изменить", systemImage: "pencil") { editing = item }
            Button("Удалить", systemImage: "trash", role: .destructive) {
                modelContext.delete(item)
                try? modelContext.save()
            }
        }
    }
}

struct WatchForm: View {
    let item: WatchItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var title = ""
    @State private var kind = "movie"
    @State private var status = "planned"
    @State private var hasRelease = false
    @State private var release = Date.now
    @State private var rating = 0
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название", text: $title)
                    Picker("Тип", selection: $kind) {
                        Text("Фильм").tag("movie")
                        Text("Сериал").tag("series")
                    }
                    .pickerStyle(.segmented)
                    Picker("Статус", selection: $status) {
                        ForEach(WatchItem.statuses, id: \.0) { Text($0.1).tag($0.0) }
                    }
                }
                Section {
                    Toggle("Дата выхода", isOn: $hasRelease.animation())
                    if hasRelease { DatePicker("Выходит", selection: $release, displayedComponents: .date) }
                }
                Section("Оценка") {
                    HStack(spacing: 10) {
                        ForEach(1...5, id: \.self) { i in
                            Button { rating = rating == i ? 0 : i } label: {
                                Image(systemName: i <= rating ? "star.fill" : "star").font(.title3).foregroundStyle(i <= rating ? DS.yellow : DS.inkSoft)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    TextField("Заметка", text: $note, axis: .vertical).lineLimit(1...4)
                }
            }
            .glassForm()
            .navigationTitle("Изменить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                title = item.title; kind = item.kind; status = item.status
                hasRelease = item.releaseDate != nil; release = item.releaseDate ?? .now
                rating = item.rating; note = item.note
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        item.title = title.trimmingCharacters(in: .whitespaces)
        item.kind = kind
        item.status = status
        item.releaseDate = hasRelease ? release : nil
        item.rating = rating
        item.note = note
        try? modelContext.save()
        dismiss()
    }
}
