import SwiftUI
import SwiftData

/// "Клиенты / CRM" (ТЗ §4.4) — optional module, only reachable when the
/// "Показывать CRM" toggle in Settings is on.
struct CRMView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Client.name) private var clients: [Client]
    @State private var isPresentingNewClient = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(clients) { client in
                    NavigationLink(value: client) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(client.name).font(.headline)
                            HStack {
                                Text(client.status.title)
                                    .font(.caption)
                                    .foregroundStyle(client.status.group.color)
                                if client.totalPaid > 0 {
                                    Text("· \(client.totalPaid.formatted(.currency(code: "EUR")))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .onDelete(perform: deleteClients)
            }
            .navigationTitle("CRM")
            .navigationDestination(for: Client.self) { client in
                ClientDetailView(client: client)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { isPresentingNewClient = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewClient) {
                NavigationStack {
                    ClientEditView(client: nil)
                }
            }
        }
    }

    private func deleteClients(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(clients[index])
        }
        try? modelContext.save()
    }
}

private struct ClientDetailView: View {
    @Bindable var client: Client
    @Environment(\.modelContext) private var modelContext
    @State private var isPresentingNewPayment = false
    @State private var newPaymentAmount = ""

    var body: some View {
        Form {
            Section("Клиент") {
                Text(client.email.isEmpty ? "Нет email" : client.email)
                Text(client.telegram.isEmpty ? "Нет Telegram" : client.telegram)
                Picker("Статус", selection: $client.status) {
                    ForEach(ClientStatus.allCases) { Text($0.title).tag($0) }
                }
            }
            if !client.request.isEmpty {
                Section("Запрос") { Text(client.request) }
            }
            Section("Оплаты") {
                ForEach(client.payments.sorted(by: { $0.date > $1.date })) { payment in
                    HStack {
                        Text(payment.note.isEmpty ? "Оплата" : payment.note)
                        Spacer()
                        Text(payment.amount.formatted(.currency(code: "EUR")))
                    }
                }
                Button("Добавить оплату") { isPresentingNewPayment = true }
                HStack {
                    Text("Всего")
                    Spacer()
                    Text(client.totalPaid.formatted(.currency(code: "EUR"))).bold()
                }
            }
        }
        .navigationTitle(client.name)
        .alert("Новая оплата", isPresented: $isPresentingNewPayment) {
            TextField("Сумма (EUR)", text: $newPaymentAmount)
                .keyboardType(.decimalPad)
            Button("Отмена", role: .cancel) { newPaymentAmount = "" }
            Button("Добавить", action: addPayment)
        }
    }

    private func addPayment() {
        guard let amount = Double(newPaymentAmount.replacingOccurrences(of: ",", with: ".")) else { return }
        let payment = Payment(amount: amount, client: client)
        modelContext.insert(payment)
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
