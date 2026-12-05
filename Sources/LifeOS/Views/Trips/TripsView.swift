import SwiftUI
import SwiftData

/// "Путешествия" (ТЗ §4.5) — trip cards with a countdown to departure and
/// trip-prep tasks.
struct TripsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Trip.startDate) private var trips: [Trip]
    @State private var isPresentingNewTrip = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(trips) { trip in
                    NavigationLink(value: trip) {
                        TripRow(trip: trip)
                    }
                }
                .onDelete(perform: deleteTrips)
            }
            .navigationTitle("Путешествия")
            .navigationDestination(for: Trip.self) { trip in
                TripDetailView(trip: trip)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { isPresentingNewTrip = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewTrip) {
                NavigationStack {
                    TripEditView(trip: nil)
                }
            }
        }
    }

    private func deleteTrips(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(trips[index])
        }
        try? modelContext.save()
    }
}

private struct TripRow: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(trip.title).font(.headline)
            if !trip.countries.isEmpty {
                Text(trip.countries).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text(trip.status.title)
                    .font(.caption)
                    .foregroundStyle(trip.status.group.color)
                if let days = trip.daysUntilStart, days >= 0 {
                    Text("· через \(days) дн.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct TripDetailView: View {
    @Bindable var trip: Trip
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Form {
            Section("Поездка") {
                Text(trip.countries)
                Picker("Статус", selection: $trip.status) {
                    ForEach(TripStatus.allCases) { Text($0.title).tag($0) }
                }
                if let budget = trip.budget {
                    Text("Бюджет: \(budget.formatted(.currency(code: "EUR")))")
                }
                if let url = trip.bookingURL {
                    Link("Бронирование", destination: url)
                }
            }
            Section("Задачи / сборы") {
                ForEach(trip.tasks) { task in
                    Text(task.title)
                }
                Button("Добавить задачу", action: addTask)
            }
        }
        .navigationTitle(trip.title)
    }

    private func addTask() {
        let task = TaskItem(title: "Новая задача", trip: trip)
        modelContext.insert(task)
        try? modelContext.save()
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
