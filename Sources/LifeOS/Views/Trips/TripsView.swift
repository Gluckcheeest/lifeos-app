import SwiftUI
import SwiftData

/// «Путешествия»: карточки поездок с обратным отсчётом и сборами.
struct TripsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Trip.startDate) private var trips: [Trip]
    @State private var isPresentingNewTrip = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Путешествия", subtitle: "\(trips.count) поездок") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewTrip = true }
                }
                if trips.isEmpty {
                    EmptyHint(systemImage: "airplane", text: "Поездок пока нет. Добавь первую — появится отсчёт и список сборов.").card()
                }
                ForEach(trips) { trip in
                    NavigationLink(value: trip) { TripCard(trip: trip) }
                        .buttonStyle(PressStyle())
                        .contextMenu {
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                modelContext.delete(trip); try? modelContext.save()
                            }
                        }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Trip.self) { TripDetailView(trip: $0) }
        .sheet(isPresented: $isPresentingNewTrip) {
            NavigationStack { TripEditView(trip: nil) }
        }
    }
}

private struct TripCard: View {
    let trip: Trip

    var body: some View {
        HStack(alignment: .center, spacing: DS.s16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(trip.title).font(.system(.headline, design: .serif)).foregroundStyle(DS.ink).multilineTextAlignment(.leading)
                if !trip.countries.isEmpty {
                    Label(trip.countries, systemImage: "mappin.and.ellipse").font(.footnote).foregroundStyle(DS.inkSoft)
                }
                HStack(spacing: 6) {
                    Chip(text: trip.status.title, color: trip.status.group.tint)
                    if let budget = trip.budget { Chip(text: budget.formatted(.currency(code: "EUR").precision(.fractionLength(0))), color: DS.brown) }
                    if !trip.tasks.isEmpty {
                        let done = trip.tasks.filter { $0.status.group == .complete }.count
                        Chip(text: "Сборы \(done)/\(trip.tasks.count)", color: DS.blue)
                    }
                }
            }
            Spacer(minLength: 0)
            if let days = trip.daysUntilStart, days >= 0 {
                VStack(spacing: 0) {
                    Text("\(days)").font(DS.number(34)).foregroundStyle(DS.accent)
                    Text("дн.").font(.caption).foregroundStyle(DS.inkSoft)
                }
            }
        }
        .card()
    }
}

private struct TripDetailView: View {
    @Bindable var trip: Trip
    @Environment(\.modelContext) private var modelContext
    @State private var newTask = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    Text(trip.title).font(DS.title(28))
                    if !trip.countries.isEmpty { Text(trip.countries).foregroundStyle(DS.inkSoft) }
                    if let start = trip.startDate {
                        Label(start.formatted(.dateTime.locale(DS.ru).day().month(.wide).year()) + (trip.endDate.map { " — " + $0.formatted(.dateTime.locale(DS.ru).day().month(.wide)) } ?? ""), systemImage: "calendar")
                            .font(.subheadline).foregroundStyle(DS.inkSoft)
                    }
                    HStack(spacing: 6) {
                        ForEach(TripStatus.allCases) { s in
                            Button { withAnimation(DS.Motion.tap) { trip.status = s; try? modelContext.save() } } label: {
                                Chip(text: s.title, color: s.group.tint, filled: trip.status == s)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    if let url = trip.bookingURL { Link(destination: url) { Label("Бронирование", systemImage: "link") }.font(.subheadline) }
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text("Сборы и задачи").font(.system(.headline, design: .serif))
                    ForEach(trip.tasks.sorted { $0.createdAt < $1.createdAt }) { task in
                        TripTaskRow(task: task)
                    }
                    HStack {
                        Image(systemName: "plus").foregroundStyle(DS.inkSoft)
                        TextField("Добавить в сборы", text: $newTask).submitLabel(.done).onSubmit(addTask)
                    }
                }
                .card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func addTask() {
        let text = newTask.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        modelContext.insert(TaskItem(title: text, trip: trip))
        try? modelContext.save()
        newTask = ""
    }
}

private struct TripTaskRow: View {
    @Bindable var task: TaskItem
    @Environment(\.modelContext) private var modelContext
    var body: some View {
        Button {
            withAnimation(DS.Motion.tap) { task.status = task.status.group == .complete ? .notStarted : .complete }
            try? modelContext.save()
        } label: {
            HStack(spacing: DS.s12) {
                Image(systemName: task.status.group == .complete ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.status.group == .complete ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
                Text(task.title).foregroundStyle(DS.ink).strikethrough(task.status.group == .complete)
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

private struct TripEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private let existingTrip: Trip?
    @State private var title = ""
    @State private var countries = ""
    @State private var status: TripStatus = .upcoming
    @State private var startDate = Date.now
    @State private var hasStartDate = false
    @State private var budgetText = ""

    init(trip: Trip?) {
        self.existingTrip = trip
        _title = State(initialValue: trip?.title ?? "")
        _countries = State(initialValue: trip?.countries ?? "")
        _status = State(initialValue: trip?.status ?? .upcoming)
        _startDate = State(initialValue: trip?.startDate ?? .now)
        _hasStartDate = State(initialValue: trip?.startDate != nil)
        _budgetText = State(initialValue: trip?.budget.map { String($0) } ?? "")
    }

    var body: some View {
        Form {
            TextField("Название", text: $title)
            TextField("Страны", text: $countries)
            Picker("Статус", selection: $status) {
                ForEach(TripStatus.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Есть дата начала", isOn: $hasStartDate)
            if hasStartDate {
                DatePicker("Дата начала", selection: $startDate, displayedComponents: .date)
            }
            TextField("Бюджет (EUR)", text: $budgetText)
                .keyboardType(.decimalPad)
        }
        .navigationTitle(existingTrip == nil ? "Новая поездка" : "Поездка")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let trip = existingTrip ?? Trip(title: title)
        trip.title = title
        trip.countries = countries
        trip.status = status
        trip.startDate = hasStartDate ? startDate : nil
        trip.budget = Double(budgetText.replacingOccurrences(of: ",", with: "."))

        if existingTrip == nil {
            modelContext.insert(trip)
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    TripsView()
        .modelContainer(PreviewData.container)
}
