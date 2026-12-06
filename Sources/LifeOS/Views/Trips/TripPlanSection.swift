import SwiftUI
import SwiftData

/// План поездки: обложка, бюджет по статьям, что взять, места, заведения, маршрут по дням.
struct TripPlanSection: View {
    @Bindable var trip: Trip
    @Environment(\.modelContext) private var modelContext

    private static let defaultBudget = ["Жильё", "Билеты / дорога", "Рестораны", "Развлечения", "Покупки"]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            cover
            budget
            checklist("Что взять: вещи", $trip.packThings)
            checklist("Что взять: документы", $trip.packDocs)
            TextArea(title: "Список мест", text: $trip.placesText, minHeight: 70).card()
            TextArea(title: "Список заведений", text: $trip.venuesText, minHeight: 70).card()
            itinerary
        }
        .onDisappear { try? modelContext.save() }
    }

    private var cover: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            if let data = trip.coverData {
                CoverImage(data: data, height: 150).clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
            }
            CoverPicker(data: $trip.coverData) {
                Label(trip.coverData == nil ? "Добавить обложку" : "Сменить обложку", systemImage: "photo").font(.subheadline)
            }
            TextField("Ссылка на билеты", text: $trip.ticketsURLString)
                .textInputAutocapitalization(.never).keyboardType(.URL).font(.subheadline)
        }
        .card()
    }

    private func lineParts(_ line: String) -> (String, String) {
        let parts = line.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        return (String(parts.first ?? ""), parts.count > 1 ? String(parts[1]) : "")
    }

    private var total: Double {
        trip.budgetLines.reduce(0) { $0 + (Double(lineParts($1).1.replacingOccurrences(of: ",", with: ".")) ?? 0) }
    }

    private var budget: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text("Бюджет").font(.system(.headline, weight: .semibold))
            if trip.budgetLines.isEmpty {
                Button("Добавить статьи") { trip.budgetLines = Self.defaultBudget.map { $0 + "|" } }
                    .font(.subheadline)
            }
            ForEach(trip.budgetLines.indices, id: \.self) { i in
                HStack {
                    Text(lineParts(trip.budgetLines[i]).0).foregroundStyle(DS.ink)
                    Spacer()
                    TextField("0", text: amountBinding(i)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
                }
            }
            if !trip.budgetLines.isEmpty {
                Divider()
                HStack {
                    Text("Разом").font(.system(.subheadline, weight: .bold))
                    Spacer()
                    Text(total.formatted(.number.precision(.fractionLength(0)))).font(DS.number(16))
                }
            }
        }
        .card()
    }

    private func amountBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: { lineParts(trip.budgetLines[i]).1 },
            set: { trip.budgetLines[i] = lineParts(trip.budgetLines[i]).0 + "|" + $0 }
        )
    }

    private func checklist(_ title: String, _ list: Binding<[String]>) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title).font(.system(.headline, weight: .semibold))
            ForEach(list.wrappedValue.indices, id: \.self) { i in
                HStack(spacing: DS.s12) {
                    Button {
                        var l = list.wrappedValue
                        let p = lineParts(l[i])
                        l[i] = (p.0 == "1" ? "0" : "1") + "|" + p.1
                        list.wrappedValue = l
                    } label: {
                        Image(systemName: lineParts(list.wrappedValue[i]).0 == "1" ? "checkmark.square.fill" : "square")
                            .foregroundStyle(lineParts(list.wrappedValue[i]).0 == "1" ? DS.green : DS.inkSoft)
                    }
                    .buttonStyle(.plain)
                    Text(lineParts(list.wrappedValue[i]).1)
                }
            }
            AddLineField(placeholder: "Добавить") { text in list.wrappedValue.append("0|" + text) }
        }
        .card()
    }

    private var itinerary: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Маршрут по дням").font(.system(.headline, weight: .semibold))
            ForEach(0..<dayCount, id: \.self) { i in
                TextArea(title: i == 0 ? "Дорога" : "День \(i)", text: answerBinding($trip.itinerary, i, count: dayCount), minHeight: 60, caps: false)
            }
            Button("Добавить день") { trip.itinerary = padded() + [""] }.font(.subheadline)
        }
        .card()
    }

    private var dayCount: Int { max(trip.itinerary.count, 4) }
    private func padded() -> [String] {
        var l = trip.itinerary
        while l.count < 4 { l.append("") }
        return l
    }
}

struct AddLineField: View {
    let placeholder: String
    let onAdd: (String) -> Void
    @State private var text = ""
    var body: some View {
        HStack {
            Image(systemName: "plus").foregroundStyle(DS.inkSoft)
            TextField(placeholder, text: $text).submitLabel(.done).onSubmit {
                let t = text.trimmingCharacters(in: .whitespaces)
                guard !t.isEmpty else { return }
                onAdd(t); text = ""
            }
        }
    }
}
