import SwiftUI
import SwiftData

/// Задачи дня в выбранном формате: список, части дня, таймлайн, чат.
struct TodayTasksList: View {
    let open: [TaskItem]
    let done: [TaskItem]
    let format: DayFormat
    var onToggle: () -> Void = {}

    private var all: [TaskItem] { open + done }

    var body: some View {
        switch format {
        case .list: plain(all)
        case .parts: parts
        case .timeline: timeline
        case .chat: chat
        }
    }

    private func plain(_ tasks: [TaskItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(tasks) { task in
                TaskLine(task: task, onToggle: onToggle)
                if task.id != tasks.last?.id { Divider().overlay(DS.line) }
            }
        }
        .padding(.horizontal, DS.s16)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
    }

    // MARK: Части дня

    private func part(of task: TaskItem) -> Int {
        guard task.hasTime, let d = task.date else { return 3 }
        let h = Calendar.current.component(.hour, from: d)
        if h < 12 { return 0 }
        if h < 18 { return 1 }
        return 2
    }

    private var parts: some View {
        let titles = ["Утро", "День", "Вечер", "Без времени"]
        let icons = ["sunrise.fill", "sun.max.fill", "moon.stars.fill", "tray"]
        return VStack(alignment: .leading, spacing: DS.s12) {
            ForEach(0..<4, id: \.self) { index in
                let tasks = all.filter { part(of: $0) == index }
                if !tasks.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: icons[index]).font(.footnote).foregroundStyle(DS.accent)
                        Text(titles[index]).font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    }
                    .padding(.horizontal, 4)
                    plain(tasks)
                }
            }
        }
    }

    // MARK: Таймлайн

    private var timeline: some View {
        let timed = all.filter { $0.hasTime && $0.date != nil }.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
        let untimed = all.filter { !($0.hasTime && $0.date != nil) }
        return VStack(alignment: .leading, spacing: DS.s12) {
            if !timed.isEmpty {
                VStack(spacing: 0) {
                    ForEach(timed) { task in
                        HStack(alignment: .top, spacing: 12) {
                            Text(task.date?.formatted(date: .omitted, time: .shortened) ?? "")
                                .font(.system(.footnote, weight: .semibold).monospacedDigit())
                                .foregroundStyle(DS.accent)
                                .frame(width: 48, alignment: .trailing)
                                .padding(.top, 14)
                            Rectangle().fill(DS.line).frame(width: 1.5)
                            TaskLine(task: task, onToggle: onToggle)
                        }
                    }
                }
                .padding(.horizontal, DS.s12)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
            }
            if !untimed.isEmpty {
                Text("В течение дня").font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft).padding(.horizontal, 4)
                plain(untimed)
            }
        }
    }

    // MARK: Чат

    private var chat: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ForEach(all) { task in
                ChatBubble(task: task, onToggle: onToggle)
            }
        }
    }
}

private struct ChatBubble: View {
    @Bindable var task: TaskItem
    var onToggle: () -> Void
    @Environment(\.modelContext) private var modelContext

    private var isDone: Bool { task.status.group == .complete }

    var body: some View {
        HStack(spacing: 10) {
            if task.hasTime, let d = task.date {
                Text(d.formatted(date: .omitted, time: .shortened))
                    .font(.caption2.monospacedDigit()).foregroundStyle(DS.inkSoft)
            }
            Spacer(minLength: 24)
            Button {
                withAnimation(DS.Motion.tap) { task.toggleDone(in: modelContext) }
                onToggle()
            } label: {
                HStack(spacing: 8) {
                    Text(task.title)
                        .font(.system(.body, weight: .medium))
                        .strikethrough(isDone, color: DS.onLime.opacity(0.6))
                        .multilineTextAlignment(.leading)
                    Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                        .contentTransition(.symbolEffect(.replace))
                }
                .foregroundStyle(isDone ? DS.inkSoft : DS.onLime)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(isDone ? DS.surface : DS.lime, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PressStyle())
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

// MARK: - Карточки жизни на главной

struct LifeCards: View {
    @AppStorage("topics") private var topicsRaw = HomeTopic.defaultSet
    @Query private var birthdays: [Birthday]
    @Query private var lastItems: [LastTimeItem]
    @Query(sort: \WaterEntry.date, order: .reverse) private var water: [WaterEntry]
    @AppStorage("waterGoal") private var waterGoal = 2000

    private var topics: Set<HomeTopic> { HomeTopic.set(from: topicsRaw) }
    private var nextBirthday: Birthday? { birthdays.min { $0.daysLeft < $1.daysLeft } }
    private var dueCount: Int { lastItems.filter(\.isDue).count }
    private var waterToday: Int {
        Int(water.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.effective }.rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            if topics.contains(.weather) { WeatherCard() }

            let tiles = tileList
            if !tiles.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(tiles, id: \.id) { tile in tile.view }
                }
            }
        }
    }

    private struct Tile {
        let id: String
        let view: AnyView
    }

    private var tileList: [Tile] {
        var result: [Tile] = []
        if topics.contains(.water) {
            result.append(Tile(id: "water", view: AnyView(
                NavigationLink { WaterView() } label: {
                    tile(icon: "drop.fill", tint: DS.blue, title: "Вода", value: "\(waterToday) мл", note: "из \(waterGoal)", progress: Double(waterToday) / Double(max(1, waterGoal)))
                }.buttonStyle(PressStyle())
            )))
        }
        if topics.contains(.steps) {
            result.append(Tile(id: "steps", view: AnyView(
                NavigationLink { StepsView() } label: {
                    tile(icon: "figure.walk", tint: DS.green, title: "Шаги", value: "Открыть", note: "цель и неделя", progress: nil)
                }.buttonStyle(PressStyle())
            )))
        }
        if topics.contains(.birthdays) {
            let b = nextBirthday
            result.append(Tile(id: "bday", view: AnyView(
                NavigationLink { BirthdaysView() } label: {
                    tile(icon: "gift.fill", tint: DS.pink, title: "Дни рождения", value: b?.whenText ?? "Добавить", note: b?.name ?? "никого пока", progress: nil)
                }.buttonStyle(PressStyle())
            )))
        }
        if topics.contains(.lastTime) {
            result.append(Tile(id: "last", view: AnyView(
                NavigationLink { LastTimeView() } label: {
                    tile(icon: "clock.arrow.circlepath", tint: dueCount > 0 ? DS.red : DS.accent, title: "Последний раз",
                         value: dueCount > 0 ? "\(dueCount) \(PetStore.plural(dueCount, "пора", "пора", "пора"))" : "Всё в срок",
                         note: lastItems.isEmpty ? "добавь дело" : "\(lastItems.count) в списке", progress: nil)
                }.buttonStyle(PressStyle())
            )))
        }
        return result
    }

    private func tile(icon: String, tint: Color, title: String, value: String, note: String, progress: Double?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon).foregroundStyle(tint)
                Spacer()
                if let progress {
                    ProgressRing(value: progress, lineWidth: 4, color: tint).frame(width: 22, height: 22)
                }
            }
            Text(value).font(DS.title(20)).foregroundStyle(DS.ink).lineLimit(1).minimumScaleFactor(0.7)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.ink)
                Text(note).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface(radius: DS.rM))
    }
}
