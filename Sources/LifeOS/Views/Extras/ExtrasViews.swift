import SwiftUI
import SwiftData

// MARK: - Доступы

struct AccessView: View {
    private func removeBlank() {
        for item in items where item.service.trimmingCharacters(in: .whitespaces).isEmpty { modelContext.delete(item) }
        try? modelContext.save()
    }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \AccessItem.service) private var items: [AccessItem]
    @State private var editing: AccessItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                ScreenHeader(title: "Доступы", subtitle: "\(items.filter(\.isCurrent).count) актуальных") {
                    CircleIconButton(systemImage: "plus") {
                        let item = AccessItem(service: "")
                        modelContext.insert(item); editing = item
                    }
                }
                AuroraHero(gamma: .trips, caption: "Доступы", value: "\(items.filter(\.isCurrent).count)", subtitle: "актуальных сервисов", icon: "lock.fill")
                    .appear(0)
                if items.isEmpty { EmptyHint(systemImage: "lock", text: "Логины и пароли сервисов.").card() }
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button { editing = item } label: {
                        AuroraRow(gamma: item.isCurrent ? .trips : .habits, index: index) {
                            HStack {
                                Image(systemName: "lock.fill").opacity(0.8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.service.isEmpty ? "Без названия" : item.service).font(.system(.headline, weight: .semibold))
                                    Text(item.login).font(.footnote).opacity(0.85)
                                }
                                Spacer()
                                if !item.isCurrent { Text("архив").font(.caption2).opacity(0.8) }
                            }
                        }
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing, onDismiss: removeBlank) { item in NavigationStack { AccessEditView(item: item) } }
    }
}

struct AccessEditView: View {
    @Bindable var item: AccessItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showPassword = false

    var body: some View {
        Form {
            TextField("Название сервиса", text: $item.service)
            TextField("Логин", text: $item.login).textInputAutocapitalization(.never)
            HStack {
                if showPassword { TextField("Пароль", text: $item.password) } else { SecureField("Пароль", text: $item.password) }
                Button { showPassword.toggle() } label: { Image(systemName: showPassword ? "eye.slash" : "eye") }.buttonStyle(.plain)
            }
            TextField("Тип сервиса", text: $item.serviceType)
            Picker("Двухфакторка", selection: $item.twoFactor) {
                Text("—").tag("")
                ForEach(AccessItem.twoFactorOptions, id: \.self) { Text($0).tag($0) }
            }
            TextField("Доступ через", text: $item.accessVia)
            TextField("Вебсайт", text: $item.website).textInputAutocapitalization(.never).keyboardType(.URL)
            Toggle("Актуальный", isOn: $item.isCurrent)
            Button("Удалить", role: .destructive) { modelContext.delete(item); try? modelContext.save(); dismiss() }
        }
        .glassForm()
        .navigationTitle("Доступ")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { UINotificationFeedbackGenerator().notificationOccurred(.success); FlightCenter.shared.fire("Доступ сохранён", icon: "lock.fill"); try? modelContext.save(); dismiss() } } }
    }
}

// MARK: - Курсы

struct CoursesView: View {
    private func removeBlank() {
        for c in courses where c.title.trimmingCharacters(in: .whitespaces).isEmpty { modelContext.delete(c) }
        try? modelContext.save()
    }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Course.createdAt, order: .reverse) private var courses: [Course]
    @State private var editing: Course?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                ScreenHeader(title: "Курсы", subtitle: "\(courses.count) курсов") {
                    CircleIconButton(systemImage: "plus") {
                        let c = Course(title: "")
                        modelContext.insert(c); editing = c
                    }
                }
                if courses.isEmpty { EmptyHint(systemImage: "graduationcap", text: "Курсы и уроки.").card() }
                AuroraHero(gamma: .goals, caption: "Курсы", value: "\(courses.count)",
                           subtitle: "\(courses.filter { $0.status == "В процессе" }.count) в процессе", icon: "graduationcap.fill")
                    .appear(0)
                ForEach(Array(courses.enumerated()), id: \.element.id) { index, course in
                    Button { editing = course } label: {
                        AuroraRow(gamma: course.status == "Завершён" ? .money : .goals, index: index) {
                            HStack(spacing: DS.s16) {
                                ZStack {
                                    ProgressRing(value: course.progress, lineWidth: 6, color: .white)
                                    Text("\(Int(course.progress * 100))").font(DS.number(13))
                                }
                                .frame(width: 52, height: 52)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(course.title.isEmpty ? "Без названия" : course.title).font(.system(.headline, weight: .semibold))
                                    Text(course.status).font(.footnote).opacity(0.85)
                                }
                                Spacer()
                            }
                        }
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing, onDismiss: removeBlank) { c in NavigationStack { CourseEditView(course: c) } }
    }
}

