import SwiftUI
import SwiftData

/// Профиль питомца: основное, паспорт и экстренная карточка.
struct PetEditView: View {
    let pet: Pet?
    var nextOrder = 0
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage("activePetID") private var activeID = ""

    @State private var name = ""
    @State private var species = "dog"
    @State private var breed = ""
    @State private var sex = ""
    @State private var hasBirth = false
    @State private var birth = Date.now
    @State private var neutered = false
    @State private var coat = ""
    @State private var chip = ""
    @State private var passport = ""
    @State private var owner = ""
    @State private var photo: Data?
    @State private var notes = ""
    @State private var allergies = ""
    @State private var chronic = ""
    @State private var meds = ""
    @State private var surgeries = ""
    @State private var vetName = ""
    @State private var vetPhone = ""
    @State private var backup = ""
    @State private var instructions = ""
    @State private var confirmDelete = false
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                AuroraBanner(gamma: .pets, icon: "pawprint", caption: pet == nil ? "Новый питомец" : "Профиль", title: name.isEmpty ? "Имя питомца" : name)
                FieldCard(title: "Фото") {
                    if let photo { CoverImage(data: photo, height: 150).clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous)) }
                    PhotoSourceRow(data: $photo)
                }
                FieldCard(title: "Имя") { TextField("Как зовут", text: $name).font(.system(.body, weight: .medium)) }
                FieldCard(title: "Вид") {
                    FlowLayout(spacing: 8) {
                        ForEach(PetCatalog.species, id: \.0) { s in
                            Button { species = s.0 } label: { AuroraChip(text: s.2 + " " + s.1, active: species == s.0) }.buttonStyle(.plain)
                        }
                    }
                }
                FieldCard(title: "Порода") { TextField("Например, Гаванский бишон", text: $breed) }
                FieldCard(title: "Пол") {
                    PetChoiceChips(items: ["Мальчик", "Девочка"], selection: sex) { sex = sex == $0 ? "" : $0 }
                    Toggle("Стерилизован / кастрирован", isOn: $neutered)
                }
                FieldCard(title: "День рождения") {
                    Toggle("Указать дату", isOn: $hasBirth.animation())
                    if hasBirth { DatePicker("Дата", selection: $birth, in: ...Date.now, displayedComponents: .date) }
                }
                FieldCard(title: "Паспорт") {
                    TextField("Окрас", text: $coat)
                    TextField("Номер чипа", text: $chip).keyboardType(.numberPad)
                    TextField("Номер паспорта", text: $passport)
                    TextField("Владелец", text: $owner)
                }
                emergencyPanel
                FieldCard(title: "Заметки") { TextField("Характер, привычки, особенности", text: $notes, axis: .vertical).lineLimit(2...6) }
                if pet != nil {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Удалить питомца", systemImage: "trash").frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .confirmationDialog("Удалить питомца и все его записи?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) { deletePet() }
        }
        .onAppear(perform: load)
    }

    private var emergencyPanel: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("ЭКСТРЕННАЯ КАРТОЧКА").font(.system(.caption, weight: .semibold)).tracking(0.8).opacity(0.85)
            TextField("Аллергии", text: $allergies, axis: .vertical)
            TextField("Хронические болезни", text: $chronic, axis: .vertical)
            TextField("Постоянные лекарства", text: $meds, axis: .vertical)
            TextField("Операции", text: $surgeries, axis: .vertical)
            TextField("Ветеринар", text: $vetName)
            TextField("Телефон ветеринара", text: $vetPhone).keyboardType(.phonePad)
            TextField("Запасной контакт", text: $backup)
            TextField("Что делать в экстренном случае", text: $instructions, axis: .vertical)
        }
        .foregroundStyle(.white)
        .tint(.white)
        .auroraPanel(.pets, index: 1)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let p = pet else { return }
        name = p.name; species = p.species; breed = p.breed; sex = p.sex
        if let b = p.birthDate { hasBirth = true; birth = b }
        neutered = p.isNeutered; coat = p.coat; chip = p.chipNumber; passport = p.passportNumber
        owner = p.ownerName; photo = p.photoData; notes = p.notes
        allergies = p.allergies; chronic = p.chronic; meds = p.permanentMeds; surgeries = p.surgeries
        vetName = p.vetName; vetPhone = p.vetPhone; backup = p.backupContact; instructions = p.emergencyInstructions
    }

    private func save() {
        let p = pet ?? Pet(name: name)
        p.name = name.trimmingCharacters(in: .whitespaces)
        p.species = species; p.breed = breed; p.sex = sex
        p.birthDate = hasBirth ? birth : nil
        p.isNeutered = neutered; p.coat = coat; p.chipNumber = chip; p.passportNumber = passport
        p.ownerName = owner; p.photoData = photo; p.notes = notes
        p.allergies = allergies; p.chronic = chronic; p.permanentMeds = meds; p.surgeries = surgeries
        p.vetName = vetName; p.vetPhone = vetPhone; p.backupContact = backup; p.emergencyInstructions = instructions
        if pet == nil {
            p.sortOrder = nextOrder
            p.colorIndex = nextOrder
            modelContext.insert(p)
            activeID = p.id.uuidString
        }
        try? modelContext.save()
        dismiss()
    }

    private func deletePet() {
        guard let pet else { return }
        let pid = pet.id
        let all = (try? modelContext.fetch(FetchDescriptor<PetRecord>(predicate: #Predicate<PetRecord> { $0.petID == pid }))) ?? []
        for r in all {
            NotificationManager.shared.cancelPetReminder(recordID: r.id)
            modelContext.delete(r)
        }
        modelContext.delete(pet)
        try? modelContext.save()
        activeID = ""
        dismiss()
    }
}

/// Круглая аватарка питомца: фото или эмодзи вида.
struct PetAvatar: View {
    let pet: Pet
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            if let data = pet.photoData, let ui = UIImage(data: data) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Color.white.opacity(0.2)
                Text(pet.emoji).font(.system(size: size * 0.5))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
    }
}
