import SwiftUI
import SwiftData
import UIKit

// MARK: - Умные подсказки

enum PetInsights {
    static func compute(pet: Pet, records: [PetRecord]) -> [String] {
        var out: [String] = []
        let cal = Calendar.current
        let start = cal.startOfDay(for: .now)
        func list(_ k: PetKind) -> [PetRecord] { records.filter { $0.kind == k.rawValue }.sorted { $0.date > $1.date } }

        let overdue = records.filter { ($0.dueDate ?? .distantFuture) < start }
        for r in overdue.prefix(3) {
            let name = r.title.isEmpty ? r.kindValue.single : r.title
            out.append("Просрочено: \(name). Пора обновить.")
        }
        let weights = list(.weight)
        if weights.count >= 2 {
            let a = weights[0].value, b = weights[1].value
            if b > 0 {
                let change = (a - b) / b
                if abs(change) >= 0.05 {
                    out.append(String(format: "Вес изменился на %+.0f%% с прошлого взвешивания. Стоит понаблюдать.", change * 100))
                }
            }
        }
        if let w = weights.first, let days = cal.dateComponents([.day], from: w.date, to: .now).day, days > 60 {
            out.append("Последний раз взвешивали \(days) дн. назад.")
        }
        if list(.vaccine).isEmpty { out.append("Нет записей о прививках. Добавь, чтобы получать напоминания.") }
        if list(.parasite).filter({ $0.dueDate != nil }).isEmpty && !list(.parasite).isEmpty {
            out.append("Нет запланированной обработки от паразитов.")
        }
        if list(.parasite).isEmpty { out.append("Нет записей об обработках от паразитов.") }
        if pet.chipNumber.isEmpty && list(.chip).isEmpty { out.append("Чип не указан в паспорте.") }
        if let b = pet.birthDate {
            let comps = cal.dateComponents([.month, .day], from: b)
            if let next = cal.nextDate(after: start.addingTimeInterval(-1), matching: comps, matchingPolicy: .nextTime),
               let d = cal.dateComponents([.day], from: start, to: next).day, d <= 14 {
                out.append(d == 0 ? "Сегодня день рождения! 🎂" : "День рождения через \(d) \(PetStore.plural(d, "день", "дня", "дней")) 🎂")
            }
        }
        let recentSymptoms = list(.symptom).filter { (cal.dateComponents([.day], from: $0.date, to: .now).day ?? 99) <= 7 }
        if recentSymptoms.count >= 3 { out.append("За неделю \(recentSymptoms.count) отметок симптомов. Возможно, пора к ветеринару.") }
        return out
    }
}

// MARK: - PDF

enum PetPDF {
    static func df(_ d: Date?) -> String {
        guard let d else { return "—" }
        return d.formatted(.dateTime.day().month(.twoDigits).year().locale(DS.ru))
    }

