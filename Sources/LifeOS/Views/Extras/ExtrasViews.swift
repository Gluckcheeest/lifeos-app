import SwiftUI
import SwiftData

// MARK: - Доступы

struct AccessView: View {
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
                if items.isEmpty { EmptyHint(systemImage: "lock", text: "Логины и пароли сервисов.").card() }
                ForEach(items) { item in
                    Button { editing = item } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.service.isEmpty ? "Без названия" : item.service).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                                Text(item.login).font(.footnote).foregroundStyle(DS.inkSoft)
                            }
                            Spacer()
                            if !item.isCurrent { Chip(text: "архив") }
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing) { item in NavigationStack { AccessEditView(item: item) } }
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
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { try? modelContext.save(); dismiss() } } }
    }
}

// MARK: - Курсы

struct CoursesView: View {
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
                ForEach(courses) { course in
                    Button { editing = course } label: {
                        VStack(alignment: .leading, spacing: DS.s8) {
                            HStack {
                                Text(course.title.isEmpty ? "Без названия" : course.title).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                                Spacer()
                                Chip(text: course.statusRaw)
                            }
                            HStack(spacing: DS.s8) {
                                Text("\(Int(course.progress * 100))%").font(DS.number(12)).foregroundStyle(DS.ink)
                                ProgressView(value: course.progress).tint(DS.green)
                            }
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing) { c in NavigationStack { CourseEditView(course: c) } }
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
            Picker("Статус", selection: $course.statusRaw) {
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
                    course.cost = Double(costText.replacingOccurrences(of: ",", with: "."))
                    try? modelContext.save(); dismiss()
                }
            }
        }
    }
}

// MARK: - Контент-план

struct ContentPlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ContentPlatform.createdAt) private var platforms: [ContentPlatform]
    @Query(sort: \ContentItem.createdAt, order: .reverse) private var items: [ContentItem]
    @State private var editing: ContentItem?
    @State private var editingPlatform: ContentPlatform?
    @State private var status = ""

    private var shown: [ContentItem] { status.isEmpty ? items : items.filter { $0.status == status } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Контент-план", subtitle: "\(items.count) публикаций") {
                    CircleIconButton(systemImage: "plus") {
                        let c = ContentItem(topic: "")
                        modelContext.insert(c); editing = c
                    }
                }
                platformsBlock
                filters
                if shown.isEmpty { EmptyHint(systemImage: "calendar", text: "Публикаций пока нет.").card() }
                ForEach(shown) { item in
                    Button { editing = item } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.topic.isEmpty ? "Без темы" : item.topic).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                            HStack(spacing: 6) {
                                Chip(text: item.status)
                                if !item.platform.isEmpty { Chip(text: item.platform) }
                                if !item.contentType.isEmpty { Chip(text: item.contentType) }
                            }
                            if item.reach > 0 { Text("Охват \(item.reach) · конверсия " + String(format: "%.2f%%", item.conversion)).font(.footnote).foregroundStyle(DS.inkSoft) }
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing) { i in NavigationStack { ContentEditView(item: i, platforms: platforms.map(\.name)) } }
        .sheet(item: $editingPlatform) { p in NavigationStack { PlatformEditView(item: p) } }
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
                        Chip(text: s.isEmpty ? "Все" : s, color: DS.inkSoft, filled: status == s)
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
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { try? modelContext.save(); dismiss() } } }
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
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { try? modelContext.save(); dismiss() } } }
    }
}
