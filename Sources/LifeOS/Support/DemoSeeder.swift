import Foundation
import SwiftData

/// Демо-данные, чтобы приложение не открывалось пустым в превью (симулятор).
/// На реальном устройстве авто-заполнения нет — только кнопка в «Настройках».
@MainActor
enum DemoSeeder {
    static func seedIfNeeded(_ context: ModelContext) {
        #if targetEnvironment(simulator)
        let hasTasks = ((try? context.fetchCount(FetchDescriptor<TaskItem>())) ?? 0) > 0
        if !hasTasks { seed(context) }
        #endif
    }

    private static let seededKey = "demoSeeded"
    static var isSeeded: Bool { UserDefaults.standard.bool(forKey: seededKey) }

    static func seed(_ context: ModelContext) {
        guard !isSeeded else { return }
        UserDefaults.standard.set(true, forKey: seededKey)
        let cal = Calendar.current
        func day(_ offset: Int) -> Date { cal.date(byAdding: .day, value: offset, to: .now) ?? .now }

        // Ассистент
        if let assistants = try? context.fetch(FetchDescriptor<PersonalAssistant>()), let a = assistants.first {
            if a.name.isEmpty { a.name = "Стас" }
            if a.quote.isEmpty { a.quote = "Будь себе светом. Будь себе тишиной. Будь себе опорой." }
        } else {
            context.insert(PersonalAssistant(name: "Стас", quote: "Будь себе светом. Будь себе тишиной. Будь себе опорой."))
        }

        // Сферы жизни
        let areas = [("Саморазвитие", 10, "🪴"), ("Здоровье", 9, "🫀"), ("Блог", 8, "☕️"), ("Творчество", 7, "🍇"),
                     ("Спорт", 6, "🚴‍♀️"), ("Путешествия", 5, "🛫"), ("Работа / карьера", 5, "🖥️"), ("Духовность", 2, "🪬")]
            .map { item -> LifeArea in
                let a = LifeArea(name: item.0, score: item.1)
                a.emoji = item.2
                return a
            }
        areas.forEach(context.insert)

        // Цели
        let g1 = Goal(title: "Запустить AI-академию", status: .inProgress, scope: .year, isFocus: true, deadline: day(120))
        let g2 = Goal(title: "Выйти на 10 000 € в месяц", status: .inProgress, scope: .year, isFocus: true, deadline: day(240))
        let g3 = Goal(title: "Выучить английский до B2", status: .notStarted, scope: .year, deadline: day(300))
        let g4 = Goal(title: "Открыть второй магазин", status: .complete, scope: .month, deadline: day(-20))
        g1.lifeArea = areas[6]; g2.lifeArea = areas[6]; g3.lifeArea = areas[0]
        [g1, g2, g3, g4].forEach(context.insert)

        // Задачи
        func task(_ title: String, _ offset: Int?, tags: [String], goal: Goal? = nil, minutes: Int? = nil, status: TaskStatus = .notStarted) -> TaskItem {
            let t = TaskItem(title: title, status: status, date: offset.map(day), tags: tags, timeEstimateMinutes: minutes, goal: goal)
            context.insert(t)
            return t
        }
        let t1 = task("Записать урок 3 для курса", 0, tags: ["РАБОТА"], goal: g1, minutes: 90, status: .inProgress)
        _ = task("Созвон с поставщиком пива", 0, tags: ["ЗВОНОК", "РАБОТА"], minutes: 30)
        _ = task("Оплатить аренду магазина", 0, tags: ["ФИНАНСЫ"], minutes: 15)
        _ = task("Написать другу про встречу", 0, tags: ["ДРУЗЬЯ"], minutes: 10)
        _ = task("Сдать отчёт по налогам", -2, tags: ["ФИНАНСЫ"])
        _ = task("Ответить на письмо бухгалтера", -1, tags: ["РАБОТА"])
        _ = task("Собрать структуру платформы курса", 1, tags: ["ПЛАНИРОВАНИЕ"], goal: g1, minutes: 120)
        _ = task("Заказать товар на склад", 2, tags: ["РАБОТА"])
        _ = task("Тренировка в зале", 3, tags: ["ЛИЧНОЕ"], minutes: 60)
        _ = task("Выбрать подарок на день рождения", nil, tags: ["ЛИЧНОЕ", "ДРУЗЬЯ"])
        _ = task("Составить контент-план на месяц", nil, tags: ["ПЛАНИРОВАНИЕ"], goal: g1)
        _ = task("Настроить виджет в приложении", -5, tags: ["РАБОТА"], status: .complete)
        for title in ["Подготовить сценарий", "Снять видео", "Смонтировать"] {
            let s = TaskItem(title: title, date: day(0), parentTask: t1)
            context.insert(s)
        }

        // Идеи
        let i1 = Idea(title: "Онлайн-магазин одежды Veyra", status: .inProgress, priority: .high, impact: .high, effort: .medium, source: .selfObservation, categories: ["Проект"])
        let i2 = Idea(title: "Канал «Where is Stas?» — серия про Румынию", status: .notStarted, priority: .medium, impact: .medium, effort: .low, source: .ideas, categories: ["Контент"])
        let i3 = Idea(title: "Падел-клуб в Бухаресте", status: .notStarted, priority: .high, impact: .high, effort: .high, source: .otherPeople, categories: ["Бизнес"])
        let i4 = Idea(title: "Шаблон утреннего ревью", status: .complete, priority: .low, impact: .medium, effort: .low, source: .selfObservation, categories: ["Проект"])
        [i1, i2, i3, i4].forEach(context.insert)
        task("Выбрать платформу для магазина", 1, tags: ["ПЛАНИРОВАНИЕ"]).idea = i1

        // Библиотека
        let cat = Category(name: "Обучение")
        context.insert(cat)
        context.insert(Resource(title: "Как строить продукты, которые любят", author: "YouTube", status: .toWatch, durationMinutes: 45, category: cat))
        context.insert(Resource(title: "Основы SwiftUI", author: "Apple", status: .inProgress, durationMinutes: 120, rating: 5, isFavorite: true, category: cat))
        context.insert(Book(title: "Атомные привычки", author: "Джеймс Клир", genres: ["Саморазвитие"], progress: .wishlist))

        // Поездка
        let trip = Trip(title: "Барселона — Валенсия — Мадрид", countries: "Испания", status: .upcoming, startDate: day(21), endDate: day(28), budget: 1800)
        context.insert(trip)

        // Клиент
        let client = Client(name: "Студия «Север»", telegram: "@sever", status: .newLead, source: "Telegram", request: "Нужен сайт школы", service: "Сайт")
        context.insert(client)

        let paid = Payment(amount: 300, date: day(-10), client: client)
        paid.title = "Предоплата за сайт"; paid.kind = .prepay; paid.status = .paid; paid.tag = "Консультация"
        context.insert(paid)
        let due = Payment(amount: 450, date: day(-2), client: client)
        due.title = "Вторая часть"; due.kind = .second; due.status = .unpaid; due.dueDate = day(-1)
        context.insert(due)
        let review = ClientReview(title: "Отзыв по сайту", client: client)
        review.q1 = "Всё прошло быстро и по делу."; review.sources = ["INSTAGRAM"]
        context.insert(review)
        context.insert(Achievement(title: "Запустил первую версию курса", type: "Работа", date: day(-5), details: "Первые студенты зашли на платформу"))
        context.insert(Achievement(title: "30 дней без пропусков зала", type: "Спорт", date: day(-20)))

        // Привычки и настроение за 14 дней
        let moodPool = ["СПОКОЙСТВИЕ", "ПРОДУКТИВНОСТЬ", "РАДОСТЬ", "УСТАЛОСТЬ", "СОСРЕДОТОЧЕННОСТЬ", "ТРЕВОЖНОСТЬ", "ВДОХНОВЕНИЕ", "РАЗДРАЖЕНИЕ", "МОТИВАЦИЯ"]
        for offset in -13...0 {
            let h = HabitDay(date: day(offset))
            let seed = abs(offset) * 7 + 3
            h.sport = seed % 3 != 0
            h.waterWithLemon = seed % 2 == 0
            h.journal = seed % 4 != 0
            h.english = seed % 5 < 2
            h.financeTracking = seed % 3 == 1
            h.meditation = seed % 4 == 1
            h.reading = seed % 2 == 1
            h.energyLevel = (seed % 5) + 1
            h.moods = [moodPool[seed % moodPool.count], moodPool[(seed + 3) % moodPool.count]]
            context.insert(h)
        }
        seedExtras(context)
        try? context.save()
    }

