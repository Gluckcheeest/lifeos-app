import SwiftUI

/// «Ещё» — плитки разделов. Стек навигации приходит от корня.
struct MoreMenuView: View {
    @AppStorage("crmEnabled") private var crmEnabled = false

    private struct MenuGroup: Identifiable {
        let id: String
        let title: String
        let items: [MoreDestination]
    }

    private var sections: [MenuGroup] {
        let all: [MenuGroup] = [
            MenuGroup(id: "daily", title: "Каждый день", items: [.capture, .habits, .calendar, .matrix, .focus, .notes, .diary, .watchlist]),
            MenuGroup(id: "body", title: "Тело и ритм", items: [.water, .weight, .steps, .lastTime, .countdowns, .weather]),
            MenuGroup(id: "home", title: "Дом и жизнь", items: [.birthdays, .pets, .shopping, .trips, .wishlist, .lifeAreas, .files]),
            MenuGroup(id: "growth", title: "Рост и итоги", items: [.goals, .plan12, .yearReview, .ideas, .achievements, .reflections, .review, .library, .courses, .lectures]),
            MenuGroup(id: "work", title: "Работа и контент", items: [.content, .crm, .payments, .reviews]),
            MenuGroup(id: "other", title: "Прочее", items: [.wallpaper, .access, .settings])
        ]
        return all.map { MenuGroup(id: $0.id, title: $0.title, items: $0.items.filter { !$0.needsCRM || crmEnabled }) }
            .filter { !$0.items.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s24) {
                ScreenHeader(title: "Все разделы", subtitle: "Ещё")

                NavigationLink(value: MoreDestination.search) {
                    HStack(spacing: DS.s12) {
                        Image(systemName: "magnifyingglass").foregroundStyle(DS.inkSoft)
                        Text("Найти задачу, заметку, идею…").foregroundStyle(DS.inkSoft)
                        Spacer(minLength: 0)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, DS.s16)
                    .frame(height: 48)
                    .background(GlassSurface(radius: 24))
                }
                .buttonStyle(PressStyle())

                ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                    VStack(alignment: .leading, spacing: DS.s12) {
                        SectionHeader(section.title)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                            ForEach(section.items) { item in
                                NavigationLink(value: item) { tile(item) }
                                    .buttonStyle(PressStyle())
                            }
                        }
                    }
                    .appear(index)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: MoreDestination.self) { destination in
            switch destination {
            case .matrix: EisenhowerView().warmScreen()
            case .capture: CaptureView().warmScreen()
            case .goals: GoalsListView().warmScreen()
            case .ideas: IdeasBoardView().warmScreen()
            case .pets: PetsHomeView().warmScreen()
            case .shopping: ShoppingHomeView().warmScreen()
            case .habits: HabitsTodayView().warmScreen()
            case .library: LibraryView().warmScreen()
            case .lifeAreas: LifeAreasListView().warmScreen()
            case .files: FilesView().warmScreen()
            case .trips: TripsView().warmScreen()
            case .search: GlobalSearchView().warmScreen()
            case .calendar: MonthCalendarView().warmScreen()
            case .focus: FocusTimerView().warmScreen()
            case .review: WeeklyReviewView().warmScreen()
            case .crm: CRMView().warmScreen()
            case .payments: PaymentsView().warmScreen()
            case .reviews: ReviewsView().warmScreen()
            case .achievements: AchievementsView().warmScreen()
            case .reflections: ReflectionsView().warmScreen()
            case .notes: NotesView().warmScreen()
            case .wishlist: WishlistView().warmScreen()
            case .access: AccessView().warmScreen()
            case .courses: CoursesView().warmScreen()
            case .content: ContentPlanView().warmScreen()
            case .lectures: LecturesView().warmScreen()
            case .settings: SettingsView().warmScreen()
            case .birthdays: BirthdaysView()
            case .lastTime: LastTimeView()
            case .countdowns: CountdownsView()
            case .watchlist: WatchlistView()
            case .weight: WeightView().warmScreen()
            case .water: WaterView()
            case .steps: StepsView()
            case .weather: WeatherScreen()
            case .wallpaper: WallpaperSetupView()
            case .plan12: Plan12View().warmScreen()
            case .yearReview: YearReviewView().warmScreen()
            case .diary: DiaryView().warmScreen()
            }
        }
    }
}