    static func make(title: String, sections: [(String, [String])], fileName: String) -> URL? {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 40
        let width = page.width - margin * 2
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let titleAttr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 24, weight: .bold)]
        let headAttr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 14, weight: .bold), .foregroundColor: UIColor(red: 0.82, green: 0.40, blue: 0.17, alpha: 1)]
        let bodyAttr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11.5)]
        do {
            try renderer.writePDF(to: url) { ctx in
                var y = margin
                func newPage() { ctx.beginPage(); y = margin }
                func draw(_ text: String, _ attr: [NSAttributedString.Key: Any], gap: CGFloat) {
                    let rect = (text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin, attributes: attr, context: nil)
                    if y + rect.height > page.height - margin { newPage() }
                    (text as NSString).draw(in: CGRect(x: margin, y: y, width: width, height: rect.height), withAttributes: attr)
                    y += rect.height + gap
                }
                newPage()
                draw(title, titleAttr, gap: 14)
                for (head, lines) in sections where !lines.isEmpty {
                    y += 6
                    draw(head.uppercased(), headAttr, gap: 4)
                    for l in lines { draw(l, bodyAttr, gap: 3) }
                }
            }
        } catch { return nil }
        return url
    }

    private static func recLine(_ r: PetRecord) -> String {
        var s = df(r.date) + "  " + (r.title.isEmpty ? r.kindValue.single : r.title)
        if !r.category.isEmpty { s += " (" + r.category + ")" }
        if !r.subtitle.isEmpty { s += ", " + r.subtitle }
        if let n = r.nextDate { s += ". Следующий раз: " + df(n) }
        if !r.notes.isEmpty { s += ". " + r.notes }
        return s
    }

    static func profileLines(_ pet: Pet) -> [String] {
        var l: [String] = []
        l.append("Вид: " + pet.speciesTitle + (pet.breed.isEmpty ? "" : ", " + pet.breed))
        if !pet.sex.isEmpty { l.append("Пол: " + pet.sex + (pet.isNeutered ? " (стерилизован)" : "")) }
        if pet.birthDate != nil { l.append("Родился: " + df(pet.birthDate) + (pet.ageText.isEmpty ? "" : " (" + pet.ageText + ")")) }
        if !pet.coat.isEmpty { l.append("Окрас: " + pet.coat) }
        if !pet.chipNumber.isEmpty { l.append("Чип: " + pet.chipNumber) }
        if !pet.passportNumber.isEmpty { l.append("Паспорт №: " + pet.passportNumber) }
        if !pet.ownerName.isEmpty { l.append("Владелец: " + pet.ownerName) }
        return l
    }

    static func emergencyLines(_ pet: Pet) -> [String] {
        var l: [String] = []
        if !pet.allergies.isEmpty { l.append("Аллергии: " + pet.allergies) }
        if !pet.chronic.isEmpty { l.append("Хронические болезни: " + pet.chronic) }
        if !pet.permanentMeds.isEmpty { l.append("Постоянные лекарства: " + pet.permanentMeds) }
        if !pet.surgeries.isEmpty { l.append("Операции: " + pet.surgeries) }
        if !pet.vetName.isEmpty || !pet.vetPhone.isEmpty { l.append("Ветеринар: " + pet.vetName + " " + pet.vetPhone) }
        if !pet.backupContact.isEmpty { l.append("Запасной контакт: " + pet.backupContact) }
        if !pet.emergencyInstructions.isEmpty { l.append("Что делать: " + pet.emergencyInstructions) }
        return l
    }

    static func medcard(pet: Pet, records: [PetRecord]) -> URL? {
        func lines(_ k: PetKind, limit: Int = 30) -> [String] {
            records.filter { $0.kind == k.rawValue }.sorted { $0.date > $1.date }.prefix(limit).map(recLine)
        }
        let weights = records.filter { $0.kind == PetKind.weight.rawValue }.sorted { $0.date > $1.date }.prefix(8)
            .map { df($0.date) + "  " + String(format: "%.2f кг", $0.value) }
        let sections: [(String, [String])] = [
            ("Паспорт", profileLines(pet)),
            ("Экстренная карточка", emergencyLines(pet)),
            ("Вес", Array(weights)),
            ("Прививки", lines(.vaccine)),
            ("Обработки от паразитов", lines(.parasite)),
            ("Визиты к ветеринару", lines(.visit)),
            ("Болезни", lines(.illness)),
            ("Лекарства", lines(.medication)),
            ("Операции", lines(.surgery)),
            ("Чип", lines(.chip))
        ]
        return make(title: "Медкарта: " + pet.name, sections: sections, fileName: "Медкарта \(pet.name).pdf")
    }

    static func nanny(pet: Pet, records: [PetRecord]) -> URL? {
        let routines = records.filter { $0.kind == PetKind.routine.rawValue }.sorted { $0.minuteOfDay < $1.minuteOfDay }.map { r -> String in
            var s = r.date.formatted(.dateTime.hour().minute()) + "  " + r.title
            if !r.category.isEmpty { s += " (" + r.category + ")" }
            if r.value > 0 { s += String(format: ", %g г", r.value) }
            if !r.subtitle.isEmpty { s += ", " + r.subtitle }
            if r.repeatDays == 7 { s += ", раз в неделю" }
            return s
        }
        let habits = records.filter { $0.kind == PetKind.habit.rawValue }.map { $0.title + (($0.value > 0) ? String(format: " (%g в день)", $0.value) : "") }
        let meds = records.filter { $0.kind == PetKind.medication.rawValue }.map(recLine)
        let sections: [(String, [String])] = [
            ("О питомце", profileLines(pet) + (pet.notes.isEmpty ? [] : ["Особенности: " + pet.notes])),
            ("Распорядок дня", routines),
            ("Привычки", habits),
            ("Лекарства", meds),
            ("Важно и экстренные контакты", emergencyLines(pet))
        ]
        return make(title: "Инструкция для няни: " + pet.name, sections: sections, fileName: "Инструкция для няни \(pet.name).pdf")
    }
}

struct PetShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct PetShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - Вкладка «Паспорт»

