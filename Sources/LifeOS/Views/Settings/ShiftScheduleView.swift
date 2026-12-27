import SwiftUI

/// Настройка графика работы: неделя или цикл «N через M».
struct ShiftScheduleView: View {
    @AppStorage("shiftMode") private var mode = "week"
    @AppStorage("shiftWork") private var work = 2
    @AppStorage("shiftOff") private var off = 2
    @AppStorage("shiftAnchor") private var anchorStamp = 0.0
    @State private var month = Date()

    private var cal: Calendar { var c = Calendar.current; c.firstWeekday = AppPrefs.firstWeekday; return c }
    private var anchorBinding: Binding<Date> {
        Binding(get: { anchorStamp > 0 ? Date(timeIntervalSince1970: anchorStamp) : Date() },
                set: { anchorStamp = cal.startOfDay(for: $0).timeIntervalSince1970 })
    }
    private let presets: [(String, Int, Int)] = [("2/2", 2, 2), ("1/2", 1, 2), ("3/3", 3, 3), ("1/3", 1, 3), ("5/2", 5, 2), ("4/2", 4, 2)]

    private var days: [Date?] {
        guard let start = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let range = cal.range(of: .day, in: .month, for: start) else { return [] }
        let lead = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    var body: some View {
        SetScreen(title: "График работы") {
            AuroraSegmented(selection: $mode, items: [("week", "Пн–Пт"), ("cycle", "Цикл")])
            if mode == "cycle" {
                SetGroup(title: "Цикл", footer: "Выходные в календаре подсвечиваются, а счёт рабочих дней под месяцем идёт по этому графику.") {
                    SetRow(icon: "briefcase.fill", color: DS.blue, title: "Рабочих подряд") {
                        Stepper("\(work)", value: $work, in: 1...14).fixedSize()
                    }
                    SetDivider()
                    SetRow(icon: "moon.zzz.fill", color: DS.pink, title: "Выходных подряд") {
                        Stepper("\(off)", value: $off, in: 1...14).fixedSize()
                    }
                    SetDivider()
                    SetRow(icon: "calendar", color: DS.green, title: "Первый рабочий день") {
                        DatePicker("", selection: anchorBinding, displayedComponents: .date).labelsHidden().environment(\.locale, DS.ru)
                    }
                }
                HStack(spacing: DS.s8) {
                    ForEach(presets, id: \.0) { p in
                        AuroraChip(text: p.0, active: work == p.1 && off == p.2)
                            .onTapGesture { withAnimation(DS.Motion.tap) { work = p.1; off = p.2 } }
                    }
                }
            }
            preview
        }
        .onAppear { if anchorStamp == 0 { anchorStamp = cal.startOfDay(for: Date()).timeIntervalSince1970 } }
    }

    private var preview: some View {
        VStack(spacing: DS.s12) {
            HStack {
                Text(month.formatted(.dateTime.locale(DS.ru).month(.wide)).prefix(1).uppercased()
                     + month.formatted(.dateTime.locale(DS.ru).month(.wide)).dropFirst() + " " + String(cal.component(.year, from: month)))
                    .font(DS.title(18)).foregroundStyle(DS.ink)
                Spacer()
                CircleIconButton(systemImage: "chevron.left") { shift(-1) }
                CircleIconButton(systemImage: "chevron.right") { shift(1) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                    if let d {
                        let w = ShiftSchedule.isWork(d, cal: cal, mode: mode, work: work, off: off, anchor: anchorBinding.wrappedValue)
                        Text("\(cal.component(.day, from: d))").font(DS.number(14))
                            .foregroundStyle(w ? DS.ink : DS.pink)
                            .frame(maxWidth: .infinity).frame(height: 34)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(w ? DS.blue.opacity(0.18) : DS.pink.opacity(0.12)))
                    } else { Color.clear.frame(height: 34) }
                }
            }
            HStack(spacing: DS.s16) {
                legend(DS.blue, "рабочий"); legend(DS.pink, "выходной")
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 6) { Circle().fill(c).frame(width: 8, height: 8); Text(t).font(.caption).foregroundStyle(DS.inkSoft) }
    }

    private func shift(_ n: Int) {
        withAnimation(DS.Motion.move) { month = cal.date(byAdding: .month, value: n, to: month) ?? month }
    }
}
