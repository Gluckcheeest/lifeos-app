import SwiftUI

/// «Лекции»: короткий гид по приложению (разделы-раскрывашки, как в Notion).
struct LecturesView: View {
    private let items: [(String, String)] = [
        ("1. Основные настройки пространства и его логика", "Главная показывает день: привычки, задачи, фокус и идеи. Всё остальное живёт во вкладке «Ещё». Данные хранятся у тебя и синхронизируются через личный iCloud."),
        ("2. Папки: основные и скрытые", "Основные разделы (Задачи, Цели, Привычки, Библиотека) видны сразу. Редкие — Доступы, Документы, CRM — спрятаны в «Ещё»; CRM включается в настройках."),
        ("3. Настройка личного ассистента", "Ассистент приветствует по имени, показывает цитату, просроченные задачи и кнопку переноса на сегодня. Имя и цитата меняются в настройках."),
        ("4. Как работать с целями", "У цели есть сфера жизни, статус, дедлайн, сложность, обложка и промежуточные шаги. Задачи привязываются к цели, прогресс считается автоматически."),
        ("5. Как работать с идеями и проектами", "Идея живёт в банке идей, превращается в проект и привязывается к цели. Задачи можно привязать к идее."),
        ("6. Задачи и этапы", "Задача: дата, сложность, оценка времени, этап, теги, блокировки, подзадачи. Можно привязать к цели, идее, поездке или клиенту."),
        ("7. Ресурсы и категории", "Ресурсы группируются по категориям с обложкой: книги, статьи, видео, исследования, подкасты. Счётчик показывает всего и просмотрено."),
        ("8. Работа с привычками", "Ежедневный чек-ин, энергия и настроение. Настроение разделено на цветные группы: позитив, фокус, нейтральные, тяжёлые, негатив, физическое состояние.")
    ]
    @State private var open: Set<Int> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                ScreenHeader(title: "Лекции", subtitle: "Как пользоваться") { EmptyView() }
                ForEach(items.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Button {
                            withAnimation(DS.Motion.tap) { if open.contains(i) { open.remove(i) } else { open.insert(i) } }
                        } label: {
                            HStack {
                                Text(items[i].0).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink).multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "chevron.down").rotationEffect(.degrees(open.contains(i) ? 180 : 0)).foregroundStyle(DS.inkSoft)
                            }
                        }
                        .buttonStyle(.plain)
                        if open.contains(i) { Text(items[i].1).font(.subheadline).foregroundStyle(DS.inkSoft) }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
    }
}