    private static func seedExtras(_ context: ModelContext) {
        let week = WeeklyReflection(weekStart: WeeklyReflection.monday(of: .now))
        week.plus = "Закончил дизайн главной"; week.minus = "Мало сна"; week.next = "Собрать пачку фич"
        context.insert(week)
        let month = MonthlyReflection(monthStart: MonthlyReflection.firstOfMonth(.now))
        month.score = 7; month.focus = "Запуск приложения"
        context.insert(month)

        let n1 = Note(title: "Про фокус", body: "Один главный шаг в день.", category: "Саморефлексия")
        let n2 = Note(title: "Благодарность", body: Note.gratitudeTemplate, category: "Ежедневная благодарность")
        n2.isFavorite = true
        context.insert(n1); context.insert(n2)

        let w1 = WishItem(title: "Блокнот Moleskine", category: "Канцелярия"); w1.price = 25
        let w2 = WishItem(title: "Наушники", category: "Техника"); w2.price = 300
        let w3 = WishItem(title: "Книга по дизайну", category: "Книги"); w3.isArchived = true; w3.archiveReason = "Подарили"
        context.insert(w1); context.insert(w2); context.insert(w3)

        let a = AccessItem(service: "Notion"); a.login = "me@example.com"; a.twoFactor = "Приложение"
        context.insert(a)

        let c = Course(title: "Курс по маркетингу")
        c.lessons = ["1|Введение", "0|Аналитика", "0|Воронки"]
        c.materials = ["0|Конспект"]
        context.insert(c)

        let p1 = ContentPlatform(name: "инстаграм"); p1.frequency = "2 поста, 2 reels, 4 сторителлинга в неделю"
        let p2 = ContentPlatform(name: "телеграм")
        context.insert(p1); context.insert(p2)
        let ci = ContentItem(topic: "Как я планирую неделю"); ci.platform = "инстаграм"; ci.contentType = "Reels"
        ci.reach = 1200; ci.followers = 24
        context.insert(ci)
    }
}
