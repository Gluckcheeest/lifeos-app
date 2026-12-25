import SwiftUI
import SwiftData

/// Матрица Эйзенхауэра: открытые задачи по срочности (срок ≤ 2 дней) и важности (приоритет средний и выше).
struct EisenhowerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.date) private var all: [TaskItem]
    @State private var tick = 0

    private enum Quadrant: Int, CaseIterable, Identifiable {
        case doNow, plan, delegate, drop
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .doNow: return "Сделать сейчас"
            case .plan: return "Запланировать"
            case .delegate: return "Быстро или передать"
            case .drop: return "Отложить"
            }
        }
        var subtitle: String {
            switch self {
            case .doNow: return "Срочно и важно"
            case .plan: return "Важно, не срочно"
            case .delegate: return "Срочно, не важно"
            case .drop: return "Не срочно, не важно"
            }
        }
        var icon: String {
            switch self {
            case .doNow: return "flame.fill"
            case .plan: return "calendar.badge.clock"
            case .delegate: return "bolt.fill"
            case .drop: return "tray.fill"
            }
        }
        var tint: Color {
            switch self {
            case .doNow: return DS.red
            case .plan: return DS.green
            case .delegate: return DS.yellow
            case .drop: return DS.gray
            }
        }
        var important: Bool { self == .doNow || self == .plan }
        var urgent: Bool { self == .doNow || self == .delegate }
    }

    private var open: [TaskItem] { all.filter { $0.parentTask == nil && $0.status.group != .complete } }

    private func isUrgent(_ t: TaskItem) -> Bool {
        guard let d = t.date else { return false }
        let limit = Calendar.current.date(byAdding: .day, value: 2, to: Calendar.current.startOfDay(for: .now)) ?? .now
        return d < limit
    }

    private func isImportant(_ t: TaskItem) -> Bool { t.priority >= 2 }

    private func quadrant(_ t: TaskItem) -> Quadrant {
        switch (isImportant(t), isUrgent(t)) {
        case (true, true): return .doNow
        case (true, false): return .plan
        case (false, true): return .delegate
        case (false, false): return .drop
        }
    }

    private func items(_ q: Quadrant) -> [TaskItem] {
        open.filter { quadrant($0) == q }.sorted {
            if $0.priority != $1.priority { return $0.priority > $1.priority }
            return ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Матрица", subtitle: "Срочное и важное — на одном экране")

                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s8), GridItem(.flexible(), spacing: DS.s8)], spacing: DS.s8) {
                    ForEach(Quadrant.allCases) { q in
                        VStack(alignment: .leading, spacing: 4) {
                            Image(systemName: q.icon).foregroundStyle(q.tint)
                            Text("\(items(q).count)").font(DS.number(30)).foregroundStyle(DS.ink)
                            Text(q.title).font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(1)
                            Text(q.subtitle).font(.caption2).foregroundStyle(DS.inkSoft).lineLimit(1)
                        }
                        .padding(DS.s12)
                        .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
                        .background(q.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                    }
                }

                ForEach(Quadrant.allCases) { q in
                    section(q)
                }

                Text("Срочно — срок сегодня, завтра или просрочен. Важно — приоритет «Средний» и выше. Нажми и удерживай задачу, чтобы переместить её.")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .navigationDestination(for: TaskItem.self) { TaskEditView(task: $0) }
    }

    private func section(_ q: Quadrant) -> some View {
        let list = items(q)
        return VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: DS.s8) {
                Image(systemName: q.icon).foregroundStyle(q.tint)
                Text(q.title).font(DS.title(18))
                Spacer()
                Text("\(list.count)").font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft)
            }
            if list.isEmpty {
                Text("Пусто").font(.footnote).foregroundStyle(DS.inkSoft)
            } else {
                VStack(spacing: 0) {
                    ForEach(list.prefix(8)) { task in
                        TaskLine(task: task) { tick += 1 }
                            .contextMenu { moveMenu(task) }
                        if task.id != list.prefix(8).last?.id { Divider().overlay(DS.line) }
                    }
                    if list.count > 8 {
                        Text("и ещё \(list.count - 8)").font(.footnote).foregroundStyle(DS.inkSoft).padding(.vertical, 8)
                    }
                }
            }
        }
        .card()
    }

    @ViewBuilder
    private func moveMenu(_ task: TaskItem) -> some View {
        ForEach(Quadrant.allCases) { q in
            Button { move(task, to: q) } label: { Label(q.title, systemImage: q.icon) }
        }
    }

    private func move(_ task: TaskItem, to q: Quadrant) {
        let cal = Calendar.current
        if q.important { if task.priority < 2 { task.priority = 3 } } else { task.priority = min(task.priority, 1) }
        if q.urgent {
            if !isUrgent(task) { task.date = cal.startOfDay(for: .now); task.hasTime = false }
        } else if isUrgent(task) {
            task.date = cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: .now))
        }
        task.log("Матрица: \(q.title)")
        try? modelContext.save()
        NotificationManager.shared.scheduleTask(task)
    }
}
