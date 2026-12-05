import SwiftUI

/// «Ещё» — плитки разделов. Стек навигации приходит от корня.
struct MoreMenuView: View {
    @AppStorage("crmEnabled") private var crmEnabled = false

    private var items: [MoreDestination] {
        MoreDestination.allCases.filter { $0 != .crm || crmEnabled }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Ещё", subtitle: "Разделы")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            VStack(alignment: .leading, spacing: DS.s12) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 22))
                                    .foregroundStyle(item.tint)
                                    .frame(width: 44, height: 44)
                                    .background(item.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(.headline, weight: .semibold))
                                        .foregroundStyle(DS.ink)
                                    Text(item.subtitle)
                                        .font(.footnote)
                                        .foregroundStyle(DS.inkSoft)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .card()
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
            case .settings: SettingsView().warmScreen()
            }
        }
    }
}

enum MoreDestination: String, Hashable, CaseIterable, Identifiable {
    case search, calendar, focus, review, habits, library, lifeAreas, files, trips, crm, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .habits: return "Привычки"
        case .library: return "Библиотека"
        case .lifeAreas: return "Сферы жизни"
        case .files: return "Файлы"
        case .trips: return "Путешествия"
        case .crm: return "CRM"
        case .search: return "Поиск"
        case .calendar: return "Календарь"
        case .focus: return "Фокус"
        case .review: return "Обзор недели"
        case .settings: return "Настройки"
        }
    }

    var subtitle: String {
        switch self {
        case .habits: return "Чек-ин, энергия, настроение"
        case .library: return "Ресурсы и книги"
        case .lifeAreas: return "Баланс жизни"
        case .files: return "Документы и папки"
        case .trips: return "Планы поездок"
        case .crm: return "Клиенты и оплаты"
        case .search: return "Всё в одном месте"
        case .calendar: return "Задачи по месяцам"
        case .focus: return "Таймер помодоро"
        case .review: return "Итоги и перенос"
        case .settings: return "Профиль и уведомления"
        }
    }

    var icon: String {
        switch self {
        case .habits: return "flame"
        case .library: return "books.vertical"
        case .lifeAreas: return "chart.pie"
        case .files: return "folder"
        case .trips: return "airplane"
        case .crm: return "person.2"
        case .search: return "magnifyingglass"
        case .calendar: return "calendar"
        case .focus: return "timer"
        case .review: return "chart.bar.doc.horizontal"
        case .settings: return "gearshape"
        }
    }

    var tint: Color {
        switch self {
        case .habits: return DS.accent
        case .library: return DS.blue
        case .lifeAreas: return DS.green
        case .files: return DS.brown
        case .trips: return DS.purple
        case .crm: return DS.pink
        case .search: return DS.yellow
        case .calendar: return DS.red
        case .focus: return DS.accent
        case .review: return DS.green
        case .settings: return DS.gray
        }
    }
}

#Preview {
    NavigationStack { MoreMenuView() }
        .modelContainer(PreviewData.container)
}
