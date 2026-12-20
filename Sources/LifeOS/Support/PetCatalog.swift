import Foundation

enum PetCatalog {
    static let species: [(String, String, String)] = [
        ("dog", "Собака", "🐶"), ("cat", "Кошка", "🐱"), ("bird", "Птица", "🦜"),
        ("rabbit", "Кролик", "🐰"), ("rodent", "Грызун", "🐹"), ("reptile", "Рептилия", "🦎"), ("fish", "Рыбки", "🐠")
    ]

    static func speciesTitle(_ key: String) -> String {
        species.first { $0.0 == key }?.1 ?? "Питомец"
    }

    static let vaccines: [String] = [
        "Nobivac DHPPI + RL", "Eurican DHPPI + RL", "Vanguard Plus 5 CV/L", "Defensor 3", "Rabisin",
        "Biocan DHPPI + LR", "Biocan M", "Biocan Novel DHPPI + L4R", "Versican Plus DHPPI + L4R", "Duramune Plus",
        "Nobivac DHPPI + L", "Eurican DHPPI + L", "Vanguard DHPPI + L", "Nobivac Rabies", "Biocan R",
        "Rabigen Mono", "Nobivac DHPPi", "Nobivac KC", "Nobivac RL", "Canigen DHPPi", "Versican Plus DP",
        "Biorabies", "Rabistar Red", "Hipradog", "Nobivac L4", "Nobivac Lepto", "Canigen DHPPi/L",
        "Vanguard Plus 5", "Vanguard Plus CPV", "Felocell 3", "Nobivac Tricat Trio", "Purevax RCP"
    ]

    static let parasiteCategories = ["Внешние (клещи, блохи)", "Внутренние (глисты)", "Комплексная защита"]

    static let externalDrugs: [(String, Int)] = [
        ("Bravecto", 84), ("Simparica", 35), ("NexGard", 28), ("Advantix", 30), ("Vectra 3D", 30), ("Foresto", 240),
        ("Kiltix", 180), ("Frontline Combo", 30), ("Frontline Tri-Act", 30), ("Flevox", 28), ("Prac-tic", 30),
        ("Atavax", 28), ("Scalibor", 180), ("Credelio", 30), ("Advantage", 30), ("Барс капли", 30),
        ("Enwito", 30), ("AdTab", 30), ("FipRex", 30), ("Frontpro", 30)
    ]

    static let internalDrugs: [(String, Int)] = [
        ("Milbemax", 90), ("Dehinel", 90), ("Caniverm", 90), ("Drontal", 90), ("Endogard", 90), ("Cestal Plus", 90),
        ("Procox", 28), ("Bitaminthe", 90), ("Milpro", 90), ("Каниквантель Плюс", 90), ("Milprazon", 90),
        ("Fenbendazole", 90), ("Milbeworm", 90), ("Вормикил", 90), ("Prazystan Plus", 90), ("Worm Stop", 90), ("Dirofen", 90)
    ]

    static let combinedDrugs: [(String, Int)] = [
        ("NexGard Spectra", 28), ("Simparica TRIO", 35), ("Stronghold", 30), ("Selafort", 30), ("Advocate", 30),
        ("Inspector Quadro", 30), ("Credelio Plus", 30), ("Панацея", 30), ("Prinocate", 30), ("Okero", 30)
    ]

    static func drugs(for category: String) -> [(String, Int)] {
        if category.hasPrefix("Внутр") { return internalDrugs }
        if category.hasPrefix("Компл") { return combinedDrugs }
        return externalDrugs
    }

    static let illnessTags = [
        "Аллергия на курицу", "Почечная недостаточность", "Дерматит", "Гастрит", "Эпилепсия",
        "Панкреатит", "Сердечная недостаточность", "Отит", "Цистит", "Артроз"
    ]

    static let symptoms = [
        "Рвота", "Диарея", "Запор", "Вялость", "Потеря аппетита", "Жажда", "Кашель", "Чихание", "Одышка",
        "Хромота", "Зуд", "Выпадение шерсти", "Покраснение кожи", "Слёзы из глаз", "Тревожность", "Агрессия", "Дрожь"
    ]

    static let vetSpecs = ["Общая практика", "Кошки и собаки", "Птицы", "Рептилии", "Экзотические животные", "Лошади", "Неотложная помощь", "Другое"]

    static let careTasks = ["Стрижка когтей", "Чистка ушей", "Чистка зубов", "Груминг", "Купание", "Расчёсывание", "Осмотр лап", "Глазки"]

    static let documentSections = ["Ветпаспорт", "Прививки", "Анализы", "Чип и родословная", "Страховка", "Другое"]

    static let measureParts = ["Обхват шеи", "Обхват груди", "Длина спины", "Высота в холке", "Обхват талии", "Длина лапы"]

    // MARK: Направления ухода

    struct CareTemplate: Hashable {
        let title: String
        let days: Int
    }

