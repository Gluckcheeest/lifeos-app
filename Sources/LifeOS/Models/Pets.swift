import Foundation
import SwiftData

/// Питомец: профиль, паспорт и экстренная карточка.
@Model
final class Pet {
    var id: UUID = UUID()
    var name: String = ""
    var species: String = "dog"
    var breed: String = ""
    var sex: String = ""
    var birthDate: Date?
    var colorIndex: Int = 0
    var sortOrder: Int = 0
    var createdAt: Date = Date.now
    @Attribute(.externalStorage) var photoData: Data?
    var chipNumber: String = ""
    var passportNumber: String = ""
    var ownerName: String = ""
    var coat: String = ""
    var isNeutered: Bool = false
    var notes: String = ""
    /// Гуляет ли питомец на улице: влияет на подсказки и раздел прогулок.
    var walksOutside: Bool = true
    // Экстренная карточка
    var allergies: String = ""
    var chronic: String = ""
    var permanentMeds: String = ""
    var surgeries: String = ""
    var vetName: String = ""
    var vetPhone: String = ""
    var backupContact: String = ""
    var emergencyInstructions: String = ""

    init(name: String, species: String = "dog") {
        self.id = UUID()
        self.name = name
        self.species = species
        self.createdAt = .now
    }

    var emoji: String {
        switch species {
        case "cat": return "🐱"
        case "bird": return "🦜"
        case "rabbit": return "🐰"
        case "rodent": return "🐹"
        case "reptile": return "🦎"
        case "fish": return "🐠"
        default: return "🐶"
        }
    }

    var speciesTitle: String { PetCatalog.speciesTitle(species) }

    var ageText: String {
        guard let birthDate else { return "" }
        let c = Calendar.current.dateComponents([.year, .month], from: birthDate, to: .now)
        let y = c.year ?? 0
        let m = c.month ?? 0
        if y > 0 { return "\(y) \(PetStore.plural(y, "год", "года", "лет"))" }
        return "\(m) \(PetStore.plural(m, "месяц", "месяца", "месяцев"))"
    }
}

/// Универсальная запись о питомце: вес, прививка, обработка, визит, симптом и т. д.
@Model
final class PetRecord {
    var id: UUID = UUID()
    var petID: UUID = UUID()
    var kind: String = "weight"
    var date: Date = Date.now
    var title: String = ""
    var subtitle: String = ""
    var notes: String = ""
    var value: Double = 0
    var unit: String = ""
    var nextDate: Date?
    var isDone: Bool = true
    var category: String = ""
    var durationDays: Int = 0
    var tags: [String] = []
    var extra: String = ""
    var repeatDays: Int = 0
    /// Важность напоминания: 0 обычное, 1 важное, 2 критичное.
    var importance: Int = 0
    /// За сколько минут предупредить заранее (для курсов: -1 означает «не напоминать»).
    var leadMinutes: Int = 0
    var doctor: String = ""
    var diagnosis: String = ""
    /// Дистанция прогулки по GPS, в метрах.
    var distance: Double = 0
    /// Маршрут прогулки: JSON-массив пар [широта, долгота].
    @Attribute(.externalStorage) var routeData: Data?
    @Attribute(.externalStorage) var photoData: Data?
    /// Сколько стоила запись (приём, прививка, корм…). 0 — не указано.
    var cost: Double = 0
    var createdAt: Date = Date.now

    init(petID: UUID, kind: String, date: Date = .now) {
        self.id = UUID()
        self.petID = petID
        self.kind = kind
        self.date = date
        self.createdAt = .now
    }
}

enum PetKind: String, CaseIterable {
    case weight, vaccine, parasite, visit, illness, medication, surgery, symptom, chip, vet, care, document
    case routine, routineLog, habit, habitLog, sleep, note, moment, memory
    case reminder, reminderLog, measure, food, courseLog

    var title: String {
        switch self {
        case .weight: return "Вес"
        case .vaccine: return "Прививки"
        case .parasite: return "От паразитов"
        case .visit: return "Визиты к ветеринару"
        case .illness: return "Болезни"
        case .medication: return "Лекарства"
        case .surgery: return "Операции"
        case .symptom: return "Симптомы"
        case .chip: return "Чип"
        case .vet: return "Ветеринары"
        case .care: return "Уход"
        case .document: return "Документы"
        case .routine: return "Рутина"
        case .routineLog: return "Выполнено"
        case .habit: return "Привычки"
        case .habitLog: return "Отметки привычек"
        case .sleep: return "Сон"
        case .note: return "Заметки"
        case .moment: return "Наши моменты"
        case .memory: return "Лента жизни"
        case .reminder: return "Напоминания"
        case .reminderLog: return "Выполнено"
        case .measure: return "Замеры"
        case .food: return "Корм"
        case .courseLog: return "Приёмы лекарств"
        }
    }

