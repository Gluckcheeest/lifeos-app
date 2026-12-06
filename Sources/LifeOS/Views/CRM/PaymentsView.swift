import SwiftUI
import SwiftData
import Charts

/// Все оплаты: сводка, фильтр по статусу, просрочки.
struct PaymentsView: View {
    @Query(sort: \Payment.date, order: .reverse) private var payments: [Payment]
    @State private var filter: PaymentStatus?
    @State private var editing: Payment?
    @State private var isAdding = false
    @State private var archive = false

    private var shown: [Payment] {
        let base = payments.filter { $0.isArchived == archive }
        guard let filter else { return base }
        return base.filter { $0.status == filter }
    }

    private var paidThisMonth: Double {
        let cal = Calendar.current
        return payments
            .filter { $0.status == .paid && cal.isDate($0.date, equalTo: .now, toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }

    private var expected: Double {
        payments.filter { $0.status != .paid }.reduce(0) { $0 + $1.amount }
    }

    private var overdueCount: Int { payments.filter(\.isOverdue).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Оплаты", subtitle: "Деньги") {
                    CircleIconButton(systemImage: "plus") { isAdding = true }
                }
                AuroraHero(gamma: .money, caption: "За этот месяц", value: "\(Int(paidThisMonth))",
                           subtitle: "€ · ожидается \(Int(expected)), просрочено \(overdueCount)", icon: "banknote.fill")
                    .appear(0)
                summary
                growthChart
                Picker("", selection: $archive) {
                    Text("Активные").tag(false)
                    Text("Архив оплат").tag(true)
                }
                .pickerStyle(.segmented)
                filters
                if shown.isEmpty {
                    EmptyHint(systemImage: "eurosign.circle", text: "Оплат пока нет")
                } else {
                    VStack(spacing: DS.s8) {
                        ForEach(shown) { payment in
                            Button { editing = payment } label: { row(payment) }
                                .buttonStyle(PressStyle())
                                .contextMenu {
                                    Button(payment.isArchived ? "Вернуть из архива" : "В архив", systemImage: "archivebox") {
                                        payment.isArchived.toggle()
                                    }
                                }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { payment in
            NavigationStack { PaymentEditView(payment: payment, client: nil) }
        }
        .sheet(isPresented: $isAdding) {
            NavigationStack { PaymentEditView(payment: nil, client: nil) }
        }
    }

    private struct MonthSum: Identifiable { let id: Date; let total: Double }

    private var monthlySums: [MonthSum] {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.year, .month], from: .now)) ?? .now
        return (0..<6).reversed().compactMap { back -> MonthSum? in
            guard let m = cal.date(byAdding: .month, value: -back, to: start) else { return nil }
            let sum = payments.filter { $0.status == .paid && cal.isDate($0.date, equalTo: m, toGranularity: .month) }
                .reduce(0) { $0 + $1.amount }
            return MonthSum(id: m, total: sum)
        }
    }

    private var growthChart: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text("График роста").font(.system(.headline, weight: .semibold))
            Chart(monthlySums) { item in
                BarMark(x: .value("Месяц", item.id, unit: .month), y: .value("Сумма", item.total))
                    .foregroundStyle(DS.accentGradient)
                    .cornerRadius(6)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.locale(DS.ru).month(.abbreviated))
                }
            }
            .frame(height: 140)
        }
        .card()
    }

    private var summary: some View {
        HStack(spacing: DS.s12) {
            stat("За месяц", paidThisMonth.formatted(.currency(code: "EUR").precision(.fractionLength(0))), DS.green)
            stat("Ожидается", expected.formatted(.currency(code: "EUR").precision(.fractionLength(0))), DS.yellow)
            stat("Просрочено", "\(overdueCount)", DS.red)
        }
    }

    private func stat(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(DS.inkSoft)
            Text(value).font(DS.number(18)).foregroundStyle(tint).minimumScaleFactor(0.6).lineLimit(1)
        }
        .card(padding: DS.s12)
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Button { withAnimation(DS.Motion.tap) { filter = nil } } label: {
                    Chip(text: "Все", color: DS.accent, filled: filter == nil)
                }.buttonStyle(PressStyle())
                ForEach(PaymentStatus.allCases) { st in
                    Button { withAnimation(DS.Motion.tap) { filter = st } } label: {
                        Chip(text: st.title, color: PaymentsView.tint(st), filled: filter == st)
                    }.buttonStyle(PressStyle())
                }
            }
        }
    }

    private func row(_ payment: Payment) -> some View {
        AuroraRow(gamma: payment.isOverdue ? .tasks : (payment.status == .paid ? .money : .energy), index: 0) {
            HStack(alignment: .top, spacing: DS.s12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(payment.displayTitle).font(.system(.subheadline, weight: .semibold)).lineLimit(1)
                    if let name = payment.client?.name { Text(name).font(.caption).opacity(0.85) }
                    FlowLayout(spacing: 6) {
                        Chip(text: payment.status.title, color: .white, onGlow: true)
                        Chip(text: payment.kind.title, color: .white, onGlow: true)
                        if !payment.tag.isEmpty { Chip(text: payment.tag, color: .white, onGlow: true) }
                        if payment.isOverdue { Chip(text: "Просрочено", color: .white, filled: true, onGlow: true) }
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(payment.amount.formatted(.currency(code: "EUR").precision(.fractionLength(0)))).font(DS.number(18))
                    Text((payment.dueDate ?? payment.date).formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)))
                        .font(.caption).opacity(0.85)
                }
            }
        }
    }

    static func tint(_ status: PaymentStatus) -> Color {
        switch status {
        case .unpaid: return DS.red
        case .planned: return DS.gray
        case .inProgress: return DS.yellow
        case .paid: return DS.green
        }
    }
}

