import SwiftUI
import SwiftData

/// Таймер фокуса (помодоро) с привязкой к задаче дня.
struct FocusTimerView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @State private var minutes = 25
    @State private var endDate: Date?
    @State private var remaining: Int = 25 * 60
    @State private var selectedTask: TaskItem?
    @State private var finished = false
    @AppStorage("focusSessionsToday") private var sessions = 0
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var running: Bool { endDate != nil }
    private var total: Int { minutes * 60 }
    private var todayTasks: [TaskItem] {
        tasks.filter { $0.parentTask == nil && $0.status.group != .complete && ($0.date.map { Calendar.current.isDateInToday($0) } ?? false) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.s24) {
                ZStack {
                    ProgressRing(value: total == 0 ? 0 : 1 - Double(remaining) / Double(total), lineWidth: 14, color: .white)
                    VStack(spacing: 4) {
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(DS.number(54)).contentTransition(.numericText(countsDown: true))
                        Text(finished ? "Готово!" : (running ? "В фокусе" : "Готов начать")).font(.subheadline).foregroundStyle(DS.inkSoft)
                    }
                }
                .frame(width: 260, height: 260)
                .padding(DS.s24)
                .frame(maxWidth: .infinity)
                .glowTile(.habits, tl: 48, tr: 48, br: 48, bl: 20)
                .environment(\.colorScheme, .dark)

                if !running {
                    HStack(spacing: 8) {
                        ForEach([15, 25, 45, 60], id: \.self) { m in
                            Button { minutes = m; remaining = m * 60; finished = false } label: {
                                Text("\(m) мин").font(.system(.footnote, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .foregroundStyle(minutes == m ? DS.onLime : DS.ink)
                                    .background(minutes == m ? AnyShapeStyle(DS.lime) : AnyShapeStyle(DS.surfaceHigh), in: Capsule())
                            }.buttonStyle(PressStyle())
                        }
                    }
                }

                Button(action: toggle) {
                    Label(running ? "Остановить" : "Начать фокус", systemImage: running ? "stop.fill" : "play.fill")
                        .font(.system(.headline, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 16)
                        .foregroundStyle(DS.onLime).background(DS.lime, in: Capsule())
                }
                .buttonStyle(PressStyle())
                .sensoryFeedback(.impact, trigger: running)
                .sensoryFeedback(.success, trigger: finished)

                if finished, let t = selectedTask, t.status.group != .complete {
                    Button {
                        t.toggleDone(in: context)
                        withAnimation(DS.Motion.move) { selectedTask = nil }
                    } label: {
                        Label("Отметить «\(t.title)» выполненной", systemImage: "checkmark.circle")
                            .font(.system(.subheadline, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 14)
                            .foregroundStyle(DS.ink).controlGlass(Capsule())
                    }.buttonStyle(PressStyle())
                }

                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text("НАД ЧЕМ РАБОТАЕМ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        Spacer()
                        Text("Сессий сегодня: \(sessions)").font(.footnote).foregroundStyle(DS.inkSoft)
                    }
                    if todayTasks.isEmpty {
                        Text("Задач на сегодня нет — можно просто сфокусироваться.").font(.subheadline).foregroundStyle(DS.inkSoft)
                    }
                    ForEach(todayTasks) { t in
                        Button { selectedTask = selectedTask == t ? nil : t } label: {
                            HStack {
                                Image(systemName: selectedTask == t ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(selectedTask == t ? DS.accent : DS.inkSoft)
                                Text(t.title).foregroundStyle(DS.ink)
                                Spacer()
                                if t.focusMinutes > 0 {
                                    Text("\(t.focusMinutes) мин").font(.footnote).foregroundStyle(DS.inkSoft)
                                }
                            }.padding(.vertical, 4)
                        }.buttonStyle(.plain)
                    }
                }
                .card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .navigationTitle("Фокус")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(ticker) { _ in tick() }
        .onDisappear { stop() }
    }

    /// Остановить таймер и записать прошедшее время на выбранную задачу.
    private func stop() {
        guard running else { return }
        let done = (total - remaining) / 60
        if done > 0 { selectedTask?.focusMinutes += done }
        endDate = nil; remaining = total
        NotificationManager.shared.cancelFocusEnd()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func toggle() {
        if running {
            stop()
        } else {
            finished = false
            remaining = total
            endDate = Date().addingTimeInterval(Double(total))
            UIApplication.shared.isIdleTimerDisabled = true
            NotificationManager.shared.scheduleFocusEnd(in: Double(total), taskTitle: selectedTask?.title)
        }
    }

    private func tick() {
        guard let end = endDate else { return }
        let left = Int(end.timeIntervalSinceNow.rounded(.up))
        withAnimation(.linear(duration: 0.3)) { remaining = max(0, left) }
        if left <= 0 {
            endDate = nil; finished = true; sessions += 1
            selectedTask?.focusMinutes += minutes
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}
