import SwiftUI
import SwiftData

extension PetCatalog {
    static let dogBreeds = [
        "Гаванский бишон", "Чихуахуа", "Йоркширский терьер", "Той-терьер", "Мальтийская болонка", "Шпиц",
        "Такса", "Французский бульдог", "Мопс", "Джек-рассел-терьер", "Бигль", "Корги",
        "Лабрадор", "Золотистый ретривер", "Немецкая овчарка", "Хаски", "Ши-тцу", "Пудель",
        "Бордер-колли", "Австралийская овчарка", "Далматин", "Ротвейлер", "Доберман", "Акита-ину",
        "Кане-корсо", "Мальтипу", "Другая / метис"
    ]
    static let catBreeds = [
        "Британская короткошёрстная", "Шотландская вислоухая", "Мейн-кун", "Сфинкс", "Сиамская",
        "Бенгальская", "Персидская", "Русская голубая", "Рэгдолл", "Абиссинская",
        "Норвежская лесная", "Сибирская", "Бирманская", "Корниш-рекс", "Девон-рекс", "Другая / беспородная"
    ]
    static let accentNames = ["Аврора", "Лайм", "Небо", "Закат", "Роза", "Янтарь", "Мята"]
    static let accentGammas: [Gamma] = [.pets, .habits, .trips, .goals, .ideas, .energy, .money]
}

struct PetWizardView: View {
    let nextOrder: Int
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage("activePetID") private var activeID = ""

    @State private var step = 0
    @State private var species = "dog"
    @State private var name = ""
    @State private var photo: Data?
    @State private var sex = ""
    @State private var colorIndex = 0
    @State private var hasBirth = false
    @State private var birth = Date.now
    @State private var weightText = ""
    @State private var neutered = false
    @State private var chip = ""
    @State private var breed = ""
    @State private var breedQuery = ""
    @State private var walksOutside = true

    private var hasBreeds: Bool { species == "dog" || species == "cat" }
    private var asksWalks: Bool { species == "dog" || species == "cat" }
    private var canNext: Bool { step != 1 || !name.trimmingCharacters(in: .whitespaces).isEmpty }
    private var gamma: Gamma { PetCatalog.accentGammas[colorIndex % PetCatalog.accentGammas.count] }
    private var title: String { name.trimmingCharacters(in: .whitespaces).isEmpty ? "Новый питомец" : name }

    /// Порядок шагов: 0 вид, 1 имя, 2 о питомце, 3 порода, 4 прогулки, 5 уведомления
    private var steps: [Int] {
        var s = [0, 1, 2]
        if hasBreeds { s.append(3) }
        if asksWalks { s.append(4) }
        s.append(5)
        return s
    }
    private var position: Int { steps.firstIndex(of: step) ?? 0 }
    private var isLast: Bool { step == 5 }

