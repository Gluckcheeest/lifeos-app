import SwiftUI
import SwiftData

/// Итоги года: цели по сферам жизни, выполненные дела и средний тон дневника.
struct YearReviewView: View {
    @Query private var goals: [Goal]
    @Query private var tasks: [TaskItem]
    @Query private var diary: [DiaryEntry]
    @Query(sort: \LifeArea.createdAt) private var areas: [LifeArea]
    @State private var year = Calendar.current.component(.year, from: Date())

    private var cal: Calendar { Calendar.current }

    private func inYear(_ g: Goal) -> Bool {
        let d = g.deadline ?? g.createdAt
        return cal.component(.year, from: d) == year
    }

    private var yearGoals: [Goal] { goals.filter { $0.scope == .year && inYear($0) && $0.status != .notRelevant } }
    private var doneGoals: Int { yearGoals.filter { $0.status == .complete || $0.progress >= 1 }.count }

    private var yearTasks: [TaskItem] {
        tasks.filter { $0.parentTask == nil && ($0.date.map { cal.component(.year, from: $0) == year } ?? false) }
    }
    private var doneTasks: Int { yearTasks.filter { $0.status.group == .complete }.count }

    private var moods: [Int] {
        diary.filter { $0.mood > 0 && cal.component(.year, from: $0.date) == year }.map(\.mood)
    }
    private var moodAverage: Double? { moods.isEmpty ? nil : Double(moods.reduce(0, +)) / Double(moods.count) }
    private var diaryDays: Int { diary.filter { cal.component(.year, from: $0.date) == year && (!$0.text.isEmpty || $0.mood > 0) }.count }

    private var goalPercent: Int {
        guard !yearGoals.isEmpty else { return 0 }
        return Int((yearGoals.map(\.progress).reduce(0, +) / Double(yearGoals.count) * 100).rounded())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack {
                    ScreenHeader(title: "Итоги года", subtitle: "Что получилось по сферам жизни") { EmptyView() }
                }
                HStack(spacing: DS.s8) {
                    CircleIconButton(systemImage: "chevron.left") { withAnimation(DS.Motion.tap) { year -= 1 } }
                    Text(String(year)).font(DS.number(26)).foregroundStyle(DS.ink)
                        .frame(maxWidth: .infinity).contentTransition(.numericText())
                    CircleIconButton(systemImage: "chevron.right") { withAnimation(DS.Motion.tap) { year += 1 } }
                }
                AuroraHero(gamma: .goals, caption: "Годовые цели", value: "\(goalPercent)%",
                           subtitle: yearGoals.isEmpty ? "целей на этот год нет" : "завершено \(doneGoals) из \(yearGoals.count)",
                           progress: yearGoals.isEmpty ? nil : Double(goalPercent) / 100, icon: "target")
                    .appear(0)

                HStack(spacing: DS.s8) {
                    statTile(value: "\(doneTasks)", title: "дел выполнено", sub: "из \(yearTasks.count)", color: DS.green)
                    statTile(value: moodAverage.map { String(format: "%.1f", $0) } ?? "–", title: "тон дней", sub: "из 5 · записей \(diaryDays)", color: DS.yellow)
                }
                .appear(1)

                SectionHeader("По сферам жизни")
                if yearGoals.isEmpty {
                    EmptyHint(systemImage: "target", text: "Добавьте годовые цели и привяжите их к сферам жизни, тогда здесь появится разбор.").card()
                } else {
                    ForEach(Array(sections.enumerated()), id: \.offset) { index, sec in
                        areaCard(sec).appear(index + 2)
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
    }

    private struct AreaBlock {
        let name: String
        let score: Int?
        let focus: String
        let goals: [Goal]
        var progress: Double { goals.isEmpty ? 0 : goals.map(\.progress).reduce(0, +) / Double(goals.count) }
    }

    private var sections: [AreaBlock] {
        var result: [AreaBlock] = []
        for area in areas where !area.isArchived {
            let g = yearGoals.filter { $0.lifeArea?.id == area.id }
            if !g.isEmpty { result.append(AreaBlock(name: area.name, score: area.score, focus: area.focus, goals: g)) }
        }
        let loose = yearGoals.filter { $0.lifeArea == nil }
        if !loose.isEmpty { result.append(AreaBlock(name: "Без сферы", score: nil, focus: "", goals: loose)) }
        return result.sorted { $0.progress > $1.progress }
    }

    private func statTile(value: String, title: String, sub: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(DS.number(30)).foregroundStyle(color)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(DS.ink)
            Text(sub).font(.caption).foregroundStyle(DS.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func areaCard(_ sec: AreaBlock) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text(sec.name).font(DS.title(18)).foregroundStyle(DS.ink)
                Spacer()
                if let score = sec.score {
                    Text("баланс \(score)/10").font(.caption.weight(.semibold)).foregroundStyle(DS.inkSoft)
                }
                Text("\(Int((sec.progress * 100).rounded()))%").font(DS.number(20)).foregroundStyle(DS.lime)
            }
            ProgressView(value: sec.progress).tint(DS.lime)
            if !sec.focus.isEmpty {
                Text(sec.focus).font(.footnote).foregroundStyle(DS.inkSoft)
            }
            ForEach(sec.goals) { g in
                HStack(spacing: DS.s8) {
                    Image(systemName: g.status == .complete || g.progress >= 1 ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(g.status == .complete || g.progress >= 1 ? DS.green : DS.inkSoft)
                    Text(g.title).font(.subheadline).foregroundStyle(DS.ink).lineLimit(2)
                    Spacer()
                    Text("\(Int((g.progress * 100).rounded()))%").font(.caption).foregroundStyle(DS.inkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
