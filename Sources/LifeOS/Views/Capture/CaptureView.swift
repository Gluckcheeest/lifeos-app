import SwiftUI
import SwiftData

/// «Мысли» — быстрый ввод: записал всё подряд, разложил по задачам, идеям или заметке.
/// Готовые запросы считают сводку по твоим данным прямо на устройстве.
struct CaptureView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskItem.date) private var tasks: [TaskItem]
    @Query private var days: [HabitDay]
    @State private var text = ""
    @State private var result: CaptureResult?
    @FocusState private var focused: Bool
    @StateObject private var dictation = Dictation()
    @State private var baseText = ""

    struct CaptureResult {
        let title: String
        let lines: [String]
    }

    private var lines: [String] {
        text.split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: " \t-•*–")) }
            .filter { !$0.isEmpty }
    }

    private var openRoots: [TaskItem] { tasks.filter { $0.parentTask == nil && $0.status.group != .complete } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Мысли", subtitle: "Запиши всё подряд — разложу по местам")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        prompt("Задачи на сегодня", "sun.max") { showToday() }
                        prompt("Итог дня", "chart.bar") { showSummary() }
                        prompt("План на день", "list.number") { showPlan() }
                    }
                }
                .scrollClipDisabled()

                if let result {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        HStack {
                            Text(result.title).font(DS.title(18))
                            Spacer()
                            Button { withAnimation(DS.Motion.tap) { self.result = nil } } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(DS.inkSoft)
                            }
                        }
                        ForEach(Array(result.lines.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.subheadline).foregroundStyle(DS.ink)
                        }
                    }
                    .card()
                    .transition(.opacity)
                }

                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Запиши мысли или планы. Каждая строка — отдельный пункт: «позвонить маме завтра 18:30 !2»", text: $text, axis: .vertical)
                        .lineLimit(5...14)
                        .focused($focused)
                        .font(.body)
                    HStack(spacing: DS.s12) {
                        Button {
                            if !dictation.isRecording { baseText = text }
                            dictation.toggle()
                        } label: {
                            Image(systemName: dictation.isRecording ? "stop.fill" : "mic.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(dictation.isRecording ? .white : DS.ink)
                                .frame(width: 44, height: 44)
                                .background(dictation.isRecording ? DS.red : DS.surfaceHigh, in: Circle())
                                .symbolEffect(.pulse, isActive: dictation.isRecording)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(dictation.isRecording ? "Остановить диктовку" : "Надиктовать")
                        VStack(alignment: .leading, spacing: 2) {
                            if dictation.isRecording {
                                Text("Слушаю… скажи «следующий пункт» для новой строки").font(.caption).foregroundStyle(DS.inkSoft)
                            } else if let message = dictation.message {
                                Text(message).font(.caption).foregroundStyle(DS.red)
                            }
                            if !lines.isEmpty {
                                Text("Пунктов: \(lines.count)").font(.caption).foregroundStyle(DS.inkSoft)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 8) {
                        action("В задачи", "checkmark.circle") { addTasks() }
                        action("В идеи", "lightbulb") { addIdeas() }
                        action("В заметку", "note.text") { addNote() }
                    }
                }
                .card()

                Text("Подсказка: «завтра», «18:30», «!3» (важная) и «#личное» распознаются сами.")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: dictation.transcript) { _, new in
            if new.isEmpty { text = baseText; return }
            let sep = baseText.isEmpty || baseText.hasSuffix("\n") ? "" : "\n"
            text = baseText + sep + new
        }
        .onDisappear { dictation.stop() }
    }

    private func prompt(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(DS.Motion.tap) { action() }
        } label: {
            Label(title, systemImage: icon)
                .font(.system(.footnote, weight: .semibold))
                .padding(.horizontal, 14).padding(.vertical, 10)
                .foregroundStyle(DS.ink)
                .background(DS.surfaceHigh, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }

    private func action(_ title: String, _ icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: icon)
                .font(.system(.footnote, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 11)
                .foregroundStyle(lines.isEmpty ? DS.inkSoft : DS.bg)
                .background(lines.isEmpty ? DS.surfaceHigh : DS.ink, in: Capsule())
        }
        .buttonStyle(PressStyle())
        .disabled(lines.isEmpty)
    }

    // MARK: Разбор

    private func addTasks() {
        for line in lines {
            let parsed = QuickAddParser.parse(line, defaultDate: nil)
            let task = TaskItem(title: parsed.title, date: parsed.date, tags: parsed.tags)
            task.priority = parsed.priority
            task.hasTime = parsed.hasTime
            task.log("Создана из «Мыслей»")
            modelContext.insert(task)
            NotificationManager.shared.scheduleTask(task)
        }
        try? modelContext.save()
        FlightCenter.shared.fire("Задач добавлено: \(lines.count)", icon: "checkmark")
        finish()
    }

    private func addIdeas() {
        for line in lines { modelContext.insert(Idea(title: line)) }
        try? modelContext.save()
        FlightCenter.shared.fire("Идей добавлено: \(lines.count)", icon: "lightbulb")
        finish()
    }

    private func addNote() {
        let title = lines.first ?? "Заметка"
        modelContext.insert(Note(title: String(title.prefix(60)), body: text.trimmingCharacters(in: .whitespacesAndNewlines)))
        try? modelContext.save()
        FlightCenter.shared.fire("Заметка сохранена", icon: "note.text")
        finish()
    }

    private func finish() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        text = ""
        focused = false
    }

    // MARK: Сводки

    private func timeText(_ t: TaskItem) -> String {
        if t.hasTime, let d = t.date { return d.formatted(date: .omitted, time: .shortened) + " " }
        return ""
    }

    private func showToday() {
        let list = openRoots.filter { $0.isToday }
        result = CaptureResult(title: "Задачи на сегодня", lines: list.isEmpty ? ["На сегодня задач нет."] : list.map { "• \(timeText($0))\($0.title)" })
    }

    private func showSummary() {
        let done = tasks.filter { $0.parentTask == nil && $0.isToday && $0.status.group == .complete }.count
        let left = openRoots.filter { $0.isToday }.count
        let overdue = openRoots.filter { $0.deadlineBadge == .overdue }.count
        var out = ["Выполнено сегодня: \(done)", "Осталось на сегодня: \(left)"]
        if overdue > 0 { out.append("Просрочено: \(overdue)") }
        if let day = days.first(where: \.isToday) { out.append("Привычки: \(Int(day.progress * 100))%") }
        result = CaptureResult(title: "Итог дня", lines: out)
    }

    private func showPlan() {
        let list = openRoots.filter { $0.isToday || $0.deadlineBadge == .overdue }.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            if $0.priority != $1.priority { return $0.priority > $1.priority }
            return ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture)
        }
        var out: [String] = []
        for (i, t) in list.prefix(8).enumerated() { out.append("\(i + 1). \(timeText(t))\(t.title)") }
        result = CaptureResult(title: "План на день", lines: out.isEmpty ? ["Свободный день. Добавь задачу ниже."] : out)
    }
}
