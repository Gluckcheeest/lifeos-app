import Foundation

enum PetCatalog {
    static let species: [(String, String, String)] = [
        ("dog", "Собака", "🐶"), ("cat", "Кошка", "🐱"), ("bird", "Птица", "🦜"),
        ("rodent", "Грызун", "🐹"), ("reptile", "Рептилия", "🦎"), ("fish", "Рыбки", "🐠")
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
}
