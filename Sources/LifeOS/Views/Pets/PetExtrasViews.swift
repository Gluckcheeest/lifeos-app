import SwiftUI
import SwiftData
import UIKit

// MARK: - Возраст, «человеческие» годы и день рождения

struct PetTogetherCard: View {
    let pet: Pet

    private var humanYears: Int? {
        guard let b = pet.birthDate else { return nil }
        let days = Calendar.current.dateComponents([.day], from: b, to: .now).day ?? 0
        let a = Double(max(days, 0)) / 365.25
        switch pet.species {
        case "dog":
            if a < 1 { return Int((a * 15).rounded()) }
            return Int((16 * log(a) + 31).rounded())
        case "cat":
            if a < 1 { return Int((a * 15).rounded()) }
            if a < 2 { return Int((15 + (a - 1) * 9).rounded()) }
            return Int((24 + (a - 2) * 4).rounded())
        default: return nil
        }
    }

    private var daysToBirthday: Int? {
        guard let b = pet.birthDate else { return nil }
        let cal = Calendar.current
        let start = cal.startOfDay(for: .now)
        let comps = cal.dateComponents([.month, .day], from: b)
        guard let next = cal.nextDate(after: start.addingTimeInterval(-1), matching: comps, matchingPolicy: .nextTime) else { return nil }
        return cal.dateComponents([.day], from: start, to: next).day
    }

    private var ageDays: Int? {
        guard let b = pet.birthDate else { return nil }
        return Calendar.current.dateComponents([.day], from: b, to: .now).day
    }

    var body: some View {
        if pet.birthDate == nil {
            EmptyView()
        } else {
            HStack(spacing: 0) {
                stat(pet.ageText, "возраст")
                divider
                stat(humanYears.map { "≈ \($0)" } ?? "—", "по-человечески")
                divider
                stat(daysToBirthday.map { $0 == 0 ? "сегодня" : "\($0) дн." } ?? "—", "до дня рождения")
            }
            .padding(.vertical, DS.s12)
            .background(GlassSurface(radius: DS.rM))
        }
    }

    private var divider: some View {
        Rectangle().fill(DS.line).frame(width: 0.8, height: 30)
    }

    private func stat(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(DS.number(18)).foregroundStyle(DS.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(caption).font(.caption2).foregroundStyle(DS.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Расходы на питомца

struct PetExpensesCard: View {
    let records: [PetRecord]

    private var paid: [PetRecord] { records.filter { $0.cost > 0 } }

    private func total(_ list: [PetRecord]) -> Double { list.reduce(0) { $0 + $1.cost } }

    private func fmt(_ v: Double) -> String {
        v.formatted(.number.precision(.fractionLength(0...2)).locale(DS.ru))
    }

    var body: some View {
        let cal = Calendar.current
        let month = paid.filter { cal.isDate($0.date, equalTo: .now, toGranularity: .month) }
        let year = paid.filter { cal.isDate($0.date, equalTo: .now, toGranularity: .year) }
        let byKind = Dictionary(grouping: year, by: { $0.kind })
            .map { (kind: $0.key, sum: total($0.value)) }
            .sorted { $0.sum > $1.sum }
        VStack(alignment: .leading, spacing: DS.s12) {
            Label("Расходы", systemImage: "banknote").font(.system(.headline, weight: .bold)).foregroundStyle(DS.ink)
            if paid.isEmpty {
                Text("Указывай стоимость в прививках, визитах, обработках и корме. Здесь появится сумма за месяц и год.")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            } else {
                HStack(spacing: DS.s16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fmt(total(month))).font(DS.number(28)).foregroundStyle(DS.ink)
                        Text("в этом месяце").font(.caption).foregroundStyle(DS.inkSoft)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fmt(total(year))).font(DS.number(28)).foregroundStyle(DS.ink)
                        Text("в этом году").font(.caption).foregroundStyle(DS.inkSoft)
                    }
                    Spacer(minLength: 0)
                }
                let top = byKind.prefix(4)
                let maxSum = top.first?.sum ?? 1
                ForEach(Array(top.enumerated()), id: \.offset) { _, item in
                    let k = PetKind(rawValue: item.kind)
                    HStack(spacing: 10) {
                        Image(systemName: k?.icon ?? "circle").font(.system(size: 13, weight: .semibold)).frame(width: 20).foregroundStyle(DS.inkSoft)
                        Text(k?.title ?? item.kind).font(.footnote).foregroundStyle(DS.ink).frame(width: 110, alignment: .leading).lineLimit(1)
                        GeometryReader { g in
                            Capsule().fill(DS.accent.opacity(0.85))
                                .frame(width: max(6, g.size.width * item.sum / maxSum))
                        }
                        .frame(height: 6)
                        Text(fmt(item.sum)).font(.caption).foregroundStyle(DS.inkSoft)
                    }
                }
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
    }
}

// MARK: - Карточка для сторис

struct PetStoryCard: View {
    let pet: Pet
    let weight: Double?
    let daysToBirthday: Int?

    var body: some View {
        ZStack {
            DS.night
            RadialGradient(colors: [Gamma.pets.colors[1].opacity(0.55), .clear], center: UnitPoint(x: 0.5, y: 1.0), startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Gamma.pets.colors[0].opacity(0.30), .clear], center: UnitPoint(x: 0.0, y: 0.0), startRadius: 0, endRadius: 360)
            VStack(spacing: 18) {
                Spacer(minLength: 0)
                ZStack {
                    if let data = pet.photoData, let ui = UIImage(data: data) {
                        Image(uiImage: ui).resizable().scaledToFill()
                    } else {
                        Color.white.opacity(0.12)
                        Text(pet.emoji).font(.system(size: 110))
                    }
                }
                .frame(width: 230, height: 230)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 3))
                VStack(spacing: 6) {
                    Text(pet.name).font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(pet.breed.isEmpty ? pet.speciesTitle : pet.breed)
                        .font(.system(size: 17, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                }
                HStack(spacing: 10) {
                    chip(pet.ageText)
                    if let weight { chip(String(format: "%g кг", weight)) }
                    if let d = daysToBirthday, d <= 60 { chip(d == 0 ? "день рождения сегодня" : "ДР через \(d) дн.") }
                }
                Spacer(minLength: 0)
                Text("AUROVA").font(.system(size: 11, weight: .semibold)).tracking(3).foregroundStyle(.white.opacity(0.45))
                    .padding(.bottom, 28)
            }
            .padding(.horizontal, 24)
        }
        .frame(width: 360, height: 640)
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(.white.opacity(0.14), in: Capsule())
    }
}

enum PetStoryRender {
    @MainActor
    static func make(pet: Pet, records: [PetRecord]) -> URL? {
        let weight = records.filter { $0.kind == PetKind.weight.rawValue }.sorted { $0.date > $1.date }.first?.value
        var days: Int?
        if let b = pet.birthDate {
            let cal = Calendar.current
            let start = cal.startOfDay(for: .now)
            let comps = cal.dateComponents([.month, .day], from: b)
            if let next = cal.nextDate(after: start.addingTimeInterval(-1), matching: comps, matchingPolicy: .nextTime) {
                days = cal.dateComponents([.day], from: start, to: next).day
            }
        }
        let renderer = ImageRenderer(content: PetStoryCard(pet: pet, weight: weight == 0 ? nil : weight, daysToBirthday: days).environment(\.colorScheme, .dark))
        renderer.scale = 3
        guard let data = renderer.uiImage?.pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(pet.name) карточка.png")
        do { try data.write(to: url); return url } catch { return nil }
    }
}
