import SwiftUI
import SwiftData

/// «Рефлексии»: недельные и месячные разборы.
struct ReflectionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WeeklyReflection.weekStart, order: .reverse) private var weeks: [WeeklyReflection]
    @Query(sort: \MonthlyReflection.monthStart, order: .reverse) private var months: [MonthlyReflection]
    @State private var mode = 0
    @State private var thisMonthOnly = true

    private var currentFilled: Int {
        weeks.first(where: { $0.weekStart == WeeklyReflection.monday(of: .now) })?.filledCount ?? 0
    }

    private var shownWeeks: [WeeklyReflection] {
        guard thisMonthOnly else { return weeks }
        let cal = Calendar.current
        return weeks.filter { cal.isDate($0.weekStart, equalTo: .now, toGranularity: .month) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Рефлексии", subtitle: "Неделя и месяц") { EmptyView() }
                AuroraHero(gamma: .habits, caption: "Эта неделя", value: "\(currentFilled)", subtitle: "полей из 11 заполнено",
                           progress: min(Double(currentFilled) / 11, 1), icon: "square.and.pencil")
                    .appear(0)
                Picker("", selection: $mode) {
                    Text("Недели").tag(0)
                    Text("Месяцы").tag(1)
                }
                .pickerStyle(.segmented)
                if mode == 0 { weeklyList } else { monthlyList }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .navigationDestination(for: WeeklyReflection.self) { WeeklyReflectionEditor(item: $0) }
        .navigationDestination(for: MonthlyReflection.self) { MonthlyReflectionEditor(item: $0) }
    }

    private var weeklyList: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Button { openCurrentWeek() } label: {
                    Label("Добавить новую неделю", systemImage: "plus").font(.system(.subheadline, weight: .semibold))
                }
                .buttonStyle(PressStyle())
                Spacer()
                Button(thisMonthOnly ? "Этот месяц" : "Все") { withAnimation { thisMonthOnly.toggle() } }
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            }
            if shownWeeks.isEmpty { EmptyHint(systemImage: "calendar", text: "Недель пока нет.").card() }
            ForEach(Array(shownWeeks.enumerated()), id: \.element.id) { index, week in
                NavigationLink(value: week) {
                    AuroraRow(gamma: index % 2 == 0 ? .habits : .tasks, index: index) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(weekTitle(week.weekStart)).font(.system(.headline, weight: .semibold))
                                ProgressView(value: min(Double(week.filledCount) / 11, 1)).tint(.white)
                                Text("Заполнено: \(week.filledCount) из 11").font(.footnote).opacity(0.85)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").opacity(0.8)
                        }
                    }
                }
                .buttonStyle(PressStyle())
                .contextMenu { Button("Удалить", systemImage: "trash", role: .destructive) { modelContext.delete(week); try? modelContext.save() } }
            }
        }
    }

    private var monthlyList: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Button { openCurrentMonth() } label: {
                Label("Добавить новый месяц", systemImage: "plus").font(.system(.subheadline, weight: .semibold))
            }
            .buttonStyle(PressStyle())
            if months.isEmpty { EmptyHint(systemImage: "calendar", text: "Месяцев пока нет.").card() }
            ForEach(Array(months.enumerated()), id: \.element.id) { index, month in
                NavigationLink(value: month) {
                    AuroraRow(gamma: .goals, index: index) {
                        HStack {
                            Text(month.monthStart.formatted(.dateTime.locale(DS.ru).month(.wide).year()).capitalized)
                                .font(.system(.headline, weight: .semibold))
                            Spacer()
                            Text("\(month.score)/10").font(DS.number(18))
                        }
                    }
                }
                .buttonStyle(PressStyle())
                .contextMenu { Button("Удалить", systemImage: "trash", role: .destructive) { modelContext.delete(month); try? modelContext.save() } }
            }
        }
    }

    private func weekTitle(_ start: Date) -> String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
        let f = Date.FormatStyle.dateTime.locale(DS.ru).day().month(.abbreviated)
        return start.formatted(f) + " — " + end.formatted(f)
    }

    private func openCurrentWeek() {
        let monday = WeeklyReflection.monday(of: .now)
        if weeks.contains(where: { $0.weekStart == monday }) { return }
        modelContext.insert(WeeklyReflection(weekStart: monday))
        try? modelContext.save()
    }

    private func openCurrentMonth() {
        let first = MonthlyReflection.firstOfMonth(.now)
        if months.contains(where: { $0.monthStart == first }) { return }
        modelContext.insert(MonthlyReflection(monthStart: first))
        try? modelContext.save()
    }
}

struct WeeklyReflectionEditor: View {
    @Bindable var item: WeeklyReflection
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraHero(gamma: .habits, caption: "Неделя", value: "\(item.filledCount)", subtitle: "из 11 полей заполнено", progress: min(Double(item.filledCount) / 11, 1), icon: "square.and.pencil")
                DisclosureGroup("Как заполнять") {
                    Text("Плюс — что получилось и порадовало. Минус — что не получилось или забрало силы. Следующий шаг — одно главное действие. Выгрузка мыслей — всё, что в голове, без фильтра. План недели — 3–5 ключевых дел. Вопросы поддержки помогают не застрять. В конце опиши, какой хочешь видеть следующую неделю.")
                        .font(.footnote).foregroundStyle(DS.inkSoft).padding(.top, 4)
                }
                .card().appear(1)
                TextArea(title: "Плюс", text: $item.plus).card().appear(2)
                TextArea(title: "Минус", text: $item.minus).card().appear(3)
                TextArea(title: "Следующий шаг", text: $item.next).card().appear(4)
                TextArea(title: "Выгрузка мыслей", text: $item.brainDump, minHeight: 120).card().appear(5)
                TextArea(title: "План недели", text: $item.weekPlan, minHeight: 120).card().appear(6)
                VStack(alignment: .leading, spacing: DS.s12) {
                    ForEach(Array(WeeklyReflection.supportQuestions.enumerated()), id: \.offset) { index, q in
                        TextArea(title: q, text: answerBinding($item.answers, index, count: WeeklyReflection.supportQuestions.count), minHeight: 60, caps: false)
                    }
                }
                .card().appear(7)
                TextArea(title: "Как я хочу видеть эту неделю", text: $item.freeWriting, minHeight: 120).card().appear(8)
                TextArea(title: "Желания", text: $item.wishes).card().appear(9)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationTitle("Неделя")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { try? modelContext.save() }
    }
}

struct MonthlyReflectionEditor: View {
    @Bindable var item: MonthlyReflection
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraHero(gamma: .goals, caption: "Оценка месяца", value: "\(item.score)", subtitle: "из 10", progress: Double(item.score) / 10, icon: "calendar")
                HStack {
                    Text("Оценка месяца").font(.system(.headline, weight: .semibold))
                    Spacer()
                    Text("\(item.score)/10").font(DS.number(22))
                    Stepper("", value: $item.score, in: 0...10).labelsHidden()
                }
                .card().appear(10)
                TextArea(title: "Фокус месяца", text: $item.focus).card().appear(11)
                VStack(alignment: .leading, spacing: DS.s12) {
                    ForEach(Array(MonthlyReflection.questions.enumerated()), id: \.offset) { index, q in
                        TextArea(title: q, text: answerBinding($item.answers, index, count: MonthlyReflection.questions.count), minHeight: 80, caps: false)
                    }
                }
                .card().appear(12)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationTitle(item.monthStart.formatted(.dateTime.locale(DS.ru).month(.wide)).capitalized)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { try? modelContext.save() }
    }
}