struct CourseEditView: View {
    @Bindable var course: Course
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var costText = ""
    @State private var newLesson = ""

    var body: some View {
        Form {
            TextField("Название", text: $course.title)
            Picker("Статус", selection: Binding(get: { course.status }, set: { course.statusRaw = $0 })) {
                ForEach(Course.statuses, id: \.self) { Text($0).tag($0) }
            }
            TextField("Стоимость", text: $costText).keyboardType(.decimalPad)
            DatePicker("Начало", selection: Binding(get: { course.startDate ?? .now }, set: { course.startDate = $0 }), displayedComponents: .date)
            DatePicker("Конец", selection: Binding(get: { course.endDate ?? .now }, set: { course.endDate = $0 }), displayedComponents: .date)
            Section("Уроки") {
                ForEach(course.lessons.indices, id: \.self) { i in
                    Button {
                        let done = course.lessons[i].hasPrefix("1|")
                        course.lessons[i] = (done ? "0|" : "1|") + String(course.lessons[i].dropFirst(2))
                    } label: {
                        HStack {
                            Image(systemName: course.lessons[i].hasPrefix("1|") ? "checkmark.circle.fill" : "circle")
                            Text(String(course.lessons[i].dropFirst(2))).foregroundStyle(DS.ink)
                        }
                    }
                }
                AddLineField(placeholder: "Добавить урок") { course.lessons.append("0|" + $0) }
            }
            Section("Материалы") {
                ForEach(course.materials.indices, id: \.self) { i in
                    Button {
                        let done = course.materials[i].hasPrefix("1|")
                        course.materials[i] = (done ? "0|" : "1|") + String(course.materials[i].dropFirst(2))
                    } label: {
                        HStack {
                            Image(systemName: course.materials[i].hasPrefix("1|") ? "checkmark.circle.fill" : "circle")
                            Text(String(course.materials[i].dropFirst(2))).foregroundStyle(DS.ink)
                        }
                    }
                }
                AddLineField(placeholder: "Добавить материал") { course.materials.append("0|" + $0) }
            }
            Button("Удалить", role: .destructive) { modelContext.delete(course); try? modelContext.save(); dismiss() }
        }
        .glassForm()
        .navigationTitle("Курс")
        .onAppear { if let c = course.cost { costText = String(Int(c)) } }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    FlightCenter.shared.fire("Курс сохранён", icon: "graduationcap.fill")
                    course.cost = Double(costText.replacingOccurrences(of: ",", with: "."))
                    try? modelContext.save(); dismiss()
                }
            }
        }
    }
}

// MARK: - Контент-план

