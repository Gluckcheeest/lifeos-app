import SwiftUI
import SwiftData

/// Раздел «Питомцы»: переключатель питомцев и вкладки.
struct PetsHomeView: View {
    @Query(sort: \Pet.sortOrder) private var pets: [Pet]
    @AppStorage("activePetID") private var activeID = ""
    @State private var newPet = false

    private var active: Pet? { pets.first { $0.id.uuidString == activeID } ?? pets.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                PetBackButton()
                ScreenHeader(title: "Питомцы", subtitle: "Здоровье, рутина, паспорт") {
                    CircleIconButton(systemImage: "plus") { newPet = true }
                }
                if pets.count > 1 { switcher }
                if let pet = active {
                    PetDashboard(pet: pet, pets: pets).id(pet.id)
                } else {
                    emptyState
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: PetListRoute.self) { route in
            if let pet = pets.first(where: { $0.id == route.petID }) {
                if route.kind == "calendar" {
                    PetCalendarView(pet: pet).warmScreen()
                } else if route.kind == "timeline" {
                    PetTimelineView(pet: pet).warmScreen()
                } else if let kind = PetKind(rawValue: route.kind) {
                    PetRecordListView(pet: pet, kind: kind).warmScreen()
                }
            }
        }
        .sheet(isPresented: $newPet) { NavigationStack { PetEditView(pet: nil, nextOrder: (pets.last?.sortOrder ?? -1) + 1) } }
    }

    private var switcher: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(pets) { p in
                    Button { withAnimation(DS.Motion.tap) { activeID = p.id.uuidString } } label: {
                        HStack(spacing: 8) {
                            PetAvatar(pet: p, size: 28)
                            Text(p.name).font(.system(.footnote, weight: .semibold))
                        }
                        .foregroundStyle(p.id == active?.id ? DS.onLime : DS.ink)
                        .padding(.leading, 6).padding(.trailing, 14).padding(.vertical, 6)
                        .background { chipBackground(p.id == active?.id) }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: activeID)
    }

    @ViewBuilder
    private func chipBackground(_ on: Bool) -> some View {
        if on { Capsule().fill(DS.lime) } else {
            Capsule().fill(.ultraThinMaterial).overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
        }
    }

    private var emptyState: some View {
        VStack(spacing: DS.s16) {
            Text("🐾").font(.system(size: 54))
            Text("Добавь первого питомца").font(.system(.title3, weight: .bold))
            Text("Вес, прививки, обработки, визиты, рутина и паспорт в одном месте.")
                .font(.subheadline).foregroundStyle(DS.inkSoft).multilineTextAlignment(.center)
            PillButton(title: "Добавить питомца", systemImage: "plus") { newPet = true }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s32)
    }
}

/// Содержимое выбранного питомца: шапка, вкладки.
struct PetDashboard: View {
    let pet: Pet
    let pets: [Pet]
    @Environment(\.modelContext) private var modelContext
    @Query private var records: [PetRecord]
    @State private var tab = 0
    @State private var addKind: PetKind?
    @State private var preset: String?
    @State private var editing: PetRecord?
    @State private var editPet = false