    var single: String {
        switch self {
        case .weight: return "Вес"
        case .vaccine: return "Прививка"
        case .parasite: return "Обработка"
        case .visit: return "Визит"
        case .illness: return "Болезнь"
        case .medication: return "Лекарство"
        case .surgery: return "Операция"
        case .symptom: return "Симптом"
        case .chip: return "Чип"
        case .vet: return "Ветеринар"
        case .care: return "Уход"
        case .document: return "Документ"
        case .routine: return "Рутина"
        case .routineLog: return "Отметка"
        case .habit: return "Привычка"
        case .habitLog: return "Отметка"
        case .sleep: return "Сон"
        case .note: return "Заметка"
        case .moment: return "Момент"
        case .memory: return "Воспоминание"
        case .reminder: return "Напоминание"
        case .reminderLog: return "Отметка"
        case .measure: return "Замер"
        case .food: return "Корм"
        case .courseLog: return "Приём"
        }
    }

    var icon: String {
        switch self {
        case .weight: return "scalemass"
        case .vaccine: return "syringe"
        case .parasite: return "ladybug"
        case .visit: return "stethoscope"
        case .illness: return "cross.case"
        case .medication: return "pills"
        case .surgery: return "bandage"
        case .symptom: return "waveform.path.ecg"
        case .chip: return "wave.3.right.circle"
        case .vet: return "person.crop.circle.badge.plus"
        case .care: return "scissors"
        case .document: return "doc.text"
        case .routine: return "clock"
        case .routineLog: return "checkmark.circle.fill"
        case .habit: return "checkmark.seal"
        case .habitLog: return "checkmark.circle"
        case .sleep: return "moon.zzz"
        case .note: return "note.text"
        case .moment: return "photo.on.rectangle"
        case .memory: return "heart.text.square"
        case .reminder: return "bell"
        case .reminderLog: return "checkmark.circle"
        case .measure: return "ruler"
        case .food: return "fork.knife"
        case .courseLog: return "pills.circle"
        }
    }
}

/// Описание формы записи: какие поля показывать.
struct PetFormConfig {
    var titleLabel = "Название"
    var titlePlaceholder = ""
    var suggestions: [String] = []
    var categoryLabel = ""
    var categories: [String] = []
    var subtitleLabel = ""
    var subtitlePlaceholder = ""
    var valueLabel = ""
    var unit = ""
    var extraLabel = ""
    var extraPlaceholder = ""
    var notesLabel = "Заметки"
    var hasDone = false
    var doneLabel = "Уже выполнено"
    var hasNext = false
    var nextLabel = "Следующая дата"
    var nextDefaultDays = 0
    var hasDuration = false
    var hasPhoto = false
    var tags: [String] = []
    var fixedTitle: String? = nil
    var repeatOptions: [(String, Int)] = []
}