    enum Direction: String, CaseIterable, Identifiable {
        case hygiene = "Гигиена"
        case prophylaxis = "Профилактика"
        case vetcheck = "Ветосмотры"
        case vaccines = "Прививки"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .hygiene: return "bathtub"
            case .prophylaxis: return "ladybug"
            case .vetcheck: return "stethoscope"
            case .vaccines: return "syringe"
            }
        }

        var templates: [CareTemplate] {
            switch self {
            case .hygiene:
                return [CareTemplate(title: "Обрезать когти", days: 21), CareTemplate(title: "Почистить зубы", days: 7),
                        CareTemplate(title: "Почистить уши", days: 14), CareTemplate(title: "Купание", days: 30),
                        CareTemplate(title: "Вычесать шерсть", days: 7), CareTemplate(title: "Стрижка и груминг", days: 60),
                        CareTemplate(title: "Помыть миски", days: 2)]
            case .prophylaxis:
                return [CareTemplate(title: "Обработка от блох и клещей", days: 30), CareTemplate(title: "Обработка от глистов", days: 90),
                        CareTemplate(title: "Профилактика дирофиляриоза", days: 30), CareTemplate(title: "Обработка кожи или шампунь", days: 14)]
            case .vetcheck:
                return [CareTemplate(title: "Плановый осмотр", days: 365), CareTemplate(title: "Анализы крови", days: 365),
                        CareTemplate(title: "Осмотр зубов", days: 365), CareTemplate(title: "УЗИ и другая диагностика", days: 365),
                        CareTemplate(title: "Повторный визит", days: 14), CareTemplate(title: "Чистка параанальных желёз", days: 30)]
            case .vaccines:
                return [CareTemplate(title: "Комплексная прививка", days: 365), CareTemplate(title: "Прививка от бешенства", days: 365),
                        CareTemplate(title: "Прививка от лептоспироза", days: 365), CareTemplate(title: "Прививка от лишая", days: 365),
                        CareTemplate(title: "Прививка от вольерного кашля", days: 365), CareTemplate(title: "Анализ на титр антител", days: 365)]
            }
        }
    }

    static func intervalText(_ days: Int) -> String {
        switch days {
        case 0: return "один раз"
        case 1: return "ежедневно"
        case 2: return "каждые 2 дня"
        case 7: return "еженедельно"
        case 14: return "каждые 2 недели"
        case 21: return "каждые 3 недели"
        case 30: return "ежемесячно"
        case 60: return "раз в 2 месяца"
        case 90: return "раз в 3 месяца"
        case 182: return "раз в полгода"
        case 365: return "ежегодно"
        default: return "каждые \(days) дн."
        }
    }

    static let repeatChoices: [(String, Int)] = [
        ("Один раз", 0), ("Каждые 2 дня", 2), ("Еженедельно", 7), ("Раз в 2 недели", 14), ("Раз в 3 недели", 21),
        ("Ежемесячно", 30), ("Раз в 2 месяца", 60), ("Раз в 3 месяца", 90), ("Раз в полгода", 182), ("Ежегодно", 365)
    ]

    static let leadChoices: [(String, Int)] = [
        ("Не нужно", 0), ("За 1 час", 60), ("За 1 день", 1440), ("За 2 дня", 2880), ("За 3 дня", 4320), ("За неделю", 10080)
    ]

    static let importanceTitles = ["Обычное", "Важное", "Критичное"]
    static let importanceHints = [
        "Одно напоминание в назначенное время.",
        "Напомним вовремя, через час и на следующий день.",
        "Будем напоминать настойчиво: сразу, через 30 минут, 2 часа и ещё три дня подряд."
    ]

    // MARK: Визиты

    static let visitTypes: [(String, String, String)] = [
        ("Осмотр", "stethoscope", "Осмотр"), ("Вакцинация", "syringe", "Вакцинация"), ("Анализы", "testtube.2", "Анализы"),
        ("УЗИ", "waveform.path.ecg", "УЗИ и диагностика"), ("Стоматология", "mouth", "Стоматология"), ("Операция", "scissors", "Операция"),
        ("Срочный", "exclamationmark.triangle", "Срочный визит"), ("От паразитов", "ladybug", "Обработка от паразитов"), ("Другое", "plus", "Визит")
    ]

    // MARK: Лечение

    static let courseForms = ["Таблетки", "Капли", "Сироп", "Инъекции", "Мазь", "Порошок", "Спрей", "Другое"]
    static let courseDoses = ["1 таблетка", "½ таблетки", "¼ таблетки", "1 мл", "2 капли", "1 капсула", "1 инъекция"]
    static let courseConditions = ["В любое время", "До еды", "Во время еды", "После еды"]
    static let courseIntervals: [(String, Int)] = [("Ежедневно", 1), ("Через день", 2), ("Раз в 3 дня", 3), ("Раз в неделю", 7)]
}
