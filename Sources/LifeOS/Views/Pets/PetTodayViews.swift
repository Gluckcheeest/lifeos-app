import SwiftUI
import SwiftData

/// Дела по питомцам на сегодня: напоминания к сроку и невыполненные пункты режима.
struct PetTodayItem: Identifiable {
    let pet: Pet
    let record: PetRecord
    let isRoutine: Bool
    let time: Date
    let overdue: Bool
    /// Время приёма для курса лечения («HH:mm»).
    var intake: String? = nil

    var id: String { record.id.uuidString + "|" + (intake ?? "") }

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
                    result.append(PetTodayItem(pet: pet, record: r, isRoutine: false, time: due, overdue: due < startOfDay))
                } else if r.kind == PetKind.routine.rawValue, r.occurs(on: now) {
                    if r.category == "Прогулка" && !pet.walksOutside { continue }
                    if PetCareLogic.log(for: r, on: now, in: mine) != nil { continue }
                    let at = PetClock.date(PetClock.hm(r.date), on: now)
                    result.append(PetTodayItem(pet: pet, record: r, isRoutine: true, time: at, overdue: false))
                } else if r.kind == PetKind.medication.rawValue, r.isScheduledCourse, r.courseIsActive, r.courseOccurs(on: now) {
                    for t in r.tags {
                        let key = r.id.uuidString + "|" + t
                        let taken = mine.contains {
                            $0.kind == PetKind.courseLog.rawValue && $0.extra == key && cal.isDate($0.date, inSameDayAs: now)
                        }
                        if taken { continue }
                        let at = PetClock.date(t, on: now)
                        result.append(PetTodayItem(pet: pet, record: r, isRoutine: false, time: at, overdue: false, intake: t))
                    }
                }
            }
        }
        return result.sorted { $0.time < $1.time }
    }
}

extension PetToday {
    /// Отмечает дело выполненным: приём лекарства, пункт режима или напоминание.
    @MainActor
    static func complete(_ item: PetTodayItem, records: [PetRecord], context: ModelContext) {
        if let t = item.intake {
            let log = PetRecord(petID: item.pet.id, kind: PetKind.courseLog.rawValue, date: Date.now)
            log.extra = item.record.id.uuidString + "|" + t
            log.title = item.record.title
            context.insert(log)
            try? context.save()
            FlightCenter.shared.fire(item.record.title + ": приём отмечен", icon: "checkmark")
        } else if item.isRoutine {
            let mine = records.filter { $0.petID == item.pet.id }
            PetCareLogic.toggle(item.record, pet: item.pet, day: .now, records: mine, context: context)
        } else if item.record.kind == PetKind.reminder.rawValue {
            PetReminderActions.complete(item.record, pet: item.pet, context: context)
        } else {
            item.record.isDone = true
            item.record.date = .now
            try? context.save()
        }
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
            parts.append(item.intake != nil ? "приём лекарства · " + PetClock.hm(item.time) : PetClock.hm(item.time))
        }
        return parts.joined(separator: " · ")
    }

    private func complete(_ item: PetTodayItem) {
        withAnimation(DS.Motion.move) {
            PetToday.complete(item, records: records, context: modelContext)
        }
        tick += 1
    }
}
