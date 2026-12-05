import SwiftUI
import SwiftData

/// "Сферы жизни" (ТЗ §4.2, §6) — the life-balance wheel overview.
struct LifeAreasListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<LifeArea> { !$0.isArchived }, sort: \LifeArea.name)
    private var areas: [LifeArea]
    @State private var isPresentingNewArea = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(areas) { area in
                    NavigationLink(value: area) {
                        LifeAreaRow(area: area)
                    }
                }
                .onDelete(perform: deleteAreas)
            }
            .navigationTitle("Сферы жизни")
            .navigationDestination(for: LifeArea.self) { area in
                LifeAreaDetailView(area: area)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { isPresentingNewArea = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewArea) {
                NavigationStack {
                    LifeAreaEditView(area: nil)
                }
            }
        }
    }

    private func deleteAreas(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(areas[index])
        }
        try? modelContext.save()
    }
}

private struct LifeAreaRow: View {
    let area: LifeArea

    var body: some View {
        HStack {
            Gauge(value: Double(area.score), in: 0...10) {
                Text(area.name)
            } currentValueLabel: {
                Text("\(area.score)")
            }
            .gaugeStyle(.accessoryCircular)
            .frame(width: 44)

            VStack(alignment: .leading) {
                Text(area.name).font(.headline)
                if !area.goals.isEmpty {
                    Text("Цели: \(Int(area.progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct LifeAreaDetailView: View {
    @Bindable var area: LifeArea

    var body: some View {
        Form {
            Section("Оценка") {
                Stepper("Оценка сферы: \(area.score)/10", value: $area.score, in: 0...10)
            }
            if !area.goals.isEmpty {
                Section("Цели") {
                    ForEach(area.goals) { goal in
                        Text(goal.title)
                    }
                }
            }
            if !area.books.isEmpty {
                Section("Книги") {
                    ForEach(area.books) { book in
                        Text(book.title)
                    }
                }
            }
            if !area.ideas.isEmpty {
                Section("Проекты") {
                    ForEach(area.ideas) { idea in
                        Text(idea.title)
                    }
                }
            }
        }
        .navigationTitle(area.name)
    }
}

/// Add/edit form for a single life area.
struct LifeAreaEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private let existingArea: LifeArea?
    @State private var name: String
    @State private var score: Double

    init(area: LifeArea?) {
        self.existingArea = area
        _name = State(initialValue: area?.name ?? "")
        _score = State(initialValue: Double(area?.score ?? 5))
    }

    var body: some View {
        Form {
            TextField("Название сферы", text: $name)
            Stepper("Оценка: \(Int(score))/10", value: $score, in: 0...10)
        }
        .navigationTitle(existingArea == nil ? "Новая сфера" : "Сфера")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let area = existingArea ?? LifeArea(name: name)
        area.name = name
        area.score = Int(score)

        if existingArea == nil {
            modelContext.insert(area)
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    LifeAreasListView()
        .modelContainer(PreviewData.container)
}
