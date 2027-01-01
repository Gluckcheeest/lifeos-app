import SwiftUI

/// Первый запуск: пять коротких шагов. Всё можно поменять позже в «Настройки → Персонализация».
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("onboardingDone") private var onboardingDone = false
    @AppStorage("carryOver") private var carryOver = true
    @AppStorage("cityName") private var cityName = ""
    @State private var step = 0
    @State private var showCity = false
    @State private var notifAsked = false

    private let lastStep = 4
    private let icons = ["square.grid.2x2", "mappin.and.ellipse", "textformat", "calendar", "bell"]
    private let gammas: [Gamma] = [.goals, .trips, .tasks, .ideas, .habits]
    private var titles: [String] { ["Что тебе важно", "Где ты живёшь", "Шрифт", "Как показывать день", "Ничего не потеряется"] }
    private var subtitles: [String] {
        ["Выбери темы для главного экрана", "Покажем погоду и что надеть", "Влияет на заголовки и цифры", "Любой формат можно сменить на главной", "Напоминания и перенос задач"]
    }

    var body: some View {
        ZStack {
            WarmBackground()
            VStack(alignment: .leading, spacing: DS.s24) {
                progress
                HStack(alignment: .center, spacing: DS.s16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(titles[step]).font(DS.title(32)).tracking(-0.6).foregroundStyle(DS.ink)
                        Text(subtitles[step]).font(.subheadline).foregroundStyle(DS.inkSoft)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: icons[step])
                        .font(.system(size: 22, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(GlowBackground(gamma: gammas[step], corners: RectangleCornerRadii(topLeading: 20, bottomLeading: 20, bottomTrailing: 20, topTrailing: 20)))
                }
                .id(step)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))

                ScrollView {
                    Group {
                        switch step {
                        case 0: TopicsPicker()
                        case 1: cityStep
                        case 2: FontPicker()
                        case 3: DayFormatPicker()
                        default: finalStep
                        }
                    }
                    .padding(.bottom, DS.s16)
                }
                .scrollIndicators(.hidden)

                HStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3").font(.system(size: 15, weight: .semibold))
                    Text("Всё можно поменять позже в настройках")
                        .font(.footnote)
                }
                .foregroundStyle(DS.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.s16)
                .background(GlassSurface(radius: DS.rM))

                buttons
            }
            .padding(.horizontal, DS.s24)
            .padding(.top, DS.s16)
            .padding(.bottom, DS.s16)
        }
        .interactiveDismissDisabled()
        .sheet(isPresented: $showCity) { CityPickerView() }
        .animation(DS.Motion.move, value: step)
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(0...lastStep, id: \.self) { i in
                Capsule()
                    .fill(i <= step ? DS.lime : DS.line)
                    .frame(height: 4)
            }
        }
        .accessibilityLabel("Шаг \(step + 1) из \(lastStep + 1)")
    }

    private var cityStep: some View {
        VStack(spacing: DS.s12) {
            Button { showCity = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "mappin.and.ellipse").font(.system(size: 22)).foregroundStyle(DS.accent)
                    Text(cityName.isEmpty ? "Выбрать город" : cityName)
                        .font(.system(.headline)).foregroundStyle(DS.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft)
                }
                .padding(DS.s16)
                .background(GlassSurface())
            }
            .buttonStyle(PressStyle())
            Text("Город можно пропустить: тогда погоды на главном экране не будет.")
                .font(.footnote).foregroundStyle(DS.inkSoft)
        }
    }

    private var finalStep: some View {
        VStack(spacing: DS.s12) {
            Toggle(isOn: $carryOver) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Переносить невыполненное").font(.system(.headline)).foregroundStyle(DS.ink)
                    Text("Что не успел вчера, окажется в сегодняшнем списке").font(.footnote).foregroundStyle(DS.inkSoft)
                }
            }
            .padding(DS.s16)
            .background(GlassSurface())

            Button {
                NotificationManager.shared.requestAuthorizationIfNeeded()
                notifAsked = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: notifAsked ? "bell.badge.fill" : "bell.fill").foregroundStyle(DS.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(notifAsked ? "Запрос отправлен" : "Разрешить уведомления").font(.system(.headline)).foregroundStyle(DS.ink)
                        Text("Задачи, дни рождения, вода").font(.footnote).foregroundStyle(DS.inkSoft)
                    }
                    Spacer()
                }
                .padding(DS.s16)
                .background(GlassSurface())
            }
            .buttonStyle(PressStyle())
        }
    }

    private var buttons: some View {
        HStack(spacing: DS.s12) {
            if step > 0 {
                Button { step -= 1 } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(DS.ink)
                        .frame(width: 54, height: 54)
                        .background(GlassSurface(radius: 27))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Назад")
            }
            Button {
                if step < lastStep { step += 1 } else { onboardingDone = true; dismiss() }
            } label: {
                Text(step < lastStep ? "Далее" : "Начать")
                    .font(.system(.headline))
                    .foregroundStyle(DS.onLime)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(DS.lime, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .sensoryFeedback(.selection, trigger: step)
    }
}

// MARK: - Общие блоки выбора (онбординг и настройки)

struct TopicsPicker: View {
    @AppStorage("topics") private var raw = HomeTopic.defaultSet

    var body: some View {
        let selected = HomeTopic.set(from: raw)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(HomeTopic.allCases) { topic in
                let on = selected.contains(topic)
                Button {
                    var set = selected
                    if on { set.remove(topic) } else { set.insert(topic) }
                    withAnimation(DS.Motion.tap) { raw = HomeTopic.raw(from: set) }
                } label: {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Image(systemName: topic.icon)
                                .font(.system(size: 22, weight: .medium))
                            Spacer()
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 18))
                                .foregroundStyle(on ? DS.bg : DS.inkSoft.opacity(0.6))
                        }
                        Text(topic.title)
                            .font(.system(.subheadline, weight: .semibold))
                            .multilineTextAlignment(.leading)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                    .foregroundStyle(on ? DS.bg : DS.ink)
                    .background(on ? DS.ink : DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: on ? 0 : 0.8))
                }
                .buttonStyle(PressStyle())
            }
        }
        .sensoryFeedback(.selection, trigger: raw)
    }
}

