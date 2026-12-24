import SwiftUI
import SwiftData

/// Шапка профиля питомца: фото с кольцом цели прогулок, серия дней, неделя и быстрый старт.
struct PetProfileHero: View {
    let pet: Pet
    let records: [PetRecord]
    let weight: Double?
    let onEdit: () -> Void
    let onWalk: () -> Void
    @AppStorage private var goal: Int

    init(pet: Pet, records: [PetRecord], weight: Double?, onEdit: @escaping () -> Void, onWalk: @escaping () -> Void) {
        self.pet = pet
        self.records = records
        self.weight = weight
        self.onEdit = onEdit
        self.onWalk = onWalk
        _goal = AppStorage(wrappedValue: 40, "petWalkGoal-" + pet.id.uuidString)
    }

    private var cal: Calendar { Calendar.mondayFirst }

    private var walkLogs: [PetRecord] {
        records.filter { $0.kind == PetKind.routineLog.rawValue && $0.category == "Прогулка" }
    }

    private func minutes(on d: Date) -> Double {
        walkLogs.filter { cal.isDate($0.date, inSameDayAs: d) }.reduce(0) { $0 + $1.value }
    }

    private var todayMinutes: Double { minutes(on: .now) }

    private var weekDays: [Date] {
        let start = cal.dateInterval(of: .weekOfYear, for: .now)?.start ?? cal.startOfDay(for: .now)
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private var weekLogs: [PetRecord] {
        walkLogs.filter { cal.isDate($0.date, equalTo: .now, toGranularity: .weekOfYear) }
    }

    private var weekKm: Double { weekLogs.reduce(0) { $0 + $1.distance } / 1000 }
    private var weekMinutes: Double { weekLogs.reduce(0) { $0 + $1.value } }

    /// Дней подряд с прогулкой. Сегодняшний день без прогулки серию не обрывает.
    private var streak: Int {
        var day = cal.startOfDay(for: .now)
        if minutes(on: day) == 0 { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        var n = 0
        while minutes(on: day) > 0 {
            n += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return n
    }

    private var chips: [String] {
        var c: [String] = []
        c.append(pet.breed.isEmpty ? pet.speciesTitle : pet.breed)
        if !pet.ageText.isEmpty { c.append(pet.ageText) }
        if let w = weight { c.append(String(format: "%.1f кг", w).replacingOccurrences(of: ".", with: ",")) }
        return c
    }

    var body: some View {
        VStack(spacing: DS.s12) {
            card
            if pet.walksOutside { walkButton }
        }
        .appear(0)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            HStack(alignment: .center, spacing: DS.s16) {
                avatarRing
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(pet.name).font(DS.title(30)).lineLimit(1)
                        Spacer(minLength: 0)
                        Button(action: onEdit) {
                            Image(systemName: "pencil").font(.system(size: 13, weight: .semibold))
                                .frame(width: 32, height: 32).background(.white.opacity(0.2), in: Circle())
                        }
                        .buttonStyle(PressStyle())
                    }
                    FlowLayout(spacing: 6) {
                        ForEach(chips, id: \.self) { c in
                            Text(c).font(.system(size: 12, weight: .bold))
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(.white.opacity(0.2), in: Capsule())
                        }
                    }
                    if pet.walksOutside && streak > 0 {
                        Label("\(streak) \(PetStore.plural(streak, "день", "дня", "дней")) подряд", systemImage: "flame.fill")
                            .font(.system(.footnote, weight: .bold)).foregroundStyle(DS.lime)
                    }
                }
            }
            if pet.walksOutside { weekBlock }
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.pets, tl: 40, tr: 40, br: 40, bl: 14)
    }

    private var avatarRing: some View {
        ZStack {
            if pet.walksOutside {
                Circle().stroke(.white.opacity(0.22), lineWidth: 6)
                Circle().trim(from: 0, to: min(max(todayMinutes / Double(max(goal, 1)), 0.001), 1))
                    .stroke(DS.lime, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(DS.Motion.move, value: todayMinutes)
            }
            PetAvatar(pet: pet, size: 92)
        }
        .frame(width: 106, height: 106)
    }

    private var weekBlock: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(spacing: 0) {
                ForEach(weekDays, id: \.self) { d in
                    let m = minutes(on: d)
                    let today = cal.isDateInToday(d)
                    VStack(spacing: 5) {
                        Circle()
                            .fill(m > 0 ? DS.lime : .white.opacity(0.14))
                            .frame(width: 26, height: 26)
                            .overlay(Circle().strokeBorder(.white.opacity(today ? 0.9 : 0), lineWidth: 1.5))
                            .overlay { if m > 0 { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(DS.onLime) } }
                        Text(d.formatted(.dateTime.weekday(.abbreviated).locale(DS.ru))).font(.system(size: 10, weight: .semibold)).opacity(0.85)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack {
                stat(String(format: "%.1f", weekKm).replacingOccurrences(of: ".", with: ","), "км за неделю")
                Spacer()
                stat("\(Int(weekMinutes))", "мин за неделю")
                Spacer()
                stat("\(Int(todayMinutes))/\(goal)", "цель сегодня")
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(DS.number(20))
            Text(label).font(.system(size: 10, weight: .semibold)).opacity(0.85)
        }
    }

    private var walkButton: some View {
        Button(action: onWalk) {
            HStack(spacing: 8) {
                Image(systemName: "figure.walk")
                Text("Начать прогулку").font(.system(.headline, weight: .bold))
            }
            .foregroundStyle(DS.onLime)
            .frame(maxWidth: .infinity).padding(.vertical, 16)
            .background(DS.lime, in: Capsule())
            .shadow(color: DS.lime.opacity(0.35), radius: 12, y: 5)
        }
        .buttonStyle(PressStyle())
    }
}

extension Calendar {
    /// Календарь с неделей, начинающейся в понедельник (для экранов питомцев).
    static var mondayFirst: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }
}