    init(pet: Pet, pets: [Pet]) {
        self.pet = pet
        self.pets = pets
        let pid = pet.id
        _records = Query(filter: #Predicate<PetRecord> { $0.petID == pid }, sort: \PetRecord.date, order: .reverse)
    }

    private func list(_ kind: PetKind) -> [PetRecord] { records.filter { $0.kind == kind.rawValue } }
    private var lastWeight: PetRecord? { list(.weight).first }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            hero
            AuroraSegmented(selection: $tab, items: [(0, "Сегодня"), (1, "Рутина"), (2, "Здоровье"), (3, "Паспорт")])
            switch tab {
            case 0: todayTab
            case 1: PetRoutineTab(pet: pet, records: records, onAdd: { k, p in preset = p; addKind = k }, onEdit: { editing = $0 })
            case 2: healthTab
            default: passportTab
            }
        }
        .sheet(item: $addKind) { k in NavigationStack { PetRecordEditView(pet: pet, kind: k, record: nil, preset: preset) } }
        .sheet(item: $editing) { r in NavigationStack { PetRecordEditView(pet: pet, kind: r.kindValue, record: r) } }
        .sheet(isPresented: $editPet) { NavigationStack { PetEditView(pet: pet) } }
    }

    // MARK: Шапка

    private var hero: some View {
        HStack(spacing: DS.s16) {
            PetAvatar(pet: pet, size: 72)
            VStack(alignment: .leading, spacing: 4) {
                Text(pet.name).font(DS.title(28)).lineLimit(1)
                Text(heroSubtitle).font(.footnote).opacity(0.9).lineLimit(2)
                if let w = lastWeight {
                    Text(String(format: "%.2f кг", w.value)).font(DS.number(15)).opacity(0.95)
                }
            }
            Spacer(minLength: 0)
            Button { editPet = true } label: {
                Image(systemName: "pencil").font(.system(size: 14, weight: .semibold))
                    .frame(width: 36, height: 36).background(.white.opacity(0.2), in: Circle())
            }
            .buttonStyle(PressStyle())
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.pets, tl: 34, tr: 34, br: 34, bl: 14)
        .appear(0)
    }

    private var heroSubtitle: String {
        var parts: [String] = []
        if !pet.breed.isEmpty { parts.append(pet.breed) } else { parts.append(pet.speciesTitle) }
        if !pet.ageText.isEmpty { parts.append(pet.ageText) }
        return parts.joined(separator: " · ")
    }

    // MARK: Сегодня

    private let quickKinds: [PetKind] = [.weight, .vaccine, .parasite, .visit, .symptom, .medication, .care, .illness, .surgery]

    private var todayTab: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            Text("БЫСТРАЯ ЗАПИСЬ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 3), spacing: DS.s8) {
                ForEach(quickKinds) { k in
                    Button { preset = nil; addKind = k } label: {
                        VStack(spacing: 6) {
                            Image(systemName: k.icon).font(.system(size: 20, weight: .semibold))
                            Text(k.single).font(.system(.caption, weight: .semibold)).lineLimit(1)
                        }
                        .foregroundStyle(DS.ink)
                        .frame(maxWidth: .infinity, minHeight: 72)
                        .background(GlassSurface(radius: DS.rM))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            upcomingSection
        }
    }

    private var upcoming: [PetRecord] {
        let horizon = Calendar.current.date(byAdding: .day, value: 60, to: .now) ?? .now
        return records
            .filter { r in
                guard let due = r.dueDate else { return false }
                return due <= horizon
            }
            .sorted { ($0.dueDate ?? .now) < ($1.dueDate ?? .now) }
    }

    @ViewBuilder
    private var upcomingSection: some View {
        Text("БЛИЖАЙШЕЕ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
        if upcoming.isEmpty {
            EmptyHint(systemImage: "checkmark.seal", text: "Ближайших дел нет. Планы появятся, когда добавишь прививку, обработку или визит.")
        } else {
            ForEach(Array(upcoming.prefix(8).enumerated()), id: \.element.id) { i, r in
                Button { editing = r } label: { PetRecordRow(record: r, index: i) }.buttonStyle(PressStyle())
            }
        }
    }

    // MARK: Здоровье

    private let healthKinds: [PetKind] = [.weight, .vaccine, .parasite, .visit, .illness, .medication, .surgery, .symptom, .chip, .vet, .document]
    private let gammas: [Gamma] = [.pets, .goals, .ideas, .tasks, .energy, .trips, .money]

    private var healthTab: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
            ForEach(Array(healthKinds.enumerated()), id: \.element) { i, k in
                NavigationLink(value: PetListRoute(petID: pet.id, kind: k.rawValue)) { healthCard(k, index: i) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    private func healthCard(_ k: PetKind, index: Int) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Image(systemName: k.icon).font(.system(size: 20, weight: .semibold))
                .frame(width: 40, height: 40).background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
            Text(k.title).font(.system(.subheadline, weight: .bold)).lineLimit(2).multilineTextAlignment(.leading)
            Text(summary(k)).font(.caption).opacity(0.88).lineLimit(2).multilineTextAlignment(.leading)
        }
        .foregroundStyle(.white)
        .padding(DS.s12)
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .glowTile(gammas[index % gammas.count], tl: index % 2 == 0 ? 28 : 16, tr: index % 2 == 0 ? 16 : 28, br: 24, bl: 24)
        .appear(index)
    }

    private func summary(_ k: PetKind) -> String {
        let items = list(k)
        guard let last = items.first else { return "Нет записей" }
        switch k {
        case .weight: return String(format: "%.2f кг", last.value)
        case .vaccine, .parasite:
            if let due = last.dueDate { return "Дальше: " + due.formatted(.dateTime.day().month(.abbreviated).locale(DS.ru)) }
            return last.title
        default:
            return "\(items.count) \(PetStore.plural(items.count, "запись", "записи", "записей"))"
        }
    }

    // MARK: Паспорт

    private var passportTab: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            VStack(alignment: .leading, spacing: DS.s12) {
                passportRow("Имя", pet.name)
                passportRow("Вид", pet.speciesTitle)
                passportRow("Порода", pet.breed)
                passportRow("Пол", pet.sex)
                passportRow("Родился", pet.birthDate?.formatted(.dateTime.day().month(.wide).year().locale(DS.ru)) ?? "")
                passportRow("Окрас", pet.coat)
                passportRow("Чип", pet.chipNumber)
                passportRow("Паспорт №", pet.passportNumber)
                passportRow("Владелец", pet.ownerName)
            }
            .padding(DS.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassSurface())
            PillButton(title: "Редактировать профиль", systemImage: "pencil") { editPet = true }
        }
    }

    @ViewBuilder
    private func passportRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).font(.subheadline).foregroundStyle(DS.inkSoft).frame(width: 96, alignment: .leading)
            Text(value.isEmpty ? "—" : value).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
            Spacer(minLength: 0)
        }
    }
}
