import SwiftUI
import SwiftData

/// «Клиенты / CRM»: воронка по статусам, оплаты, итог по клиенту.
struct CRMView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Client.name) private var clients: [Client]
    @State private var isPresentingNewClient = false
    @State private var statusFilter: ClientStatus?

    private var visible: [Client] { statusFilter == nil ? clients : clients.filter { $0.status == statusFilter } }
    private var total: Double { clients.map(\.totalPaid).reduce(0, +) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "CRM", subtitle: "\(clients.count) клиентов") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewClient = true }
                }
                AuroraHero(gamma: .money, caption: "Всего получено", value: "\(Int(total))",
                           subtitle: "€ · клиентов: \(clients.count)", icon: "eurosign.circle.fill")
                    .appear(0)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s8) {
                        Button { withAnimation(DS.Motion.tap) { statusFilter = nil } } label: {
                            Chip(text: "Все", color: DS.ink, filled: statusFilter == nil)
                        }.buttonStyle(PressStyle())
                        ForEach(ClientStatus.visible) { st in
                            Button { withAnimation(DS.Motion.tap) { statusFilter = st } } label: {
                                Chip(text: st.title, color: st.group.tint, filled: statusFilter == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }
                .scrollClipDisabled()

                if visible.isEmpty {
                    EmptyHint(systemImage: "person.2", text: "Клиентов в этом статусе нет.").card()
                }
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, client in
                    NavigationLink(value: client) {
                        AuroraRow(gamma: client.status == .active ? .goals : (client.status == .newLead ? .ideas : (client.status == .completed ? .money : .energy)), index: index) {
                            HStack(spacing: DS.s12) {
                                Text(String(client.name.prefix(1)).uppercased())
                                    .font(.system(.headline, weight: .bold))
                                    .frame(width: 44, height: 44)
                                    .background(.white.opacity(0.22), in: Circle())
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(client.name).font(.system(.headline, weight: .semibold))
                                    HStack(spacing: 6) {
                                        Chip(text: client.status.title, color: .white, onGlow: true)
                                        if !client.service.isEmpty { Chip(text: client.service, color: .white, onGlow: true) }
                                    }
                                }
                                Spacer()
                                if client.totalPaid > 0 {
                                    Text(client.totalPaid.formatted(.currency(code: "EUR").precision(.fractionLength(0))))
                                        .font(DS.number(15))
                                }
                            }
                        }
                    }
                    .buttonStyle(PressStyle())
                    .contextMenu {
                        Button("Удалить", systemImage: "trash", role: .destructive) {
                            modelContext.delete(client); try? modelContext.save()
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Client.self) { ClientDetailView(client: $0) }
        .sheet(isPresented: $isPresentingNewClient) { NavigationStack { ClientEditView(client: nil) } }
    }
}

private struct ClientDetailView: View {
    @Bindable var client: Client
    @Environment(\.modelContext) private var modelContext
    @State private var isPresentingNewPayment = false
    @State private var isEditing = false
    @State private var editingPayment: Payment?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(client.name).font(DS.title(28))
                    if !client.email.isEmpty { Label(client.email, systemImage: "envelope").font(.subheadline).foregroundStyle(DS.inkSoft) }
                    if !client.telegram.isEmpty { Label(client.telegram, systemImage: "paperplane").font(.subheadline).foregroundStyle(DS.inkSoft) }
                    FlowLayout(spacing: 6) {
                        ForEach(ClientStatus.visible) { st in
                            Button { withAnimation(DS.Motion.tap) { client.status = st; try? modelContext.save() } } label: {
                                Chip(text: st.title, color: st.group.tint, filled: client.status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }
                .card()

                if !client.request.isEmpty || !client.service.isEmpty || !client.source.isEmpty || client.nextContactDate != nil || client.startDate != nil {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        info("Услуга", client.service)
                        info("Откуда пришёл", client.source)
                        info("Запрос", client.request)
                        if let s = client.startDate {
                            info("Сотрудничество", s.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)) + (client.endDate.map { " — " + $0.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)) } ?? ""))
                        }
                        if let n = client.nextContactDate { info("Следующий контакт", n.formatted(.dateTime.locale(DS.ru).day().month(.wide))) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }

                if !client.tasks.isEmpty || !client.files.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        if !client.tasks.isEmpty {
                            Text("Задачи").font(.system(.headline, weight: .semibold))
                            ForEach(client.tasks.sorted { $0.createdAt < $1.createdAt }) { t in
                                Label(t.title, systemImage: t.status.group == .complete ? "checkmark.circle.fill" : "circle")
                                    .font(.subheadline).foregroundStyle(DS.ink)
                            }
                        }
                        if !client.files.isEmpty {
                            Text("Документы и файлы").font(.system(.headline, weight: .semibold)).padding(.top, 4)
                            ForEach(client.files) { f in
                                Label(f.name, systemImage: f.isDocument ? "doc.text" : "paperclip").font(.subheadline).foregroundStyle(DS.ink)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }

                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text("Оплаты").font(.system(.headline, weight: .semibold))
                        Spacer()
                        PillButton(title: "Добавить", systemImage: "plus") { isPresentingNewPayment = true }
                    }
                    ForEach(client.payments.sorted(by: { $0.date > $1.date })) { payment in
                        Button { editingPayment = payment } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(payment.displayTitle).font(.subheadline).foregroundStyle(DS.ink)
                                    HStack(spacing: 6) {
                                        Chip(text: payment.status.title, color: PaymentsView.tint(payment.status))
                                        if payment.isOverdue { Chip(text: "Просрочено", color: DS.red, filled: true, alert: true) }
                                    }
                                }
                                Spacer()
                                Text(payment.amount.formatted(.currency(code: "EUR"))).font(DS.number(15)).foregroundStyle(DS.ink)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Divider().overlay(DS.line)
                    HStack {
                        Text("Всего").foregroundStyle(DS.inkSoft)
                        Spacer()
                        Text(client.totalPaid.formatted(.currency(code: "EUR"))).font(DS.number(20))
                    }
                }
                .card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Изменить") { isEditing = true } } }
        .sheet(isPresented: $isEditing) { NavigationStack { ClientEditView(client: client) } }
        .sheet(isPresented: $isPresentingNewPayment) { NavigationStack { PaymentEditView(payment: nil, client: client) } }
        .sheet(item: $editingPayment) { payment in NavigationStack { PaymentEditView(payment: payment, client: client) } }
    }

    @ViewBuilder private func info(_ t: String, _ v: String) -> some View {
        if !v.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(t.uppercased()).font(.system(.caption2, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                Text(v).font(.subheadline)
            }
        }
    }
}