extension MoreMenuView {
    fileprivate func tile(_ item: MoreDestination) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: item.icon)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(item.tint)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 42, height: 42)
                .background(
                    LinearGradient(colors: [item.tint.opacity(0.28), item.tint.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(DS.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(DS.inkSoft)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassSurface(radius: DS.rL))
    }
}

enum MoreDestination: String, Hashable, CaseIterable, Identifiable {
    case matrix, capture, goals, ideas, pets, shopping, search, calendar, focus, review, habits, achievements, library, lifeAreas, files, trips, crm, payments, reviews, reflections, notes, wishlist, access, courses, content, lectures, settings, birthdays, lastTime, water, steps, weather, wallpaper, plan12, diary, yearReview, weight, countdowns, watchlist
    var id: String { rawValue }

    var needsCRM: Bool { self == .crm || self == .payments || self == .reviews }

    var title: String {
        switch self {
        case .matrix: return "Матрица"
        case .capture: return "Мысли"
        case .goals: return "Цели"
        case .ideas: return "Идеи"
        case .pets: return "Питомцы"
        case .shopping: return "Покупки"
        case .habits: return "Привычки"
        case .library: return "Библиотека"
        case .lifeAreas: return "Сферы жизни"
        case .files: return "Файлы"
        case .trips: return "Путешествия"
        case .crm: return "CRM"
        case .payments: return "Оплаты"
        case .reviews: return "Отзывы"
        case .achievements: return "Достижения"
        case .search: return "Поиск"
        case .calendar: return "Календарь"
        case .focus: return "Фокус"
        case .review: return "Обзор недели"
        case .reflections: return "Рефлексии"
        case .notes: return "Заметки"
        case .wishlist: return "Wishlist"
        case .access: return "Доступы"
        case .courses: return "Курсы"
        case .content: return "Контент-план"
        case .lectures: return "Лекции"
        case .settings: return "Настройки"
        case .birthdays: return "Дни рождения"
        case .lastTime: return "Последний раз"
        case .countdowns: return "Отсчёты"
        case .watchlist: return "Кино"
        case .water: return "Вода"
        case .weight: return "Вес"
        case .steps: return "Шаги"
        case .weather: return "Погода"
        case .wallpaper: return "Обои с задачами"
        case .plan12: return "План на 12 недель"
        case .yearReview: return "Итоги года"
        case .diary: return "Дневник"
        }
    }

    var subtitle: String {
        switch self {
        case .matrix: return "Срочное и важное"
        case .capture: return "Быстрый ввод и разбор"
        case .goals: return "Что движет вперёд"
        case .ideas: return "Банк идей"
        case .pets: return "Здоровье, рутина, паспорт"
        case .shopping: return "Списки, рецепты, шаблоны"
        case .habits: return "Чек-ин, энергия, настроение"
        case .library: return "Ресурсы и книги"
        case .lifeAreas: return "Баланс жизни"
        case .files: return "Документы и папки"
        case .trips: return "Планы поездок"
        case .crm: return "Клиенты и воронка"
        case .payments: return "Деньги и просрочки"
        case .reviews: return "Отзывы клиентов"
        case .achievements: return "Стена побед"
        case .search: return "Всё в одном месте"
        case .calendar: return "Задачи по месяцам"
        case .focus: return "Таймер помодоро"
        case .review: return "Итоги и перенос"
        case .reflections: return "Неделя и месяц"
        case .notes: return "Мысли и благодарность"
        case .wishlist: return "Желания и подарки"
        case .access: return "Логины и пароли"
        case .courses: return "Обучение и уроки"
        case .content: return "Платформы и публикации"
        case .lectures: return "Как пользоваться"
        case .settings: return "Профиль и уведомления"
        case .birthdays: return "Зодиак и напоминания"
        case .lastTime: return "Стрижка, дни без этого"
        case .countdowns: return "Дни до событий"
        case .watchlist: return "Фильмы и сериалы"
        case .water: return "Баланс и напитки"
        case .weight: return "Динамика и цель"
        case .steps: return "Цель и неделя"
        case .weather: return "Что надеть сегодня"
        case .wallpaper: return "Экран блокировки"
        case .plan12: return "Видение и недельный разбор"
        case .yearReview: return "Цели по сферам жизни"
        case .diary: return "Пять лет и настроение"
        }
    }

    var icon: String {
        switch self {
        case .matrix: return "square.grid.2x2"
        case .capture: return "sparkles"
        case .goals: return "target"
        case .ideas: return "lightbulb"
        case .pets: return "pawprint"
        case .shopping: return "cart"
        case .habits: return "flame"
        case .library: return "books.vertical"
        case .lifeAreas: return "chart.pie"
        case .files: return "folder"
        case .trips: return "airplane"
        case .crm: return "person.2"
        case .payments: return "eurosign.circle"
        case .reviews: return "text.bubble"
        case .achievements: return "star"
        case .search: return "magnifyingglass"
        case .calendar: return "calendar"
        case .focus: return "timer"
        case .review: return "chart.bar.doc.horizontal"
        case .reflections: return "square.and.pencil"
        case .notes: return "note.text"
        case .wishlist: return "gift"
        case .access: return "lock"
        case .courses: return "graduationcap"
        case .content: return "mic"
        case .lectures: return "play.rectangle"
        case .settings: return "gearshape"
        case .birthdays: return "gift.fill"
        case .lastTime: return "clock.arrow.circlepath"
        case .countdowns: return "hourglass"
        case .watchlist: return "film"
        case .water: return "drop.fill"
        case .weight: return "scalemass.fill"
        case .steps: return "figure.walk"
        case .weather: return "cloud.sun.fill"
        case .wallpaper: return "iphone.gen3"
        case .plan12: return "flag.checkered"
        case .yearReview: return "rosette"
        case .diary: return "book.closed"
        }
    }

    var tint: Color {
        switch self {
        case .matrix: return DS.red
        case .capture: return DS.purple
        case .goals: return DS.green
        case .ideas: return DS.yellow
        case .pets: return DS.accent
        case .shopping: return DS.green
        case .habits: return DS.accent
        case .library: return DS.blue
        case .lifeAreas: return DS.green
        case .files: return DS.brown
        case .trips: return DS.purple
        case .crm: return DS.pink
        case .payments: return DS.green
        case .reviews: return DS.yellow
        case .achievements: return DS.accent
        case .search: return DS.yellow
        case .calendar: return DS.red
        case .focus: return DS.accent
        case .review: return DS.green
        case .reflections: return DS.purple
        case .notes: return DS.blue
        case .wishlist: return DS.pink
        case .access: return DS.gray
        case .courses: return DS.blue
        case .content: return DS.pink
        case .lectures: return DS.green
        case .settings: return DS.gray
        case .birthdays: return DS.pink
        case .lastTime: return DS.accent
        case .countdowns: return DS.blue
        case .watchlist: return DS.purple
        case .water: return DS.blue
        case .weight: return DS.green
        case .steps: return DS.green
        case .weather: return DS.blue
        case .wallpaper: return DS.purple
        case .plan12: return DS.blue
        case .yearReview: return DS.purple
        case .diary: return DS.pink
        }
    }
}

#Preview {
    NavigationStack { MoreMenuView() }
        .modelContainer(PreviewData.container)
}
