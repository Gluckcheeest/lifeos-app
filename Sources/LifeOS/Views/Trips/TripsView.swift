import SwiftUI
import SwiftData

/// «Путешествия»: карточки поездок с обратным отсчётом и сборами.
struct TripsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Trip.startDate) private var trips: [Trip]
    @State private var isPresentingNewTrip = false

    private var upcoming: [Trip] {
        trips.filter { ($0.startDate ?? .distantPast) >= Calendar.current.startOfDay(for: .now) }
            .sorted { ($0.startDate ?? .distantFuture) < ($1.startDate ?? .distantFuture) }
    }

    private var headerSubtitle: String {
        if let next = upcoming.first {
            let n = upcoming.count
            return "Впереди \(n) · ближайшая: \(next.title)"
        }
        return trips.isEmpty ? "Пока пусто" : "\(trips.count) в архиве"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Путешествия", subtitle: headerSubtitle) {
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
                Text(trip.title).font(.system(.headline, weight: .semibold)).foregroundStyle(.white).multilineTextAlignment(.leading)
                if !trip.countries.isEmpty {
                    Label(trip.countries, systemImage: "mappin.and.ellipse").font(.footnote).foregroundStyle(.white.opacity(0.85))
                }
                HStack(spacing: 6) {
                    Chip(text: trip.status.title, color: .white, onGlow: true)
                    if let budget = trip.budget { Chip(text: budget.formatted(.currency(code: "EUR").precision(.fractionLength(0))), color: .white, onGlow: true) }
                    if !trip.tasks.isEmpty {
                        let done = trip.tasks.filter { $0.status.group == .complete }.count
                        Chip(text: "Сборы \(done)/\(trip.tasks.count)", color: .white, onGlow: true)
                    }
                }
            }
            Spacer(minLength: 0)
            if let days = trip.daysUntilStart, days >= 0 {
                VStack(spacing: 0) {
                    Text("\(days)").font(DS.number(34)).foregroundStyle(.white)
                    Text("дн.").font(.caption).foregroundStyle(.white.opacity(0.85))
                }
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .glowTile(.trips, tl: 30, tr: 30, br: 30, bl: 14)
        .background {
            if let data = trip.coverData {
                CoverImage(data: data, height: 140)
                    .overlay(LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
        }
    }
}

private struct TripDetailView: View {
    @Bindable var trip: Trip
    @Environment(\.modelContext) private var modelContext
    @State private var newTask = ""
    @State private var isEditing = false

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
                    if let b = trip.budget { Label(b.formatted(.currency(code: "EUR").precision(.fractionLength(0))), systemImage: "eurosign.circle").font(.subheadline).foregroundStyle(DS.inkSoft) }
                    if let url = trip.bookingURL { Link(destination: url) { Label("Бронирование", systemImage: "link") }.font(.subheadline) }
                }
                .card()

                TripPlanSection(trip: trip)

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text("Сборы и задачи").font(.system(.headline, weight: .semibold))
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
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Изменить") { isEditing = true } } }
        .sheet(isPresented: $isEditing) { NavigationStack { TripEditView(trip: trip) } }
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
            withAnimation(DS.Motion.tap) { task.toggleDone(in: modelContext) }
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
    @State private var endDate = Date.now
    @State private var hasEndDate = false
    @State private var budgetText = ""
    @State private var booking = ""

    init(trip: Trip?) {
        self.existingTrip = trip
        _title = State(initialValue: trip?.title ?? "")
        _countries = State(initialValue: trip?.countries ?? "")
        _status = State(initialValue: trip?.status ?? .upcoming)
        _startDate = State(initialValue: trip?.startDate ?? .now)
        _hasStartDate = State(initialValue: trip?.startDate != nil)
        _endDate = State(initialValue: trip?.endDate ?? trip?.startDate ?? .now)
        _hasEndDate = State(initialValue: trip?.endDate != nil)
        _budgetText = State(initialValue: trip?.budget.map { String(Int($0)) } ?? "")
        _booking = State(initialValue: trip?.bookingURLString ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Название поездки", text: $title).font(DS.title(24))
                    Divider().overlay(DS.line)
                    TextField("Страны и города", text: $countries)
                }.card()

                VStack(alignment: .leading, spacing: DS.s8) {
                    FlowLayout(spacing: 6) {
                        ForEach(TripStatus.allCases) { st in
                            Button { withAnimation(DS.Motion.tap) { status = st } } label: {
                                Chip(text: st.title, color: st.group.tint, filled: status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }.card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    Toggle(isOn: $hasStartDate.animation(DS.Motion.tap)) { label("Начало") }.tint(DS.accent)
                    if hasStartDate { DatePicker("", selection: $startDate, displayedComponents: .date).labelsHidden().tint(DS.accent) }
                    Divider().overlay(DS.line)
                    Toggle(isOn: $hasEndDate.animation(DS.Motion.tap)) { label("Конец") }.tint(DS.accent)
                    if hasEndDate { DatePicker("", selection: $endDate, in: startDate..., displayedComponents: .date).labelsHidden().tint(DS.accent) }
                }.card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    label("Бюджет, EUR"); TextField("0", text: $budgetText).keyboardType(.numberPad).font(DS.number(20))
                    Divider().overlay(DS.line)
                    label("Ссылка на бронь"); TextField("https://", text: $booking).keyboardType(.URL).textInputAutocapitalization(.never)
                }.card()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationTitle(existingTrip == nil ? "Новая поездка" : "Поездка")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save).fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func label(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
    }

    private func save() {
        let trip = existingTrip ?? Trip(title: title)
        trip.title = title.trimmingCharacters(in: .whitespaces)
        trip.countries = countries
        trip.status = status
        trip.startDate = hasStartDate ? startDate : nil
        trip.endDate = hasEndDate ? endDate : nil
        trip.budget = Double(budgetText.replacingOccurrences(of: ",", with: "."))
        trip.bookingURLString = booking.isEmpty ? nil : booking
        if existingTrip == nil { modelContext.insert(trip) }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    TripsView()
        .modelContainer(PreviewData.container)
}
