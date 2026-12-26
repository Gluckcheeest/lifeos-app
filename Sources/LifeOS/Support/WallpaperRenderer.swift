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

    @MainActor
    static func image(titles: [String], style: String, background: UIImage? = nil) -> UIImage? {
        let view = WallpaperView(titles: titles, gamma: gamma(for: style), background: background, progress: yearProgress)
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
                VStack(alignment: .leading, spacing: 6) {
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
                .padding(.bottom, 70)
            }
            .padding(.horizontal, 24)
        }
        .frame(width: 390, height: 844)
        .clipped()
    }
}
