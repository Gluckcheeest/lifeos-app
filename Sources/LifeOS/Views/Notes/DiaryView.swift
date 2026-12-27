import SwiftUI
import SwiftData

/// Дневник на пять лет: запись за день, настроение и этот же день в прошлые годы.
struct DiaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DiaryEntry.date, order: .reverse) private var entries: [DiaryEntry]
    @State private var day = Calendar.current.startOfDay(for: Date())
    @FocusState private var focused: Bool

    private var cal: Calendar { Calendar.current }
    private var current: DiaryEntry? { entries.first { $0.dayKey == DiaryEntry.key(for: day) } }

    private var streak: Int {
        let keys = Set(entries.filter { !$0.text.isEmpty || $0.mood > 0 }.map(\.dayKey))
        var d = cal.startOfDay(for: Date())
        if !keys.contains(DiaryEntry.key(for: d)) { d = cal.date(byAdding: .day, value: -1, to: d) ?? d }
        var n = 0
        while keys.contains(DiaryEntry.key(for: d)) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d) ?? d
        }
        return n
    }

    private var pastYears: [(year: Int, entry: DiaryEntry)] {
        let parts = cal.dateComponents([.month, .day, .year], from: day)
        return (1...4).compactMap { back in
            guard let y = parts.year, let m = parts.month, let d = parts.day else { return nil }
            let key = String(format: "%04d-%02d-%02d", y - back, m, d)
            guard let e = entries.first(where: { $0.dayKey == key && (!$0.text.isEmpty || $0.mood > 0 || $0.photo != nil) }) else { return nil }
            return (y - back, e)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Дневник", subtitle: "Пять лет в одном месте, с фото") { EmptyView() }
                AuroraHero(gamma: .habits, caption: "Серия записей", value: "\(streak)",
                           subtitle: "всего \(entries.filter { !$0.text.isEmpty || $0.mood > 0 }.count) дней",
                           progress: nil, icon: "book.closed.fill")
                    .appear(0)

                dayBar
                moodPicker.appear(1)
                editor.appear(2)
                photoBlock.appear(3)

                if !pastYears.isEmpty {
                    SectionHeader("В этот день раньше")
                    ForEach(pastYears, id: \.year) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(String(item.year)).font(DS.number(22)).foregroundStyle(DS.ink)
                                Spacer()
                                if item.entry.mood > 0 {
                                    Image(systemName: DiaryEntry.moodSymbols[item.entry.mood - 1])
                                        .foregroundStyle(moodColor(item.entry.mood))
                                }
                            }
                            if let data = item.entry.photo {
                                CoverImage(data: data, height: 190)
                                    .clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                            }
                            if !item.entry.text.isEmpty {
                                Text(item.entry.text).font(.subheadline).foregroundStyle(DS.inkSoft)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                    }
                } else {
                    EmptyHint(systemImage: "clock.arrow.circlepath", text: "Здесь будут записи за этот же день в прошлые годы.").card()
                }

                SectionHeader("Последние 30 дней")
                moodStrip.card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var dayBar: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
            Spacer()
            Text(day.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).prefix(1).uppercased() + day.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).dropFirst())
                .font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                .disabled(cal.isDateInToday(day))
        }
        .foregroundStyle(DS.ink)
        .background(GlassSurface(radius: 22))
    }

    private var moodPicker: some View {
        HStack(spacing: DS.s8) {
            ForEach(1...5, id: \.self) { m in
                let on = current?.mood == m
                Button {
                    withAnimation(DS.Motion.tap) { setMood(on ? 0 : m) }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: DiaryEntry.moodSymbols[m - 1])
                            .font(.system(size: 22, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                        Text(DiaryEntry.moodTitles[m - 1]).font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(on ? DS.onLime : moodColor(m))
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(on ? DS.lime : DS.surface, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .sensoryFeedback(.selection, trigger: on)
            }
        }
    }

    private var photoBlock: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            if let data = current?.photo {
                CoverImage(data: data, height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            HStack(spacing: DS.s12) {
                CoverPicker(data: Binding(get: { current?.photo }, set: { entryForEditing().photo = $0 })) {
                    Label(current?.photo == nil ? "Фото дня" : "Заменить фото", systemImage: "photo.badge.plus")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(DS.ink)
                }
                if current?.photo != nil {
                    Button(role: .destructive) {
                        withAnimation(DS.Motion.tap) { entryForEditing().photo = nil }
                    } label: {
                        Label("Убрать", systemImage: "trash").font(.subheadline)
                    }
                }
                Spacer()
            }
        }
        .animation(DS.Motion.move, value: current?.photo != nil)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var editor: some View {
        TextField("Что было важного сегодня", text: Binding(
            get: { current?.text ?? "" },
            set: { setText($0) }
        ), axis: .vertical)
            .lineLimit(5...14)
            .focused($focused)
            .font(.body)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
    }

    private var moodStrip: some View {
        let days: [Date] = (0..<30).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: cal.startOfDay(for: Date())) }
        let moods = Dictionary(entries.map { ($0.dayKey, $0.mood) }, uniquingKeysWith: { a, _ in a })
        return HStack(spacing: 3) {
            ForEach(days, id: \.self) { d in
                let m = moods[DiaryEntry.key(for: d)] ?? 0
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(m == 0 ? DS.line : moodColor(m))
                    .frame(height: 8 + CGFloat(m) * 6)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 40, alignment: .bottom)
    }

    private func moodColor(_ m: Int) -> Color {
        [DS.red, DS.brown, DS.gray, DS.blue, DS.green][min(max(m, 1), 5) - 1]
    }

    private func shift(_ n: Int) {
        focused = false
        withAnimation(DS.Motion.tap) { day = cal.date(byAdding: .day, value: n, to: day) ?? day }
    }

    private func entryForEditing() -> DiaryEntry {
        if let e = current { return e }
        let e = DiaryEntry()
        e.dayKey = DiaryEntry.key(for: day)
        e.date = day
        modelContext.insert(e)
        return e
    }

    private func setText(_ t: String) { entryForEditing().text = t }
    private func setMood(_ m: Int) { entryForEditing().mood = m }
}
