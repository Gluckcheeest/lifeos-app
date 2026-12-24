import Foundation
import SwiftData
import SwiftUI

/// Связь с приложением Spend через общий App Group: список питомцев туда, траты на питомцев оттуда.
/// Сторона Spend: `Spend/LifeOSBridge.swift` (те же файлы и форматы, версия 1).
/// Выключено, пока у приложений нет общей команды Apple Developer и общей группы `groupID`
/// в правах обоих приложений. Что настроить — README, раздел «Связь со Spend».
enum SpendBridge {
    /// Главный выключатель. Включать только вместе с правами на группу в обоих приложениях.
    static let enabled = false
    static let groupID = "group.com.gluckcheeest.shared"
    /// Пишет Life OS, читает Spend.
    static let lifeOSFile = "lifeos_pets.json"
    /// Пишет Spend, читает Life OS.
    static let spendFile = "pets_spend.json"

    struct LifeOSPets: Codable, Equatable {
        var version = 1
        var pets: [Item]
        struct Item: Codable, Equatable {
            var name: String
            var species: String?
        }
    }

    struct PetsSpend: Codable, Equatable {
        var version: Int?
        var month: String
        var currency: String
        var pets: [Item]
        var shared: Double
        var total: Double
        struct Item: Codable, Equatable {
            var id: UUID?
            var name: String
            var species: String?
            var amount: Double
        }
    }

    private static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }

    /// Виды Life OS → виды Spend (у Spend нет кролика: он идёт как грызун).
    static func spendSpecies(_ s: String) -> String {
        switch s {
        case "dog", "cat", "bird", "rodent", "fish", "reptile": return s
        case "rabbit": return "rodent"
        default: return "other"
        }
    }

    static func snapshot(_ pets: [Pet]) -> LifeOSPets {
        LifeOSPets(pets: pets.sorted { $0.sortOrder < $1.sortOrder }.map { .init(name: $0.name, species: spendSpecies($0.species)) })
    }

    private static var lastWritten: LifeOSPets?

    /// Записать питомцев для Spend. Вызывается вместе с обновлением виджетов.
    @MainActor
    static func push(_ context: ModelContext) {
        guard enabled, let dir = container else { return }
        let pets = (try? context.fetch(FetchDescriptor<Pet>())) ?? []
        let s = snapshot(pets)
        guard s != lastWritten, let data = try? JSONEncoder().encode(s) else { return }
        do {
            try data.write(to: dir.appendingPathComponent(lifeOSFile), options: .atomic)
            lastWritten = s
        } catch {}
    }

    /// Траты на питомцев за текущий месяц из Spend; nil — связь выключена или Spend ещё ничего не записал.
    static func read() -> PetsSpend? {
        guard enabled, let dir = container,
              let data = try? Data(contentsOf: dir.appendingPathComponent(spendFile)) else { return nil }
        return try? JSONDecoder().decode(PetsSpend.self, from: data)
    }

    /// Сумма за месяц для питомца: по имени, без регистра и разницы ё/е — как сверяет Spend.
    static func amount(for pet: Pet, in file: PetsSpend) -> Double? {
        func norm(_ s: String) -> String { s.lowercased().replacingOccurrences(of: "ё", with: "е").trimmingCharacters(in: .whitespaces) }
        return file.pets.first { norm($0.name) == norm(pet.name) }?.amount
    }

    static func format(_ v: Double, _ currency: String) -> String {
        v.formatted(.currency(code: currency).precision(.fractionLength(v.rounded() == v ? 0 : 2)))
    }

    /// Открыть категорию «Питомцы» в Spend на этом питомце.
    static func url(for pet: Pet) -> URL? {
        var c = URLComponents(string: "spend://category/pets")
        c?.queryItems = [URLQueryItem(name: "pet", value: pet.name)]
        return c?.url
    }
}

/// Карточка «Расходы в Spend» на вкладке «Сегодня» питомца. Видна, только когда связь включена.
struct SpendPetCard: View {
    let pet: Pet
    @Environment(\.openURL) private var openURL
    @State private var file: SpendBridge.PetsSpend?

    var body: some View {
        Group {
            if let file {
                let mine = SpendBridge.amount(for: pet, in: file)
                Button {
                    if let u = SpendBridge.url(for: pet) { openURL(u) }
                } label: {
                    HStack(spacing: DS.s12) {
                        Image(systemName: "creditcard.fill").font(.system(size: 20, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .background(Color.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Расходы в Spend").font(.system(.subheadline, weight: .bold))
                            Text("Этот месяц · все питомцы \(SpendBridge.format(file.total, file.currency))")
                                .font(.caption).foregroundStyle(DS.inkSoft)
                        }
                        Spacer(minLength: 0)
                        Text(SpendBridge.format(mine ?? 0, file.currency)).font(.system(.title3, weight: .bold)).monospacedDigit()
                        Image(systemName: "arrow.up.right").font(.caption.weight(.bold)).foregroundStyle(DS.inkSoft)
                    }
                    .foregroundStyle(DS.ink)
                    .padding(DS.s16)
                    .background(GlassSurface(radius: DS.rL))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Расходы в Spend за месяц: \(SpendBridge.format(mine ?? 0, file.currency)). Открыть Spend")
            }
        }
        .task { file = SpendBridge.read() }
    }
}
