import SwiftUI
import SwiftData
import UIKit

/// Рисует обои для экрана блокировки: задачи дня, прогресс года, место под часы сверху.
enum WallpaperRenderer {
    struct Style: Identifiable {
        let id: String
        let title: String
        let gamma: Gamma
    }

    static let styles: [Style] = [
        Style(id: "tasks", title: "Закат", gamma: .tasks),
        Style(id: "goals", title: "Океан", gamma: .goals),
        Style(id: "habits", title: "Янтарь", gamma: .habits),
        Style(id: "energy", title: "Лес", gamma: .energy)
    ]

    static func gamma(for id: String) -> Gamma {
        styles.first { $0.id == id }?.gamma ?? .tasks
    }

    static var yearProgress: Double {
        let cal = Calendar.current
        let day = Double(cal.ordinality(of: .day, in: .year, for: .now) ?? 1)
        let total = Double(cal.range(of: .day, in: .year, for: .now)?.count ?? 365)
        return day / total
    }

    @MainActor
    static func todayTitles(limit: Int = 7) -> [String] {
        let context = ModelContext(AppModelContainer.shared)
        let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let open = all.filter { ($0.isToday || $0.deadlineBadge == .overdue) && $0.status.group != .complete && !$0.wontDo && $0.parentTask == nil }
            .sorted {
                if $0.priority != $1.priority { return $0.priority > $1.priority }
                return ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture)
            }
        return open.prefix(limit).map(\.title)
    }

    static let layouts: [(id: String, title: String, icon: String)] = [
        ("list", "Список", "list.bullet"),
        ("focus", "Главное дело", "scope"),
        ("minimal", "Минимум", "circle.dotted")
    ]

    /// Свой фон, выбранный в приложении (хранится файлом).
    static var backgroundURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("wallpaper-bg.jpg")
    }
    static func savedBackground() -> UIImage? { UIImage(contentsOfFile: backgroundURL.path) }
    static func saveBackground(_ data: Data?) {
        if let data { try? data.write(to: backgroundURL) } else { try? FileManager.default.removeItem(at: backgroundURL) }
    }

    @MainActor
    static func image(titles: [String], style: String, background: UIImage? = nil, layout: String? = nil, showYear: Bool? = nil) -> UIImage? {
        let d = UserDefaults.standard
        let view = WallpaperView(titles: titles, gamma: gamma(for: style), background: background ?? savedBackground(), progress: yearProgress,
                                 layout: layout ?? d.string(forKey: "wallpaperLayout") ?? "list",
                                 showYear: showYear ?? (d.object(forKey: "wallpaperYear") as? Bool ?? true))
            .frame(width: 390, height: 844)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage
    }
}

struct WallpaperView: View {
    let titles: [String]
    let gamma: Gamma
    var background: UIImage?
    let progress: Double
    var layout: String = "list"
    var showYear: Bool = true

    var body: some View {
        ZStack {
            if let background {
                Image(uiImage: background).resizable().scaledToFill()
                Color.black.opacity(0.45)
            } else {
                LinearGradient(colors: gamma.colors + [Color.black.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            VStack(alignment: .leading, spacing: 10) {
                Spacer().frame(height: 330)
                Text(Date.now.formatted(.dateTime.locale(DS.ru).weekday(.wide).day().month(.wide)).uppercased())
                    .font(.system(size: 12, weight: .semibold)).tracking(1.2)
                    .foregroundStyle(.white.opacity(0.75))
                if titles.isEmpty {
                    Text("На сегодня свободно")
                        .font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                } else if layout == "focus" {
                    Text("ГЛАВНОЕ").font(.system(size: 11, weight: .semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.7)).padding(.top, 6)
                    Text(titles[0]).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .lineLimit(4).minimumScaleFactor(0.7)
                    if titles.count > 1 {
                        Text("и ещё \(titles.count - 1) на сегодня").font(.system(size: 14, weight: .medium)).foregroundStyle(.white.opacity(0.75)).padding(.top, 4)
                    }
                } else if layout == "minimal" {
                    Text("\(titles.count)").font(.system(size: 64, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(titles.count == 1 ? "дело на сегодня" : "дел на сегодня").font(.system(size: 16, weight: .medium)).foregroundStyle(.white.opacity(0.8))
                } else {
                    ForEach(Array(titles.enumerated()), id: \.offset) { _, title in
                        HStack(spacing: 10) {
                            Circle().strokeBorder(.white.opacity(0.8), lineWidth: 1.6).frame(width: 16, height: 16)
                            Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                Spacer(minLength: 0)
                if showYear { VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Год").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Text("\(Int((progress * 100).rounded()))%").font(.system(size: 11, weight: .bold).monospacedDigit()).foregroundStyle(.white)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.2))
                            Capsule().fill(.white).frame(width: geo.size.width * progress)
                        }
                    }
                    .frame(height: 5)
                }
                .padding(.bottom, 70) } else { Spacer().frame(height: 70) }
            }
            .padding(.horizontal, 24)
        }
        .frame(width: 390, height: 844)
        .clipped()
    }
}
