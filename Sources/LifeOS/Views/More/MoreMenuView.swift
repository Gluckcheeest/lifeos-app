import SwiftUI

/// «Ещё» — плитки разделов. Стек навигации приходит от корня.
struct MoreMenuView: View {
    @AppStorage("crmEnabled") private var crmEnabled = false

    private var items: [MoreDestination] {
        MoreDestination.allCases.filter { !$0.needsCRM || crmEnabled }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Ещё", subtitle: "Разделы")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        NavigationLink(value: item) {
                            VStack(alignment: .leading, spacing: DS.s12) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 22, weight: .semibold))
                                    .frame(width: 44, height: 44)
                                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.system(.headline, weight: .semibold))
                                    Text(item.subtitle).font(.footnote).opacity(0.85).lineLimit(2).multilineTextAlignment(.leading)
                                }
                            }
                            .foregroundStyle(.white)
                            .padding(DS.s16)
                            .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
                            .glowTile(Gamma.forName(item.title), tl: index % 3 == 0 ? 34 : 18, tr: index % 3 == 1 ? 34 : 18, br: index % 3 == 2 ? 34 : 22, bl: 24)
                            .appear(index)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 120)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: MoreDestination.self) { destination in
            switch destination {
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
            }
        }
    }
}

enum MoreDestination: String, Hashable, CaseIterable, Identifiable {
    case pets, shopping, search, calendar, focus, review, habits, achievements, library, lifeAreas, files, trips, crm, payments, reviews, reflections, notes, wishlist, access, courses, content, lectures, settings
    var id: String { rawValue }

    var needsCRM: Bool { self == .crm || self == .payments || self == .reviews }

    var title: String {
        switch self {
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
        }
    }

    var subtitle: String {
        switch self {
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
        }
    }

    var icon: String {
        switch self {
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
        }
    }

    var tint: Color {
        switch self {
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
        }
    }
}

#Preview {
    NavigationStack { MoreMenuView() }
        .modelContainer(PreviewData.container)
}
