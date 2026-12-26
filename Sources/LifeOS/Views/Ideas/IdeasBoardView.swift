import SwiftUI
import SwiftData

/// «Банк идей / Проекты»: борд по статусам, быстрые действия Начать/Пауза/Завершить.
struct IdeasBoardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Idea.dateAdded, order: .reverse) private var ideas: [Idea]
    @State private var isPresentingNewIdea = false
    @State private var query = ""
    @State private var tick = 0

    private var filtered: [Idea] {
        query.isEmpty ? ideas : ideas.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private var grouped: [(StatusGroup, [Idea])] {
        StatusGroup.allCases.map { group in (group, filtered.filter { $0.status.group == group }) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Идеи", subtitle: "Банк идей и проекты") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewIdea = true }
                }

                HStack(spacing: DS.s8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
                    TextField("Поиск по идеям", text: $query)
                }
                .padding(.horizontal, DS.s16).padding(.vertical, 12)
                .background(DS.surfaceHigh, in: Capsule())

                AuroraHero(gamma: .ideas, caption: "Банк идей", value: "\(ideas.count)", subtitle: "мыслей и проектов", icon: "lightbulb.fill")
                    .appear(0)

                if ideas.isEmpty {
                    EmptyHint(systemImage: "lightbulb", text: "Банк идей пуст. Запиши первую мысль — потом превратишь её в проект.").card()
                }

                ForEach(grouped, id: \.0) { group, items in
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: DS.s12) {
                            HStack(spacing: 8) {
                                Circle().fill(group.tint).frame(width: 9, height: 9)
                                twoTone(group.title).font(DS.title(20))
                                Text("\(items.count)").font(.footnote).foregroundStyle(DS.inkSoft)
                            }
                            .padding(.horizontal, 4)
                            ForEach(items) { idea in
                                IdeaCard(idea: idea) { tick += 1 }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Idea.self) { IdeaEditView(idea: $0) }
        .sheet(isPresented: $isPresentingNewIdea) {
            NavigationStack { IdeaEditView(idea: nil) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tick)
    }
}

private struct IdeaCard: View {
    @Bindable var idea: Idea
    var onAction: () -> Void
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            NavigationLink(value: idea) {
                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack(alignment: .firstTextBaseline) {
                        if let priority = idea.priority {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(priority == .high ? DS.red : (priority == .medium ? DS.yellow : DS.green))
                        }
                        Text(idea.title)
                            .font(.system(.headline, weight: .semibold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    FlowLayout(spacing: 6) {
                        if let impact = idea.impact { Chip(text: "Эффект: \(impact.title)", color: .white, onGlow: true) }
                        if let effort = idea.effort { Chip(text: "Усилия: \(effort.title)", color: .white, onGlow: true) }
                        ForEach(idea.categories.prefix(2), id: \.self) { Chip(text: $0, color: .white, onGlow: true) }
                    }
                    if !idea.tasks.isEmpty {
                        HStack(spacing: 8) {
                            ProgressView(value: idea.progress).tint(.white)
                            Text("\(Int(idea.progress * 100))%").font(DS.number(12)).foregroundStyle(.white.opacity(0.85))
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                if idea.status == .notStarted || idea.status == .onHold {
                    PillButton(title: "Начать", systemImage: "play.fill") { run { idea.start() } }
                }
                if idea.status == .inProgress {
                    PillButton(title: "Пауза", systemImage: "pause.fill") { run { idea.pause() } }
                    PillButton(title: "Завершить", systemImage: "checkmark", prominent: true) { run { idea.finish() } }
                }
                Spacer()
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.ideas, tl: 36, tr: 26, br: 26, bl: 26)
        .contextMenu {
            Button("Удалить", systemImage: "trash", role: .destructive) {
                modelContext.delete(idea); try? modelContext.save()
            }
        }
    }

    private func run(_ action: () -> Void) {
        withAnimation(DS.Motion.move) { action() }
        try? modelContext.save()
        onAction()
    }
}

#Preview {
    NavigationStack { IdeasBoardView() }
        .modelContainer(PreviewData.container)
}
