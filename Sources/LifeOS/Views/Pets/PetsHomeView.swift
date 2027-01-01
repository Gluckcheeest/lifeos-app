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
                HStack(alignment: .center, spacing: DS.s12) {
                    PetBackButton()
                    ScreenHeader(title: "Питомцы", subtitle: active.map { "\($0.name) · здоровье, рутина, паспорт" } ?? "Здоровье, рутина, паспорт") {
                        CircleIconButton(systemImage: "plus") { newPet = true }
                    }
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
                } else if route.kind == "feeding" {
                    PetFeedingView(pet: pet).warmScreen()
                } else if route.kind == "walks" {
                    PetWalksView(pet: pet).warmScreen()
                } else if route.kind == "timeline" {
                    PetTimelineView(pet: pet).warmScreen()
                } else if let kind = PetKind(rawValue: route.kind) {
                    PetRecordListView(pet: pet, kind: kind).warmScreen()
                }
            }
        }
        .sheet(isPresented: $newPet) { NavigationStack { PetWizardView(nextOrder: (pets.last?.sortOrder ?? -1) + 1) } }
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
    @State private var tab = ShotMode.petTab
    @State private var addKind: PetKind?
    @State private var preset: String?
    @State private var editing: PetRecord?
    @State private var editPet = false
    @State private var tracking = false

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
            AuroraSegmented(selection: $tab, items: [(0, "Сегодня"), (1, "Рутина"), (2, "Здоровье"), (3, "Паспорт")])
            if tab == 0 { hero }
            switch tab {
            case 0: todayTab
            case 1: PetRoutineTab(pet: pet, records: records, onAdd: { k, p in preset = p; addKind = k }, onEdit: { editing = $0 })
            case 2: PetHealthTab(pet: pet, records: records, onAdd: { k, p in preset = p; addKind = k }, onEdit: { editing = $0 })
            default: PetPassportTab(pet: pet, records: records, onEditPet: { editPet = true })
            }
        }
        .sheet(item: $addKind) { k in NavigationStack { PetEditRouter(pet: pet, kind: k, record: nil, preset: preset) } }
        .sheet(item: $editing) { r in NavigationStack { PetEditRouter(pet: pet, kind: r.kindValue, record: r) } }
        .sheet(isPresented: $editPet) { NavigationStack { PetEditView(pet: pet) } }
        .fullScreenCover(isPresented: $tracking) { PetWalkTrackerView(pets: pets, initial: pet) }
    }

    // MARK: Шапка

    private var hero: some View {
        PetProfileHero(pet: pet, records: records, weight: lastWeight?.value, onEdit: { editPet = true }, onWalk: { tracking = true })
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
            insightsSection
            upcomingSection
        }
    }

    @ViewBuilder
    private var insightsSection: some View {
        let tips = PetInsights.compute(pet: pet, records: records)
        if !tips.isEmpty {
            VStack(alignment: .leading, spacing: DS.s8) {
                Label("Что заметила Aurova", systemImage: "sparkles").font(.system(.subheadline, weight: .bold))
                ForEach(Array(tips.prefix(4).enumerated()), id: \.offset) { _, t in
                    Text("• " + t).font(.footnote).fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(.white)
            .padding(DS.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glowTile(.ideas, tl: 26, tr: 14, br: 26, bl: 26)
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
}