struct FontPicker: View {
    @AppStorage("appFont") private var font = AppFont.standard.rawValue

    var body: some View {
        VStack(spacing: DS.s12) {
            ForEach(AppFont.allCases) { f in
                let on = font == f.rawValue
                Button { withAnimation(DS.Motion.tap) { font = f.rawValue } } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(f.title).font(.system(.footnote)).foregroundStyle(DS.inkSoft)
                            Text("Сегодня 12 задач").font(.system(size: 24, weight: .bold, design: f.design ?? .default)).foregroundStyle(DS.ink)
                        }
                        Spacer()
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(on ? DS.lime : DS.inkSoft)
                            .font(.system(size: 22))
                    }
                    .padding(DS.s16)
                    .background(GlassSurface())
                    .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(on ? DS.lime : .clear, lineWidth: 1.5))
                }
                .buttonStyle(PressStyle())
            }
        }
        .sensoryFeedback(.selection, trigger: font)
        Text("Заголовки и цифры обновятся при следующем открытии экрана.")
            .font(.caption).foregroundStyle(DS.inkSoft)
    }
}

struct DayFormatPicker: View {
    @AppStorage("dayFormat") private var format = DayFormat.list.rawValue

    var body: some View {
        VStack(spacing: DS.s12) {
            ForEach(DayFormat.allCases) { f in
                let on = format == f.rawValue
                Button { withAnimation(DS.Motion.tap) { format = f.rawValue } } label: {
                    HStack(spacing: 14) {
                        Image(systemName: f.icon)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(on ? DS.onLime : DS.accent)
                            .frame(width: 46, height: 46)
                            .background(on ? DS.lime : DS.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.title).font(.system(.headline)).foregroundStyle(DS.ink)
                            Text(f.hint).font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                        Spacer()
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(on ? DS.lime : DS.inkSoft)
                            .font(.system(size: 22))
                    }
                    .padding(DS.s12)
                    .background(GlassSurface())
                    .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(on ? DS.lime : .clear, lineWidth: 1.5))
                }
                .buttonStyle(PressStyle())
            }
        }
        .sensoryFeedback(.selection, trigger: format)
    }
}

/// Экран «Персонализация» в настройках.
struct PersonalizationView: View {
    @AppStorage("carryOver") private var carryOver = false
    @AppStorage("cityName") private var cityName = ""
    @AppStorage("onboardingDone") private var onboardingDone = false
    @State private var showCity = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s24) {
                ScreenHeader(title: "Персонализация", subtitle: "Главный экран под тебя")
                block("Темы на главном") { TopicsPicker() }
                block("Город и погода") {
                    Button { showCity = true } label: {
                        HStack {
                            Label(cityName.isEmpty ? "Выбрать город" : cityName, systemImage: "mappin.and.ellipse").foregroundStyle(DS.ink)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                        .card()
                    }
                    .buttonStyle(PressStyle())
                }
                block("Формат дня") { DayFormatPicker() }
                block("Шрифт") { FontPicker() }
                block("Перенос задач") {
                    Toggle(isOn: $carryOver) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Переносить невыполненное на сегодня").foregroundStyle(DS.ink)
                            Text("Задачи прошлых дней сами окажутся в сегодняшнем списке").font(.caption).foregroundStyle(DS.inkSoft)
                        }
                    }
                    .card()
                }
                Button { onboardingDone = false } label: {
                    Label("Показать приветствие снова", systemImage: "sparkles")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(DS.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(GlassSurface(radius: 24))
                }
                .buttonStyle(PressStyle())
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showCity) { CityPickerView() }
    }

    private func block<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(title.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            content()
        }
    }
}