extension PetKind {
    var form: PetFormConfig {
        var c = PetFormConfig()
        switch self {
        case .weight:
            c.fixedTitle = "Вес"; c.valueLabel = "Вес"; c.unit = "кг"; c.notesLabel = "Комментарий"
        case .vaccine:
            c.titleLabel = "Вакцина"; c.titlePlaceholder = "Название препарата"; c.suggestions = PetCatalog.vaccines
            c.categoryLabel = "Тип"; c.categories = ["Комплексная", "Бешенство", "Другая"]
            c.extraLabel = "Номер серии"; c.hasDone = true; c.doneLabel = "Уже введено"
            c.hasNext = true; c.nextLabel = "Ревакцинация"; c.nextDefaultDays = 365; c.hasPhoto = true
        case .parasite:
            c.titleLabel = "Препарат"; c.titlePlaceholder = "Название препарата"; c.suggestions = PetCatalog.externalDrugs.map { $0.0 }
            c.categoryLabel = "Вид защиты"; c.categories = PetCatalog.parasiteCategories
            c.subtitleLabel = "Дозировка"; c.subtitlePlaceholder = "Например, 1 таблетка или 2.5 мл"
            c.hasDone = true; c.doneLabel = "Уже проведено"; c.hasDuration = true
            c.hasNext = true; c.nextLabel = "Следующая обработка"; c.nextDefaultDays = 30
        case .visit:
            c.titleLabel = "Причина визита"; c.titlePlaceholder = "Например, плановый осмотр"
            c.subtitleLabel = "Ветеринар или клиника"; c.subtitlePlaceholder = "Кто принимал"
            c.notesLabel = "Заключение"; c.hasPhoto = true; c.hasDone = true; c.doneLabel = "Визит состоялся"
            c.hasNext = true; c.nextLabel = "Повторный визит"
        case .illness:
            c.titleLabel = "Диагноз"; c.titlePlaceholder = "Что нашли"; c.suggestions = PetCatalog.illnessTags
            c.categoryLabel = "Статус"; c.categories = ["Острое", "Вылечено", "Хроническое"]
            c.subtitleLabel = "Симптомы"; c.hasPhoto = true
        case .medication:
            c.titleLabel = "Препарат"; c.titlePlaceholder = "Название"
            c.subtitleLabel = "Дозировка"; c.subtitlePlaceholder = "Сколько и как часто"
            c.categoryLabel = "Тип"; c.categories = ["Курс", "Постоянно"]
            c.hasNext = true; c.nextLabel = "Следующий приём"
        case .surgery:
            c.titleLabel = "Операция"; c.titlePlaceholder = "Что делали"; c.subtitleLabel = "Клиника и врач"
            c.notesLabel = "Детали и восстановление"; c.hasPhoto = true
        case .symptom:
            c.titleLabel = "Симптом"; c.titlePlaceholder = "Что заметили"; c.suggestions = PetCatalog.symptoms
            c.categoryLabel = "Выраженность"; c.categories = ["Низкая", "Средняя", "Критичная"]
        case .chip:
            c.titleLabel = "Номер чипа"; c.titlePlaceholder = "15 цифр"
            c.categoryLabel = "Место имплантации"; c.categories = ["Левая лопатка", "Правая лопатка", "Между лопатками", "Другое"]
            c.subtitleLabel = "Клиника и врач"; c.extraLabel = "Реестр"; c.extraPlaceholder = "УАН, EuroPetNet, PetMaestro"
        case .vet:
            c.titleLabel = "Имя врача"; c.titlePlaceholder = "ФИО"
            c.subtitleLabel = "Клиника"; c.extraLabel = "Телефон"; c.extraPlaceholder = "+40 …"
            c.categoryLabel = "Специализация"; c.categories = PetCatalog.vetSpecs
            c.notesLabel = "Адрес, почта, заметки"
        case .care:
            c.titleLabel = "Что делаем"; c.titlePlaceholder = "Когти, уши, зубы, груминг"; c.suggestions = PetCatalog.careTasks
            c.hasDone = true; c.hasNext = true; c.nextLabel = "Следующий раз"; c.nextDefaultDays = 14
        case .document:
            c.titleLabel = "Название"; c.titlePlaceholder = "Например, ветпаспорт"
            c.categoryLabel = "Раздел"; c.categories = PetCatalog.documentSections; c.hasPhoto = true
        case .routine:
            c.titleLabel = "Название"; c.titlePlaceholder = "Например, завтрак"
            c.suggestions = ["Завтрак", "Ужин", "Утренняя прогулка", "Вечерняя прогулка", "Таблетка", "Чистка зубов"]
            c.categoryLabel = "Тип"; c.categories = ["Еда", "Прогулка", "Уход", "Лакомство"]
            c.subtitleLabel = "Что и как"; c.subtitlePlaceholder = "Корм, маршрут, описание"
            c.valueLabel = "Порция"; c.unit = "г"
            c.repeatOptions = [("Один раз", 0), ("Каждый день", 1), ("Раз в неделю", 7)]
        case .habit:
            c.titleLabel = "Привычка"; c.titlePlaceholder = "Например, вода"
            c.suggestions = ["Прогулка", "Вода", "Игра", "Тренировка", "Туалет", "Груминг", "Кормление", "Лекарство"]
            c.categoryLabel = "Режим"; c.categories = ["Выполнение", "Длительность", "Количество"]
            c.valueLabel = "Цель в день"; c.unit = "раз"
        case .sleep:
            c.fixedTitle = "Сон"; c.valueLabel = "Всего сна"; c.unit = "ч"
            c.categoryLabel = "Качество"; c.categories = ["Спокойный", "Смешанный", "Беспокойный"]
            c.subtitleLabel = "Относительно обычного"; c.subtitlePlaceholder = "Менее сонный, как обычно, более сонный"
            c.notesLabel = "Обстановка и заметки"
        case .measure:
            c.titleLabel = "Что измеряем"; c.titlePlaceholder = "Например, обхват шеи"; c.suggestions = PetCatalog.measureParts
            c.valueLabel = "Размер"; c.unit = "см"; c.notesLabel = "Комментарий"
        case .note:
            c.titleLabel = "Заголовок"; c.titlePlaceholder = "О чём заметка"; c.hasPhoto = true
        case .moment:
            c.titleLabel = "Подпись"; c.titlePlaceholder = "Что за момент"; c.hasPhoto = true
        default:
            break
        }
        return c
    }
}

enum PetStore {
    static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let m100 = n % 100
        let m10 = n % 10
        if m100 >= 11 && m100 <= 19 { return many }
        if m10 == 1 { return one }
        if m10 >= 2 && m10 <= 4 { return few }
        return many
    }
}