struct PaymentEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Client.name) private var clients: [Client]

    private let existing: Payment?
    @State private var title = ""
    @State private var amount = ""
    @State private var date = Date.now
    @State private var hasDue = false
    @State private var due = Date.now
    @State private var kind: PaymentKind = .full
    @State private var status: PaymentStatus = .paid
    @State private var tag = ""
    @State private var client: Client?

    init(payment: Payment?, client: Client?) {
        existing = payment
        _title = State(initialValue: payment?.title ?? "")
        _amount = State(initialValue: payment.map { String(format: "%g", $0.amount) } ?? "")
        _date = State(initialValue: payment?.date ?? .now)
        _hasDue = State(initialValue: payment?.dueDate != nil)
        _due = State(initialValue: payment?.dueDate ?? .now)
        _kind = State(initialValue: payment?.kind ?? .full)
        _status = State(initialValue: payment?.status ?? (client == nil && payment == nil ? .unpaid : .paid))
        _tag = State(initialValue: payment?.tag ?? "")
        _client = State(initialValue: payment?.client ?? client)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Название", text: $title).font(.system(.title3, weight: .semibold))
                    HStack {
                        TextField("Сумма", text: $amount).keyboardType(.decimalPad).font(DS.number(28))
                        Text("EUR").foregroundStyle(DS.inkSoft)
                    }
                }
                .card()

                group("Статус") {
                    FlowLayout(spacing: 6) {
                        ForEach(PaymentStatus.allCases) { st in
                            Button { withAnimation(DS.Motion.tap) { status = st } } label: {
                                Chip(text: st.title, color: PaymentsView.tint(st), filled: status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }

                group("Вид оплаты") {
                    FlowLayout(spacing: 6) {
                        ForEach(PaymentKind.allCases) { k in
                            Button { withAnimation(DS.Motion.tap) { kind = k } } label: {
                                Chip(text: k.title, color: DS.blue, filled: kind == k)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }

                group("Тег") {
                    FlowLayout(spacing: 6) {
                        ForEach(["Консультация", "Подписка"], id: \.self) { t in
                            Button { withAnimation(DS.Motion.tap) { tag = tag == t ? "" : t } } label: {
                                Chip(text: t, color: DS.purple, filled: tag == t)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }

                group("Даты") {
                    DatePicker("Дата", selection: $date, displayedComponents: .date).environment(\.locale, DS.ru)
                    Toggle("Срок оплаты", isOn: $hasDue.animation())
                    if hasDue {
                        DatePicker("До", selection: $due, displayedComponents: .date).environment(\.locale, DS.ru)
                    }
                }

                group("Клиент") {
                    Picker("Клиент", selection: $client) {
                        Text("Не выбран").tag(Client?.none)
                        ForEach(clients) { c in Text(c.name).tag(Client?.some(c)) }
                    }
                    .tint(DS.ink)
                }

                if let existing {
                    Button(role: .destructive) {
                        modelContext.delete(existing)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        Text("Удалить оплату").frame(maxWidth: .infinity)
                    }
                    .padding(.top, DS.s8)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationTitle(existing == nil ? "Новая оплата" : "Оплата")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить", action: save).disabled(Double(amount.replacingOccurrences(of: ",", with: ".")) == nil)
            }
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(title.uppercased()).font(.system(.caption2, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            content()
        }
        .card()
    }

    private func save() {
        guard let value = Double(amount.replacingOccurrences(of: ",", with: ".")) else { return }
        let payment = existing ?? Payment(amount: value)
        payment.title = title
        payment.amount = value
        payment.date = date
        payment.kind = kind
        payment.status = status
        payment.tag = tag
        payment.dueDate = hasDue ? due : nil
        payment.client = client
        if existing == nil { modelContext.insert(payment) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Оплата сохранена", icon: "banknote.fill")
        dismiss()
    }
}