private struct ClientEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private let existingClient: Client?
    @State private var name = ""
    @State private var email = ""
    @State private var telegram = ""
    @State private var status: ClientStatus = .newLead
    @State private var request = ""
    @State private var service = ""
    @State private var source = ""
    @State private var hasStart = false
    @State private var start = Date.now
    @State private var hasEnd = false
    @State private var end = Date.now
    @State private var hasNext = false
    @State private var next = Date.now

    init(client: Client?) {
        self.existingClient = client
        _name = State(initialValue: client?.name ?? "")
        _email = State(initialValue: client?.email ?? "")
        _telegram = State(initialValue: client?.telegram ?? "")
        _status = State(initialValue: client?.status ?? .newLead)
        _request = State(initialValue: client?.request ?? "")
        _service = State(initialValue: client?.service ?? "")
        _source = State(initialValue: client?.source ?? "")
        _hasStart = State(initialValue: client?.startDate != nil)
        _start = State(initialValue: client?.startDate ?? .now)
        _hasEnd = State(initialValue: client?.endDate != nil)
        _end = State(initialValue: client?.endDate ?? .now)
        _hasNext = State(initialValue: client?.nextContactDate != nil)
        _next = State(initialValue: client?.nextContactDate ?? .now)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .money, icon: "person.fill", caption: "Клиент", title: name.isEmpty ? "Новый клиент" : name)
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Имя клиента", text: $name).font(DS.title(24))
                    Divider().overlay(DS.line)
                    TextField("Telegram", text: $telegram).textInputAutocapitalization(.never)
                    TextField("Email", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                }.card().appear(1)

                VStack(alignment: .leading, spacing: DS.s8) {
                    label("Статус")
                    FlowLayout(spacing: 6) {
                        ForEach(ClientStatus.visible) { st in
                            Button { withAnimation(DS.Motion.tap) { status = st } } label: {
                                Chip(text: st.title, color: st.group.tint, filled: status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }.card().appear(2)

                VStack(alignment: .leading, spacing: DS.s12) {
                    label("Услуга"); TextField("Что делаем для клиента", text: $service)
                    label("Откуда пришёл"); TextField("Источник", text: $source)
                    label("Запрос"); TextField("Чего хочет клиент", text: $request, axis: .vertical).lineLimit(1...6)
                }.card().appear(3)

                VStack(alignment: .leading, spacing: DS.s12) {
                    dateToggle("Начало сотрудничества", $hasStart, $start)
                    Divider().overlay(DS.line)
                    dateToggle("Конец сотрудничества", $hasEnd, $end)
                    Divider().overlay(DS.line)
                    dateToggle("Следующий контакт", $hasNext, $next)
                }.card().appear(4)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(existingClient == nil ? "Новый клиент" : "Клиент")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save).fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func label(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
    }

    private func dateToggle(_ t: String, _ on: Binding<Bool>, _ date: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Toggle(isOn: on.animation(DS.Motion.tap)) { label(t) }.tint(DS.accent)
            if on.wrappedValue { DatePicker("", selection: date, displayedComponents: .date).labelsHidden().tint(DS.accent) }
        }
    }

    private func save() {
        let client = existingClient ?? Client(name: name)
        client.name = name.trimmingCharacters(in: .whitespaces)
        client.email = email
        client.telegram = telegram
        client.status = status
        client.request = request
        client.service = service
        client.source = source
        client.startDate = hasStart ? start : nil
        client.endDate = hasEnd ? end : nil
        client.nextContactDate = hasNext ? next : nil
        if existingClient == nil { modelContext.insert(client) }
        try? modelContext.save()
        NotificationManager.shared.scheduleClientContact(id: client.id, name: client.name, date: client.nextContactDate)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Клиент сохранён", icon: "person.fill")
        dismiss()
    }
}

#Preview {
    CRMView()
        .modelContainer(PreviewData.container)
}
