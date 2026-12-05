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
                VStack(alignment: .leading, spacing: 4) {
                    Text("Всего получено").font(.footnote).foregroundStyle(DS.inkSoft)
                    Text(total.formatted(.currency(code: "EUR").precision(.fractionLength(0))))
                        .font(DS.number(36)).contentTransition(.numericText(value: total))
                }
                .card()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s8) {
                        Button { withAnimation(DS.Motion.tap) { statusFilter = nil } } label: {
                            Chip(text: "Все", color: DS.ink, filled: statusFilter == nil)
                        }.buttonStyle(PressStyle())
                        ForEach(ClientStatus.allCases) { st in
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
                ForEach(visible) { client in
                    NavigationLink(value: client) {
                        HStack(spacing: DS.s12) {
                            Text(String(client.name.prefix(1)).uppercased())
                                .font(.system(.headline, design: .serif))
                                .frame(width: 44, height: 44)
                                .background(client.status.group.tint.opacity(0.2), in: Circle())
                                .foregroundStyle(DS.ink)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(client.name).font(.system(.headline, design: .serif)).foregroundStyle(DS.ink)
                                HStack(spacing: 6) {
                                    Chip(text: client.status.title, color: client.status.group.tint)
                                    if !client.service.isEmpty { Chip(text: client.service, color: DS.inkSoft) }
                                }
                            }
                            Spacer()
                            if client.totalPaid > 0 {
                                Text(client.totalPaid.formatted(.currency(code: "EUR").precision(.fractionLength(0))))
                                    .font(DS.number(15)).foregroundStyle(DS.ink)
                            }
                        }
                        .card()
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
    @State private var newPaymentAmount = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(client.name).font(DS.title(28))
                    if !client.email.isEmpty { Label(client.email, systemImage: "envelope").font(.subheadline).foregroundStyle(DS.inkSoft) }
                    if !client.telegram.isEmpty { Label(client.telegram, systemImage: "paperplane").font(.subheadline).foregroundStyle(DS.inkSoft) }
                    FlowLayout(spacing: 6) {
                        ForEach(ClientStatus.allCases) { st in
                            Button { withAnimation(DS.Motion.tap) { client.status = st; try? modelContext.save() } } label: {
                                Chip(text: st.title, color: st.group.tint, filled: client.status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }
                .card()

                if !client.request.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Запрос").font(.system(.headline, design: .serif))
                        Text(client.request).font(.subheadline).foregroundStyle(DS.inkSoft)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text("Оплаты").font(.system(.headline, design: .serif))
                        Spacer()
                        PillButton(title: "Добавить", systemImage: "plus") { isPresentingNewPayment = true }
                    }
                    ForEach(client.payments.sorted(by: { $0.date > $1.date })) { payment in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(payment.note.isEmpty ? "Оплата" : payment.note).font(.subheadline)
                                Text(payment.date.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated).year())).font(.caption).foregroundStyle(DS.inkSoft)
                            }
                            Spacer()
                            Text(payment.amount.formatted(.currency(code: "EUR"))).font(DS.number(15))
                        }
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
        .alert("Новая оплата", isPresented: $isPresentingNewPayment) {
            TextField("Сумма (EUR)", text: $newPaymentAmount).keyboardType(.decimalPad)
            Button("Отмена", role: .cancel) { newPaymentAmount = "" }
            Button("Добавить", action: addPayment)
        }
    }

    private func addPayment() {
        guard let amount = Double(newPaymentAmount.replacingOccurrences(of: ",", with: ".")) else { return }
        modelContext.insert(Payment(amount: amount, client: client))
        try? modelContext.save()
        newPaymentAmount = ""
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

    init(client: Client?) {
        self.existingClient = client
        _name = State(initialValue: client?.name ?? "")
        _email = State(initialValue: client?.email ?? "")
        _telegram = State(initialValue: client?.telegram ?? "")
        _status = State(initialValue: client?.status ?? .newLead)
        _request = State(initialValue: client?.request ?? "")
    }

    var body: some View {
        Form {
            TextField("Имя клиента", text: $name)
            TextField("Email", text: $email)
            TextField("Telegram", text: $telegram)
            Picker("Статус", selection: $status) {
                ForEach(ClientStatus.allCases) { Text($0.title).tag($0) }
            }
            TextField("Запрос", text: $request, axis: .vertical)
        }
        .navigationTitle(existingClient == nil ? "Новый клиент" : "Клиент")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let client = existingClient ?? Client(name: name)
        client.name = name
        client.email = email
        client.telegram = telegram
        client.status = status
        client.request = request

        if existingClient == nil {
            modelContext.insert(client)
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    CRMView()
        .modelContainer(PreviewData.container)
}
