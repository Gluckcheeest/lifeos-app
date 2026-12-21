import SwiftUI
import SwiftData

/// Дела по питомцам на сегодня: напоминания к сроку и невыполненные пункты режима.
struct PetTodayItem: Identifiable {
    let id: UUID
    let pet: Pet
    let record: PetRecord
    let isRoutine: Bool
    let time: Date
    let overdue: Bool

    var title: String { record.title.isEmpty ? record.kindValue.single : record.title }
}

enum PetToday {
    static let dueKinds: Set<String> = [
        PetKind.reminder.rawValue, PetKind.vaccine.rawValue, PetKind.parasite.rawValue,
        PetKind.visit.rawValue, PetKind.care.rawValue
    ]

    static func items(pets: [Pet], records: [PetRecord], now: Date = .now) -> [PetTodayItem] {
        let cal = Calendar.current
        let startOfDay = cal.startOfDay(for: now)
        let endOfDay = cal.date(byAdding: .day, value: 1, to: startOfDay) ?? now
        var result: [PetTodayItem] = []
        for pet in pets {
            let mine = records.filter { $0.petID == pet.id }
            for r in mine {
                if dueKinds.contains(r.kind), let due = r.dueDate, due < endOfDay {
                    result.append(PetTodayItem(id: r.id, pet: pet, record: r, isRoutine: false, time: due, overdue: due < startOfDay))
                } else if r.kind == PetKind.routine.rawValue, r.occurs(on: now) {
                    if r.category == "Прогулка" && !pet.walksOutside { continue }
                    if PetCareLogic.log(for: r, on: now, in: mine) != nil { continue }
                    let at = PetClock.date(PetClock.hm(r.date), on: now)
                    result.append(PetTodayItem(id: r.id, pet: pet, record: r, isRoutine: true, time: at, overdue: false))
                }
            }
        }
        return result.sorted { $0.time < $1.time }
    }
}

/// Карточка «Питомцы сегодня» на главном экране.
struct PetTodayCard: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Pet.sortOrder) private var pets: [Pet]
    @Query private var records: [PetRecord]
    @State private var tick = 0

    private var items: [PetTodayItem] { PetToday.items(pets: pets, records: records) }

    var body: some View {
        let list = items
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: DS.s12) {
                SectionHeader("Питомцы", subtitle: "\(list.count) \(PetStore.plural(list.count, "дело", "дела", "дел"))")
                VStack(spacing: 0) {
                    ForEach(Array(list.prefix(6))) { item in
                        row(item, showPet: pets.count > 1)
                        Divider().overlay(DS.line)
                    }
                    if list.count > 6 {
                        Text("и ещё \(list.count - 6)").font(.caption).foregroundStyle(DS.inkSoft).padding(.vertical, 10)
                    }
                }
                .padding(.horizontal, DS.s16)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
            }
            .sensoryFeedback(.success, trigger: tick)
        }
    }

    private func row(_ item: PetTodayItem, showPet: Bool) -> some View {
        HStack(spacing: DS.s12) {
            Button { complete(item) } label: {
                Image(systemName: "circle").font(.system(size: 24)).foregroundStyle(DS.inkSoft)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(1)
                Text(subtitle(item, showPet: showPet)).font(.caption).foregroundStyle(item.overdue ? DS.red : DS.inkSoft).lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(item.pet.emoji)
        }
        .padding(.vertical, 10)
    }

    private func subtitle(_ item: PetTodayItem, showPet: Bool) -> String {
        var parts: [String] = []
        if showPet { parts.append(item.pet.name) }
        if item.overdue {
            parts.append("просрочено · " + item.time.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)))
        } else {
            parts.append(PetClock.hm(item.time))
        }
        return parts.joined(separator: " · ")
    }

    private func complete(_ item: PetTodayItem) {
        withAnimation(DS.Motion.move) {
            if item.isRoutine {
                let mine = records.filter { $0.petID == item.pet.id }
                PetCareLogic.toggle(item.record, pet: item.pet, day: .now, records: mine, context: modelContext)
            } else if item.record.kind == PetKind.reminder.rawValue {
                PetReminderActions.complete(item.record, pet: item.pet, context: modelContext)
            } else {
                item.record.isDone = true
                item.record.date = .now
                try? modelContext.save()
            }
        }
        tick += 1
    }
}