struct ContentPlanView: View {
    private func removeBlank() {
        for c in items where c.topic.trimmingCharacters(in: .whitespaces).isEmpty { modelContext.delete(c) }
        for p in platforms where p.name.trimmingCharacters(in: .whitespaces).isEmpty { modelContext.delete(p) }
        try? modelContext.save()
    }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ContentPlatform.createdAt) private var platforms: [ContentPlatform]
    @Query(sort: \ContentItem.createdAt, order: .reverse) private var items: [ContentItem]
    @State private var editing: ContentItem?
    @State private var editingPlatform: ContentPlatform?
    @State private var status = ""
    @State private var mode = 0
    @State private var weekOffset = 0
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)

    private var shown: [ContentItem] { status.isEmpty ? items : items.filter { $0.status == status } }

    static func gamma(for status: String) -> Gamma {
        switch status {
        case "Идея": return .ideas
        case "В работе": return .energy
        case "Готово": return .money
        default: return .goals
        }
    }

    private var weekDays: [Date] {
        let cal = Calendar.current
        let monday = WeeklyReflection.monday(of: cal.date(byAdding: .day, value: weekOffset * 7, to: .now) ?? .now)
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: monday) }
    }

    private func items(on day: Date) -> [ContentItem] {
        items.filter { $0.publishDate.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Контент-план", subtitle: "\(items.count) публикаций") {
                    CircleIconButton(systemImage: "plus") {
                        let c = ContentItem(topic: "")
                        modelContext.insert(c); editing = c
                    }
                }
                AuroraHero(gamma: .tasks, caption: "Контент-план", value: "\(items.count)",
                           subtitle: "\(items.filter { $0.status == "Опубликовано" }.count) опубликовано", icon: "mic.fill")
                    .appear(0)
                platformsBlock
                AuroraSegmented(selection: $mode, items: [(0, "Список"), (1, "Неделя"), (2, "Идеи")])
                if mode == 1 { weekView }
                if mode == 2 { ideasBoard }
                if mode == 0 { filters }
                if mode == 0 && shown.isEmpty { EmptyHint(systemImage: "calendar", text: "Публикаций пока нет.").card() }
                ForEach(Array((mode == 0 ? shown : []).enumerated()), id: \.element.id) { index, item in
                    Button { editing = item } label: {
                        AuroraRow(gamma: Self.gamma(for: item.status), index: index) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.topic.isEmpty ? "Без темы" : item.topic).font(.system(.headline, weight: .semibold))
                                HStack(spacing: 6) {
                                    Chip(text: item.status, color: .white, onGlow: true)
                                    if !item.platform.isEmpty { Chip(text: item.platform, color: .white, onGlow: true) }
                                    if !item.contentType.isEmpty { Chip(text: item.contentType, color: .white, onGlow: true) }
                                }
                                if item.reach > 0 { Text("Охват \(item.reach) · конверсия " + String(format: "%.2f%%", item.conversion)).font(.footnote).opacity(0.85) }
                            }
                        }
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing, onDismiss: removeBlank) { i in NavigationStack { ContentEditView(item: i, platforms: platforms.map(\.name)) } }
        .sheet(item: $editingPlatform, onDismiss: removeBlank) { p in NavigationStack { PlatformEditView(item: p) } }
    }

    private var weekView: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Button { withAnimation { weekOffset -= 1 } } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(weekDays.first.map { $0.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)) } ?? "")
                    .font(.system(.subheadline, weight: .semibold))
                Text("—")
                Text(weekDays.last.map { $0.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)) } ?? "")
                    .font(.system(.subheadline, weight: .semibold))
                Spacer()
                Button { withAnimation { weekOffset += 1 } } label: { Image(systemName: "chevron.right") }
            }
            .foregroundStyle(DS.ink)
            HStack(spacing: 6) {
                ForEach(weekDays, id: \.self) { day in
                    let isSel = Calendar.current.isDate(day, inSameDayAs: selectedDay)
                    let count = items(on: day).count
                    Button { withAnimation(DS.Motion.tap) { selectedDay = day } } label: {
                        VStack(spacing: 4) {
                            Text(day.formatted(.dateTime.locale(DS.ru).weekday(.narrow))).font(.caption2).foregroundStyle(isSel ? DS.bg : DS.inkSoft)
                            Text(day.formatted(.dateTime.day())).font(DS.number(16)).foregroundStyle(isSel ? DS.bg : DS.ink)
                            Circle().fill(count > 0 ? (isSel ? DS.bg : DS.pink) : .clear).frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background(isSel ? DS.ink : DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            let dayItems = items(on: selectedDay)
            if dayItems.isEmpty { Text("На этот день ничего не запланировано.").font(.footnote).foregroundStyle(DS.inkSoft) }
            ForEach(dayItems) { item in
                Button { editing = item } label: {
                    HStack {
                        Text(item.topic.isEmpty ? "Без темы" : item.topic).foregroundStyle(DS.ink)
                        Spacer()
                        if !item.platform.isEmpty { Chip(text: item.platform) }
                        Chip(text: item.status)
                    }
                    .card()
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private var ideasBoard: some View {
        let ideas = items.filter { $0.status == "Идея" }
        return VStack(alignment: .leading, spacing: DS.s12) {
            Button {
                let c = ContentItem(topic: "")
                modelContext.insert(c); editing = c
            } label: { Label("Новая идея", systemImage: "lightbulb").font(.system(.subheadline, weight: .semibold)) }
            .buttonStyle(PressStyle())
            if ideas.isEmpty { EmptyHint(systemImage: "lightbulb", text: "Идей для контента пока нет.").card() }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(ideas) { item in
                    Button { editing = item } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Image(systemName: "lightbulb.fill").foregroundStyle(.white.opacity(0.9))
                            Text(item.topic.isEmpty ? "Без темы" : item.topic).font(.system(.subheadline, weight: .semibold)).foregroundStyle(.white).lineLimit(3)
                            if !item.platform.isEmpty { Text(item.platform).font(.caption).foregroundStyle(.white.opacity(0.85)) }
                        }
                        .padding(DS.s12)
                        .frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
                        .glowTile(.ideas, tl: 24, tr: 24, br: 24, bl: 24)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private var platformsBlock: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                Text("Платформы").font(.system(.headline, weight: .semibold))
                Spacer()
                Button {
                    let p = ContentPlatform(name: "")
                    modelContext.insert(p); editingPlatform = p
                } label: { Image(systemName: "plus") }
            }
            ForEach(platforms) { p in
                Button { editingPlatform = p } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name.isEmpty ? "Без названия" : p.name).foregroundStyle(DS.ink)
                        if !p.frequency.isEmpty { Text(p.frequency).font(.footnote).foregroundStyle(DS.inkSoft) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            if platforms.isEmpty { Text("Инстаграм, телеграм, тик-ток, youtube…").font(.footnote).foregroundStyle(DS.inkSoft) }
        }
        .card()
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach([""] + ContentItem.statuses, id: \.self) { s in
                    Button { withAnimation(DS.Motion.tap) { status = s } } label: {
                        AuroraChip(text: s.isEmpty ? "Все" : s, active: status == s)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }
}

struct PlatformEditView: View {
    @Bindable var item: ContentPlatform
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Form {
            TextField("Название", text: $item.name)
            TextField("Ссылка", text: $item.link).textInputAutocapitalization(.never).keyboardType(.URL)
            TextField("Частота публикаций", text: $item.frequency)
            TextField("Важная информация", text: $item.notes, axis: .vertical)
            TextField("Стратегия", text: $item.strategy, axis: .vertical)
            Button("Удалить", role: .destructive) { modelContext.delete(item); try? modelContext.save(); dismiss() }
        }
        .glassForm()
        .navigationTitle("Платформа")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { UINotificationFeedbackGenerator().notificationOccurred(.success); FlightCenter.shared.fire("Платформа сохранена", icon: "mic.fill"); try? modelContext.save(); dismiss() } } }
    }
}

struct ContentEditView: View {
    @Bindable var item: ContentItem
    let platforms: [String]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            TextField("Тема", text: $item.topic)
            Picker("Статус", selection: $item.status) { ForEach(ContentItem.statuses, id: \.self) { Text($0).tag($0) } }
            Picker("Платформа", selection: $item.platform) {
                Text("—").tag("")
                ForEach(platforms, id: \.self) { Text($0).tag($0) }
            }
            Picker("Тип контента", selection: $item.contentType) {
                Text("—").tag("")
                ForEach(ContentItem.types, id: \.self) { Text($0).tag($0) }
            }
            TextField("Рубрика", text: $item.rubric)
            DatePicker("Дата публикации", selection: Binding(get: { item.publishDate ?? .now }, set: { item.publishDate = $0 }), displayedComponents: .date)
            TextField("Цель контента", text: $item.goal)
            TextField("Сегмент аудитории", text: $item.segment)
            TextField("Музыка", text: $item.music)
            Section("Тексты") {
                TextField("Текст поста / сторис", text: $item.postText, axis: .vertical).lineLimit(3...10)
                TextField("Текст карусели / сценарий", text: $item.scriptText, axis: .vertical).lineLimit(3...10)
                TextField("Хештеги", text: $item.hashtags, axis: .vertical)
            }
            Section("Аналитика") {
                Stepper("Охват: \(item.reach)", value: $item.reach, in: 0...10_000_000, step: 100)
                Stepper("Комментарии: \(item.comments)", value: $item.comments, in: 0...1_000_000)
                Stepper("Распространение: \(item.shares)", value: $item.shares, in: 0...1_000_000)
                Stepper("Сохранения: \(item.saves)", value: $item.saves, in: 0...1_000_000)
                Stepper("Читатели: \(item.followers)", value: $item.followers, in: 0...1_000_000)
                Text("Конверсия: " + String(format: "%.2f%%", item.conversion)).foregroundStyle(DS.inkSoft)
            }
            Button("Удалить", role: .destructive) { modelContext.delete(item); try? modelContext.save(); dismiss() }
        }
        .glassForm()
        .navigationTitle("Публикация")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { UINotificationFeedbackGenerator().notificationOccurred(.success); FlightCenter.shared.fire("Публикация сохранена", icon: "mic.fill"); try? modelContext.save(); dismiss() } } }
    }
}