    var body: some View {
        VStack(spacing: 0) {
            ProgressView(value: Double(position + 1), total: Double(steps.count))
                .tint(DS.lime).padding(.horizontal, DS.s16).padding(.top, DS.s8)
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    AuroraBanner(gamma: gamma, icon: "pawprint", caption: "Шаг \(position + 1) из \(steps.count)", title: title)
                    stepContent
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, 120)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case 0: speciesStep
        case 1: nameStep
        case 2: aboutStep
        case 3: breedStep
        case 4: walksStep
        default: notifyStep
        }
    }

    private var bottomBar: some View {
        HStack(spacing: DS.s8) {
            if position > 0 {
                PillButton(title: "Назад", systemImage: "chevron.left") { go(-1) }
            }
            Spacer(minLength: 0)
            PillButton(title: isLast ? "Создать" : "Далее", systemImage: isLast ? "checkmark" : "chevron.right", prominent: true) {
                if isLast { finish() } else { go(1) }
            }
            .opacity(canNext ? 1 : 0.5)
            .disabled(!canNext)
        }
        .padding(.horizontal, DS.s16).padding(.vertical, DS.s12)
        .background(.ultraThinMaterial)
    }

    private func go(_ delta: Int) {
        let next = position + delta
        guard next >= 0, next < steps.count else { return }
        withAnimation(DS.Motion.move) { step = steps[next] }
    }

    // MARK: Шаги

    private var speciesStep: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Кто у тебя живёт?").font(DS.title(24)).foregroundStyle(DS.ink)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                ForEach(PetCatalog.species, id: \.0) { s in speciesCard(s) }
            }
        }
    }

    private func speciesCard(_ s: (String, String, String)) -> some View {
        let on = species == s.0
        return Button {
            species = s.0
            breed = ""
        } label: {
            VStack(spacing: 6) {
                Text(s.2).font(.system(size: 40))
                Text(s.1).font(.system(.subheadline, weight: .bold)).foregroundStyle(on ? DS.onLime : DS.ink)
            }
            .frame(maxWidth: .infinity).padding(.vertical, DS.s16)
            .background {
                if on { RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(DS.lime) }
                else { GlassSurface() }
            }
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: species)
    }

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Как его зовут?").font(DS.title(24)).foregroundStyle(DS.ink)
            FieldCard(title: "Имя") { TextField("Кличка", text: $name).font(.system(.title3, weight: .semibold)) }
            FieldCard(title: "Пол") {
                PetChoiceChips(items: ["Мальчик", "Девочка"], selection: sex) { sex = sex == $0 ? "" : $0 }
            }
            FieldCard(title: "Фото") {
                if let photo { CoverImage(data: photo, height: 140).clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous)) }
                PhotoSourceRow(data: $photo)
            }
            FieldCard(title: "Цвет профиля") {
                HStack(spacing: 10) {
                    ForEach(0..<PetCatalog.accentNames.count, id: \.self) { i in
                        Button { withAnimation(DS.Motion.tap) { colorIndex = i } } label: {
                            Circle().fill(LinearGradient(colors: PetCatalog.accentGammas[i].colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 30, height: 30)
                                .overlay(Circle().strokeBorder(DS.ink, lineWidth: colorIndex == i ? 2.5 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text(PetCatalog.accentNames[colorIndex % PetCatalog.accentNames.count]).font(.caption).foregroundStyle(DS.inkSoft)
            }
        }
    }

    private var aboutStep: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Расскажи о нём").font(DS.title(24)).foregroundStyle(DS.ink)
            Text("Всё необязательно, можно дополнить позже.").font(.footnote).foregroundStyle(DS.inkSoft)
            FieldCard(title: "День рождения") {
                Toggle("Указать дату", isOn: $hasBirth.animation())
                if hasBirth { DatePicker("Дата", selection: $birth, in: ...Date.now, displayedComponents: .date) }
            }
            FieldCard(title: "Вес") {
                HStack {
                    TextField("0.0", text: $weightText).keyboardType(.decimalPad).font(DS.number(28))
                    Text("кг").foregroundStyle(DS.inkSoft)
                }
            }
            FieldCard(title: "Здоровье") {
                Toggle("Стерилизован / кастрирован", isOn: $neutered)
                TextField("Номер чипа", text: $chip).keyboardType(.numberPad)
            }
        }
    }

    private var breedList: [String] {
        let all = species == "cat" ? PetCatalog.catBreeds : PetCatalog.dogBreeds
        let q = breedQuery.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty ? all : all.filter { $0.lowercased().contains(q) }
    }

    private var breedStep: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Какая порода?").font(DS.title(24)).foregroundStyle(DS.ink)
            FieldCard(title: "Поиск") {
                TextField("Начни вводить", text: $breedQuery)
                if !breedQuery.isEmpty && breedList.isEmpty {
                    Button { breed = breedQuery; breedQuery = "" } label: {
                        Text("Использовать «\(breedQuery)»").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            FlowLayout(spacing: 8) {
                ForEach(breedList, id: \.self) { b in
                    Button { breed = breed == b ? "" : b } label: { AuroraChip(text: b, active: breed == b) }.buttonStyle(.plain)
                }
            }
            if !breed.isEmpty {
                Text("Выбрано: \(breed)").font(.footnote).foregroundStyle(DS.inkSoft)
            }
        }
    }

    private var walksStep: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Гуляет ли \(name.isEmpty ? "питомец" : name) на улице?").font(DS.title(24)).foregroundStyle(DS.ink)
            Text("Если нет, раздел прогулок скроем.").font(.footnote).foregroundStyle(DS.inkSoft)
            HStack(spacing: DS.s12) {
                choice("Да, гуляет", "figure.walk", walksOutside) { walksOutside = true }
                choice("Нет, дома", "house", !walksOutside) { walksOutside = false }
            }
        }
    }

    private func choice(_ title: String, _ icon: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 28, weight: .semibold))
                Text(title).font(.system(.subheadline, weight: .bold))
            }
            .foregroundStyle(on ? DS.onLime : DS.ink)
            .frame(maxWidth: .infinity).padding(.vertical, DS.s24)
            .background {
                if on { RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(DS.lime) }
                else { GlassSurface() }
            }
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: on)
    }

    private var notifyStep: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text("Напоминания").font(DS.title(24)).foregroundStyle(DS.ink)
            Text("Чтобы не пропустить прививки, кормление и лекарства, разреши уведомления. Это можно сделать и позже.")
                .font(.footnote).foregroundStyle(DS.inkSoft)
            PillButton(title: "Разрешить уведомления", systemImage: "bell.badge", prominent: false) {
                NotificationManager.shared.requestAuthorizationIfNeeded()
            }
        }
    }

    // MARK: Создание

    private func finish() {
        let p = Pet(name: name.trimmingCharacters(in: .whitespaces), species: species)
        p.breed = breed
        p.sex = sex
        p.birthDate = hasBirth ? birth : nil
        p.isNeutered = neutered
        p.chipNumber = chip
        p.photoData = photo
        p.walksOutside = asksWalks ? walksOutside : false
        p.sortOrder = nextOrder
        p.colorIndex = colorIndex
        modelContext.insert(p)
        if let w = Double(weightText.replacingOccurrences(of: ",", with: ".")), w > 0 {
            let r = PetRecord(petID: p.id, kind: PetKind.weight.rawValue, date: Date.now)
            r.value = w
            r.unit = "кг"
            modelContext.insert(r)
        }
        activeID = p.id.uuidString
        try? modelContext.save()
        FlightCenter.shared.fire("\(p.name) в семье", icon: "pawprint")
        dismiss()
    }
}