struct PetPassportTab: View {
    let pet: Pet
    let records: [PetRecord]
    let onEditPet: () -> Void
    @State private var share: PetShareItem?
    @State private var showEmergency = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            passportCard
            PetTogetherCard(pet: pet)
            PetExpensesCard(records: records)
            emergencyCard
            actions
            documents
        }
        .sheet(item: $share) { PetShareSheet(url: $0.url).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $showEmergency) { NavigationStack { PetEmergencyView(pet: pet) } }
    }

    private var passportCard: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(spacing: 12) {
                PetAvatar(pet: pet, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ПАСПОРТ ПИТОМЦА").font(.system(size: 10, weight: .semibold)).tracking(1).opacity(0.85)
                    Text(pet.name).font(DS.title(24))
                }
                Spacer(minLength: 0)
                Button(action: onEditPet) {
                    Image(systemName: "pencil").font(.system(size: 14, weight: .semibold))
                        .frame(width: 36, height: 36).background(.white.opacity(0.2), in: Circle())
                }
                .buttonStyle(PressStyle())
            }
            ForEach(Array(PetPDF.profileLines(pet).enumerated()), id: \.offset) { _, l in
                Text(l).font(.system(.subheadline, weight: .medium))
            }
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(.pets, tl: 30, tr: 30, br: 30, bl: 12)
    }

    private var emergencyCard: some View {
        let lines = PetPDF.emergencyLines(pet)
        return VStack(alignment: .leading, spacing: DS.s8) {
            Label("Экстренная карточка", systemImage: "cross.case.fill").font(.system(.headline, weight: .bold)).foregroundStyle(DS.red)
            if lines.isEmpty {
                Text("Заполни аллергии, лекарства и контакты врача. Они будут под рукой в любой момент.").font(.footnote).foregroundStyle(DS.inkSoft)
            } else {
                ForEach(Array(lines.prefix(3).enumerated()), id: \.offset) { _, l in Text(l).font(.footnote).foregroundStyle(DS.ink).lineLimit(2) }
            }
            HStack {
                PillButton(title: "Открыть", systemImage: "arrow.up.forward.square", prominent: true) { showEmergency = true }
                PillButton(title: "Заполнить", systemImage: "pencil") { onEditPet() }
            }
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface())
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text("ДЕЛИТЬСЯ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            HStack(spacing: 8) {
                PillButton(title: "Медкарта PDF", systemImage: "doc.richtext") {
                    if let u = PetPDF.medcard(pet: pet, records: records) { share = PetShareItem(url: u) }
                }
                PillButton(title: "Для няни PDF", systemImage: "person.2") {
                    if let u = PetPDF.nanny(pet: pet, records: records) { share = PetShareItem(url: u) }
                }
            }
            PillButton(title: "Карточка для сторис", systemImage: "photo.on.rectangle.angled") {
                if let u = PetStoryRender.make(pet: pet, records: records) { share = PetShareItem(url: u) }
            }
        }
    }

    private var documents: some View {
        VStack(spacing: DS.s8) {
            docLink("Документы", "doc.text", .document)
            docLink("Чип", "wave.3.right.circle", .chip)
            docLink("Ветеринары", "person.crop.circle.badge.plus", .vet)
        }
    }

    private func docLink(_ title: String, _ icon: String, _ kind: PetKind) -> some View {
        NavigationLink(value: PetListRoute(petID: pet.id, kind: kind.rawValue)) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).frame(width: 28)
                Text(title).font(.system(.body, weight: .semibold))
                Spacer()
                Text("\(records.filter { $0.kind == kind.rawValue }.count)").foregroundStyle(DS.inkSoft)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(DS.inkSoft)
            }
            .foregroundStyle(DS.ink)
            .padding(DS.s12)
            .background(GlassSurface(radius: DS.rM))
        }
        .buttonStyle(PressStyle())
    }
}

/// Экстренная карточка на весь экран: крупно, с кнопкой звонка.
struct PetEmergencyView: View {
    let pet: Pet
    @Environment(\.dismiss) private var dismiss

    private func row(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(0.8).foregroundStyle(DS.red)
            Text(value.isEmpty ? "—" : value).font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
        }
        .padding(DS.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface(radius: DS.rM))
    }

    private var phone: String { pet.vetPhone.filter { "+0123456789".contains($0) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                HStack(spacing: 12) {
                    PetAvatar(pet: pet, size: 64)
                    VStack(alignment: .leading) {
                        Text("ЭКСТРЕННО").font(.system(size: 11, weight: .bold)).tracking(1)
                        Text(pet.name).font(DS.title(28))
                        Text(pet.breed.isEmpty ? pet.speciesTitle : pet.breed).font(.footnote).opacity(0.9)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(DS.s16)
                .background(LinearGradient(colors: [DS.red, Color(red: 0.55, green: 0.12, blue: 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                row("Аллергии", pet.allergies)
                row("Хронические болезни", pet.chronic)
                row("Постоянные лекарства", pet.permanentMeds)
                row("Операции", pet.surgeries)
                row("Ветеринар", pet.vetName + " " + pet.vetPhone)
                row("Запасной контакт", pet.backupContact)
                row("Что делать", pet.emergencyInstructions)
                if !phone.isEmpty, let url = URL(string: "tel:" + phone) {
                    Link(destination: url) {
                        Label("Позвонить ветеринару", systemImage: "phone.fill")
                            .font(.system(.headline, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(DS.red, in: Capsule())
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 40)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
    }
}
