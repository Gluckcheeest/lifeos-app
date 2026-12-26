import SwiftUI
import SwiftData
import Contacts

private struct ContactBirthday: Sendable {
    let id: String
    let name: String
    let day: Int
    let month: Int
    let year: Int
}

/// «Дни рождения»: ближайшие сверху, знак зодиака, импорт из Контактов, напоминание накануне.
struct BirthdaysView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var all: [Birthday]
    @State private var showAdd = false
    @State private var editing: Birthday?
    @State private var message: String?
    @State private var isImporting = false

    private var sorted: [Birthday] { all.sorted { $0.daysLeft < $1.daysLeft } }
    private var soon: [Birthday] { sorted.filter { $0.daysLeft <= 30 } }
    private var later: [Birthday] { sorted.filter { $0.daysLeft > 30 } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Дни рождения", subtitle: all.isEmpty ? "Никого не пропустим" : "\(all.count) \(PetStore.plural(all.count, "человек", "человека", "человек"))") {
                    HStack(spacing: DS.s8) {
                        CircleIconButton(systemImage: "person.crop.circle.badge.plus") { Task { await importContacts() } }
                        CircleIconButton(systemImage: "plus") { showAdd = true }
                    }
                }

                if let first = sorted.first {
                    AuroraHero(
                        gamma: .tasks,
                        caption: "Ближайший",
                        value: first.whenText,
                        subtitle: "\(first.name)" + (first.turning.map { " · исполнится \($0)" } ?? ""),
                        icon: "gift"
                    )
                    .appear(0)
                }

                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(DS.inkSoft)
                        .padding(.horizontal, 4)
                }

                if all.isEmpty {
                    VStack(spacing: DS.s16) {
                        EmptyHint(systemImage: "gift", text: "Добавь первый день рождения или импортируй их из Контактов — напомним накануне вечером.")
                        Button { Task { await importContacts() } } label: {
                            Label("Импорт из Контактов", systemImage: "person.crop.circle.badge.plus")
                                .font(.system(.body, weight: .semibold))
                                .frame(maxWidth: .infinity).padding(.vertical, 14)
                                .background(DS.lime, in: Capsule())
                                .foregroundStyle(DS.onLime)
                        }
                        .buttonStyle(PressStyle())
                    }
                    .card()
                } else {
                    if !soon.isEmpty {
                        SectionHeader("Ближайшие 30 дней")
                        ForEach(soon) { row($0) }
                    }
                    if !later.isEmpty {
                        SectionHeader("Дальше")
                        ForEach(later) { row($0) }
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) { BirthdayForm(birthday: nil) }
        .sheet(item: $editing) { BirthdayForm(birthday: $0) }
    }

    private func row(_ b: Birthday) -> some View {
        let gamma = Gamma.forName(b.name)
        return HStack(spacing: 14) {
            Text(String(b.name.prefix(1)).uppercased())
                .font(DS.title(20))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(LinearGradient(colors: gamma.colors, startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(b.name).font(.system(.headline)).foregroundStyle(DS.ink).lineLimit(1)
                    Chip(text: "\(b.zodiac.glyph) \(b.zodiac.name)", color: DS.pink)
                }
                Text(subtitle(b))
                    .font(.footnote)
                    .foregroundStyle(b.daysLeft == 0 ? DS.accent : DS.inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                b.remind.toggle()
                try? modelContext.save()
                if b.remind { NotificationManager.shared.scheduleBirthday(b) } else { NotificationManager.shared.cancelBirthday(b) }
            } label: {
                Image(systemName: b.remind ? "bell.fill" : "bell.slash")
                    .font(.system(size: 18))
                    .foregroundStyle(b.remind ? DS.pink : DS.inkSoft)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(b.remind ? "Выключить напоминание" : "Включить напоминание")
        }
        .card(padding: 14)
        .overlay(
            RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                .strokeBorder(b.daysLeft == 0 ? DS.lime : .clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture { editing = b }
        .contextMenu {
            Button("Изменить", systemImage: "pencil") { editing = b }
            Button("Удалить", systemImage: "trash", role: .destructive) {
                NotificationManager.shared.cancelBirthday(b)
                modelContext.delete(b)
                try? modelContext.save()
            }
        }
    }

    private func subtitle(_ b: Birthday) -> String {
        var parts = [b.daysLeft <= 2 ? b.whenText : b.dateText]
        if b.daysLeft > 2 { parts.append(b.whenText.lowercased()) }
        if let t = b.turning { parts.append("исполнится \(t)") }
        return parts.joined(separator: " · ")
    }

    // MARK: Импорт

    private func importContacts() async {
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        let store = CNContactStore()
        do {
            let granted = try await store.requestAccess(for: .contacts)
            guard granted else {
                message = "Нет доступа к Контактам. Разреши его в Настройках iPhone."
                return
            }
        } catch {
            message = "Не удалось получить доступ к Контактам."
            return
        }
        let found: [ContactBirthday] = await Task.detached(priority: .userInitiated) { () -> [ContactBirthday] in
            var result: [ContactBirthday] = []
            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey as CNKeyDescriptor,
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactBirthdayKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            try? CNContactStore().enumerateContacts(with: request) { contact, _ in
                guard let b = contact.birthday, let d = b.day, let m = b.month else { return }
                let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                if name.isEmpty { return }
                let y = b.year ?? 0
                result.append(ContactBirthday(id: contact.identifier, name: name, day: d, month: m, year: y > 1900 ? y : 0))
            }
            return result
        }.value

        var added = 0
        for c in found {
            let exists = all.contains { $0.contactID == c.id || ($0.name == c.name && $0.day == c.day && $0.month == c.month) }
            if exists { continue }
            let b = Birthday(name: c.name, day: c.day, month: c.month, year: c.year)
            b.contactID = c.id
            modelContext.insert(b)
            NotificationManager.shared.scheduleBirthday(b)
            added += 1
        }
        try? modelContext.save()
        if found.isEmpty {
            message = "В Контактах нет дней рождения."
        } else if added == 0 {
            message = "Все дни рождения из Контактов уже добавлены."
        } else {
            message = "Добавлено: \(added)."
        }
    }
}

// MARK: - Форма

struct BirthdayForm: View {
    var birthday: Birthday?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String
    @State private var date: Date
    @State private var knowYear: Bool
    @State private var remind: Bool
    @State private var note: String

    init(birthday: Birthday?) {
        self.birthday = birthday
        _name = State(initialValue: birthday?.name ?? "")
        _knowYear = State(initialValue: (birthday?.year ?? 1) > 0)
        _remind = State(initialValue: birthday?.remind ?? true)
        _note = State(initialValue: birthday?.note ?? "")
        var initial = Date.now
        if let b = birthday {
            let comps = DateComponents(year: b.year > 0 ? b.year : 2000, month: b.month, day: b.day)
            initial = Calendar.current.date(from: comps) ?? .now
        }
        _date = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Имя", text: $name)
                    DatePicker("Дата", selection: $date, in: ...Date.now, displayedComponents: .date)
                    Toggle("Знаю год рождения", isOn: $knowYear)
                }
                Section {
                    Toggle("Напомнить накануне в 20:00", isOn: $remind)
                    TextField("Заметка: что подарить", text: $note, axis: .vertical)
                }
                if let birthday {
                    Section {
                        Button("Удалить", role: .destructive) {
                            NotificationManager.shared.cancelBirthday(birthday)
                            modelContext.delete(birthday)
                            try? modelContext.save()
                            dismiss()
                        }
                    }
                }
            }
            .glassForm()
            .navigationTitle(birthday == nil ? "Новый день рождения" : "Изменить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let cal = Calendar.current
        let day = cal.component(.day, from: date)
        let month = cal.component(.month, from: date)
        let year = knowYear ? cal.component(.year, from: date) : 0
        let clean = name.trimmingCharacters(in: .whitespaces)
        let target: Birthday
        if let birthday {
            target = birthday
            target.name = clean
            target.day = day
            target.month = month
            target.year = year
        } else {
            target = Birthday(name: clean, day: day, month: month, year: year)
            modelContext.insert(target)
        }
        target.remind = remind
        target.note = note
        try? modelContext.save()
        NotificationManager.shared.scheduleBirthday(target)
        dismiss()
    }
}
