import SwiftUI
import SwiftData

/// "Банк идей / Проекты" (ТЗ §3.3, §6) — grouped by status group, with the
/// Start/Pause/Finish quick actions from ТЗ §5.3.
struct IdeasBoardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Idea.dateAdded, order: .reverse) private var ideas: [Idea]
    @State private var isPresentingNewIdea = false

    private var grouped: [(StatusGroup, [Idea])] {
        StatusGroup.allCases.map { group in
            (group, ideas.filter { $0.status.group == group })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(grouped, id: \.0) { group, items in
                    if !items.isEmpty {
                        Section(group.title) {
                            ForEach(items) { idea in
                                NavigationLink(value: idea) {
                                    IdeaRow(idea: idea)
                                }
                            }
                            .onDelete { offsets in deleteIdeas(items, at: offsets) }
                        }
                    }
                }
            }
            .navigationTitle("Идеи")
            .navigationDestination(for: Idea.self) { idea in
                IdeaEditView(idea: idea)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { isPresentingNewIdea = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewIdea) {
                NavigationStack {
                    IdeaEditView(idea: nil)
                }
            }
        }
    }

    private func deleteIdeas(_ items: [Idea], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(items[index])
        }
        try? modelContext.save()
    }
}

private struct IdeaRow: View {
    @Bindable var idea: Idea

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if let priority = idea.priority {
                    Text(priority.emoji)
                }
                Text(idea.title).font(.headline)
            }

            if idea.impact != nil || idea.effort != nil {
                HStack(spacing: 12) {
                    if let impact = idea.impact {
                        Label(impact.title, systemImage: "bolt.fill")
                    }
                    if let effort = idea.effort {
                        Label(effort.title, systemImage: "hammer.fill")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if !idea.tasks.isEmpty {
                ProgressView(value: idea.progress)
            }

            HStack(spacing: 8) {
                if idea.status == .notStarted || idea.status == .onHold {
                    Button("Начать") { idea.start(); save() }
                        .font(.caption.weight(.semibold))
                }
                if idea.status == .inProgress {
                    Button("Пауза") { idea.pause(); save() }
                        .font(.caption.weight(.semibold))
                    Button("Завершить") { idea.finish(); save() }
                        .font(.caption.weight(.semibold))
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .padding(.vertical, 4)
    }

    private func save() {
        try? idea.modelContext?.save()
    }
}

#Preview {
    IdeasBoardView()
        .modelContainer(PreviewData.container)
}
