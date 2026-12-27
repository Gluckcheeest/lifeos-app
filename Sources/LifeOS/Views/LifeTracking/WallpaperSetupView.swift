import SwiftUI

/// Обои с задачами на экране блокировки: превью, стиль и пошаговая настройка автообновления.
struct WallpaperSetupView: View {
    @AppStorage("wallpaperStyle") private var style = "tasks"
    @AppStorage("wallpaperLayout") private var layout = "list"
    @AppStorage("wallpaperYear") private var showYear = true
    @State private var preview: UIImage?
    @State private var bgData: Data? = WallpaperRenderer.savedBackground().flatMap { $0.jpegData(compressionQuality: 0.8) }
    @Environment(\.openURL) private var openURL

    private let steps: [(String, String)] = [
        ("Открой «Команды»", "Создай новую команду и найди действие «Создать обои с задачами» из Aurova."),
        ("Добавь «Установить обои»", "Следом поставь действие «Установить обои» и выбери экран блокировки. Показ предпросмотра выключи."),
        ("Проверь вручную", "Запусти команду: обои должны смениться. Если картинка не подходит, выбери другой стиль ниже."),
        ("Включи автоматизацию", "В «Автоматизации» выбери «Время суток» (например, 6:00 каждый день) или «Закрытие приложения Aurova» и запусти эту команду."),
        ("Отключи «Спросить перед запуском»", "Иначе iPhone будет каждый раз просить подтверждение.")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Обои с задачами", subtitle: "Экран блокировки")

                HStack(alignment: .top, spacing: DS.s16) {
                    Group {
                        if let preview {
                            Image(uiImage: preview).resizable().scaledToFit()
                        } else {
                            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(DS.surface)
                                .aspectRatio(390.0 / 844.0, contentMode: .fit)
                                .overlay(ProgressView())
                        }
                    }
                    .frame(width: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(DS.line, lineWidth: 1))

                    VStack(alignment: .leading, spacing: DS.s12) {
                        Text("Сверху оставлено место под часы. Ниже задачи на сегодня и прогресс года.")
                            .font(.footnote).foregroundStyle(DS.inkSoft)
                        ForEach(WallpaperRenderer.styles) { item in
                            let on = style == item.id
                            Button { withAnimation(DS.Motion.tap) { style = item.id } } label: {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(LinearGradient(colors: item.gamma.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 22, height: 22)
                                    Text(item.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                                    Spacer(minLength: 0)
                                    if on { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(DS.accent) }
                                }
                                .padding(.horizontal, 10).padding(.vertical, 8)
                                .background(on ? DS.accent.opacity(0.14) : DS.surface, in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    Text("Раскладка").font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                    AuroraSegmented(selection: $layout, items: WallpaperRenderer.layouts.map { ($0.id, $0.title) })
                    Toggle("Прогресс года внизу", isOn: $showYear).tint(DS.accent).font(.subheadline)
                    HStack(spacing: DS.s12) {
                        CoverPicker(data: Binding(get: { bgData }, set: { bgData = $0; WallpaperRenderer.saveBackground($0); render() })) {
                            Label(bgData == nil ? "Свой фон из галереи" : "Заменить фон", systemImage: "photo")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(DS.ink)
                        }
                        if bgData != nil {
                            Button(role: .destructive) { bgData = nil; WallpaperRenderer.saveBackground(nil); render() } label: {
                                Label("Убрать", systemImage: "trash").font(.subheadline)
                            }
                        }
                        Spacer()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                if let preview {
                    ShareLink(item: Image(uiImage: preview), preview: SharePreview("Обои Aurova", image: Image(uiImage: preview))) {
                        Label("Сохранить картинку", systemImage: "square.and.arrow.down")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(DS.ink)
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(GlassSurface(radius: 24))
                    }
                }

                SectionHeader("Автообновление")
                VStack(spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(index + 1)")
                                .font(DS.number(15))
                                .foregroundStyle(DS.onLime)
                                .frame(width: 28, height: 28)
                                .background(DS.lime, in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(step.0).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink)
                                Text(step.1).font(.footnote).foregroundStyle(DS.inkSoft).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 12)
                        if index < steps.count - 1 { Divider().overlay(DS.line) }
                    }
                }
                .padding(.horizontal, DS.s16)
                .background(GlassSurface())

                Button {
                    if let url = URL(string: "shortcuts://") { openURL(url) }
                } label: {
                    Text("Открыть «Команды»")
                        .font(.system(.headline)).foregroundStyle(DS.onLime)
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .background(DS.lime, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(style)-\(layout)-\(showYear)") { render() }
    }

    private func render() {
        preview = WallpaperRenderer.image(titles: WallpaperRenderer.todayTitles(), style: style)
    }
}
