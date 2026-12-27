import SwiftUI

/// С какого дня начинается неделя в календарях.
struct WeekStartView: View {
    @AppStorage("weekStart") private var start = 2

    var body: some View {
        SetScreen(title: "Начало недели") {
            AuroraSegmented(selection: $start, items: [(2, "Понедельник"), (1, "Воскресенье")])
            VStack(spacing: DS.s12) {
                HStack {
                    ForEach(AppPrefs.weekdayLabels, id: \.self) {
                        Text($0).font(.system(.caption, weight: .semibold)).foregroundStyle(DS.inkSoft).frame(maxWidth: .infinity)
                    }
                }
                Text("Так выглядит шапка месячного календаря и сетки года. Недели в обзорах и рефлексиях считаются с понедельника.")
                    .font(.footnote).foregroundStyle(DS.inkSoft).frame(maxWidth: .infinity, alignment: .leading)
            }
            .card()
            .id(start)
        }
    }
}
