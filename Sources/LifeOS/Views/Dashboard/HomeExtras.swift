import SwiftUI
import SwiftData

/// «В этот день раньше»: запись дневника за тот же день в прошлые годы, с фото.
struct MemoriesCard: View {
    @Query(sort: \DiaryEntry.date, order: .reverse) private var entries: [DiaryEntry]

    private var memories: [DiaryEntry] {
        let cal = Calendar.current
        let now = cal.dateComponents([.month, .day, .year], from: .now)
        return entries.filter {
            let c = cal.dateComponents([.month, .day, .year], from: $0.date)
            return c.month == now.month && c.day == now.day && (c.year ?? 0) < (now.year ?? 0) && (!$0.text.isEmpty || $0.photo != nil)
        }
    }

    var body: some View {
        if let memory = memories.first {
            let year = Calendar.current.component(.year, from: memory.date)
            let ago = Calendar.current.component(.year, from: .now) - year
            VStack(alignment: .leading, spacing: DS.s12) {
                SectionHeader("В этот день раньше")
                NavigationLink { DiaryView().warmScreen() } label: {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        if let data = memory.photo {
                            CoverImage(data: data, height: 180)
                                .clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                        }
                        HStack {
                            Text(String(year)).font(DS.number(22)).foregroundStyle(DS.ink)
                            Text("\(ago) \(PetStore.plural(ago, "год", "года", "лет")) назад").font(.footnote).foregroundStyle(DS.inkSoft)
                            Spacer()
                            if memory.mood > 0 {
                                Image(systemName: DiaryEntry.moodSymbols[memory.mood - 1]).foregroundStyle(DS.inkSoft)
                            }
                        }
                        if !memory.text.isEmpty {
                            Text(memory.text).font(.subheadline).foregroundStyle(DS.inkSoft).lineLimit(3).multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }
                .buttonStyle(PressStyle())
            }
        }
    }
}

/// Счётчики «дней без этого» на главном экране.
struct StreaksCard: View {
    @Query(filter: #Predicate<LastTimeItem> { $0.isStreak }, sort: \LastTimeItem.createdAt) private var streaks: [LastTimeItem]

    var body: some View {
        if !streaks.isEmpty {
            VStack(alignment: .leading, spacing: DS.s12) {
                SectionHeader("Дни без этого")
                NavigationLink { LastTimeView().warmScreen() } label: {
                    VStack(spacing: DS.s12) {
                        ForEach(streaks.sorted { $0.daysSince > $1.daysSince }.prefix(3)) { item in
                            HStack(spacing: DS.s12) {
                                Image(systemName: item.icon).font(.system(size: 16, weight: .semibold)).frame(width: 24).foregroundStyle(DS.accent)
                                Text(item.title).font(.subheadline.weight(.medium)).foregroundStyle(DS.ink).lineLimit(1)
                                Spacer()
                                Text(item.daysText).font(DS.number(16)).foregroundStyle(DS.ink)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }
                .buttonStyle(PressStyle())
            }
        }
    }
}
