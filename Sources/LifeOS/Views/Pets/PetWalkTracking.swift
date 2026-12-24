import SwiftUI
import SwiftData
import MapKit
import CoreLocation

// MARK: - Маршрут

enum PetRouteStore {
    static func encode(_ coords: [CLLocationCoordinate2D], limit: Int = 400) -> Data? {
        guard coords.count > 1 else { return nil }
        var list = coords
        if list.count > limit {
            let step = Double(list.count - 1) / Double(limit - 1)
            list = (0..<limit).map { coords[Int((Double($0) * step).rounded())] }
        }
        return try? JSONEncoder().encode(list.map { [$0.latitude, $0.longitude] })
    }

    static func decode(_ data: Data?) -> [CLLocationCoordinate2D] {
        guard let data, let pairs = try? JSONDecoder().decode([[Double]].self, from: data) else { return [] }
        return pairs.compactMap { $0.count == 2 ? CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) : nil }
    }
}

/// Рисует маршрут линией, вписанной в рамку.
struct PetRouteShape: Shape {
    let coords: [CLLocationCoordinate2D]

    func path(in rect: CGRect) -> Path {
        guard coords.count > 1 else { return Path() }
        let lat0 = coords.map { $0.latitude }.reduce(0, +) / Double(coords.count)
        let k = cos(lat0 * .pi / 180)
        let xs = coords.map { $0.longitude * k }
        let ys = coords.map { -$0.latitude }
        let minX = xs.min() ?? 0, maxX = xs.max() ?? 0
        let minY = ys.min() ?? 0, maxY = ys.max() ?? 0
        let w = max(maxX - minX, 1e-9), h = max(maxY - minY, 1e-9)
        let scale = min(rect.width / w, rect.height / h)
        let ox = rect.minX + (rect.width - w * scale) / 2
        let oy = rect.minY + (rect.height - h * scale) / 2
        var p = Path()
        for i in 0..<coords.count {
            let pt = CGPoint(x: ox + (xs[i] - minX) * scale, y: oy + (ys[i] - minY) * scale)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}

// MARK: - Запись прогулки

final class WalkRecorder: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State { case idle, running, paused }

    @Published var state: State = .idle
    @Published var coordinates: [CLLocationCoordinate2D] = []
    @Published var distance: Double = 0
    @Published var elapsed: TimeInterval = 0
    @Published var status: CLAuthorizationStatus = .notDetermined
    @Published var hasFix = false

    private let manager = CLLocationManager()
    private var last: CLLocation?
    private var lastTick: Date?
    private var timer: Timer?
    private(set) var startDate: Date?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.activityType = .fitness
        status = manager.authorizationStatus
    }

    var authorized: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }

    func prepare() {
        if status == .notDetermined { manager.requestWhenInUseAuthorization() }
        else if authorized { manager.startUpdatingLocation() }
    }

    func teardown() {
        timer?.invalidate()
        if state == .idle { manager.stopUpdatingLocation() }
    }

    func start() {
        guard authorized else { return }
        coordinates = []
        distance = 0
        elapsed = 0
        last = nil
        startDate = .now
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        state = .running
        beginTimer()
    }

    func pause() {
        state = .paused
        timer?.invalidate()
        last = nil
    }

    func resume() {
        state = .running
        beginTimer()
    }

    func finish() {
        timer?.invalidate()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        state = .idle
    }

    private func beginTimer() {
        lastTick = .now
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, self.state == .running else { return }
            let now = Date.now
            self.elapsed += now.timeIntervalSince(self.lastTick ?? now)
            self.lastTick = now
        }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if authorized { manager.startUpdatingLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        hasFix = true
        guard state == .running else { return }
        for loc in locations {
            guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy <= 40 else { continue }
            if let prev = last {
                let d = loc.distance(from: prev)
                let dt = max(loc.timestamp.timeIntervalSince(prev.timestamp), 1)
                if d < 3 || d / dt > 12 { continue }
                distance += d
            }
            last = loc
            coordinates.append(loc.coordinate)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

// MARK: - Итог прогулки

struct PetWalkResult: Identifiable {
    let id = UUID()
    let names: [String]
    let date: Date
    let minutes: Int
    let distance: Double
    let coords: [CLLocationCoordinate2D]

    var km: String { String(format: "%.2f", distance / 1000).replacingOccurrences(of: ".", with: ",") }
    var title: String { names.joined(separator: " и ") }
    var pace: String {
        guard distance > 50, minutes > 0 else { return "—" }
        let secPerKm = Double(minutes) * 60 / (distance / 1000)
        return String(format: "%d:%02d", Int(secPerKm) / 60, Int(secPerKm) % 60)
    }

    init(names: [String], date: Date, minutes: Int, distance: Double, coords: [CLLocationCoordinate2D]) {
        self.names = names
        self.date = date
        self.minutes = minutes
        self.distance = distance
        self.coords = coords
    }

    init(record: PetRecord, name: String) {
        self.init(names: [name], date: record.date, minutes: Int(record.value), distance: record.distance, coords: PetRouteStore.decode(record.routeData))
    }
}

/// Карточка для шеринга: свой стиль, без подложки карты.
struct PetWalkCard: View {
    let result: PetWalkResult

    var body: some View {
        ZStack {
            LinearGradient(colors: Gamma.pets.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            LinearGradient(colors: [.clear, Gamma.pets.glow.opacity(0.85)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                Text("ПРОГУЛКА · " + result.date.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated)).uppercased())
                    .font(.system(size: 12, weight: .bold)).tracking(1.2).foregroundStyle(.white.opacity(0.85))
                Text(result.title).font(DS.title(30)).foregroundStyle(.white).lineLimit(2).padding(.top, 6)
                Spacer(minLength: 12)
                if result.coords.count > 1 {
                    PetRouteShape(coords: result.coords)
                        .stroke(DS.lime, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                        .shadow(color: DS.lime.opacity(0.6), radius: 10)
                        .padding(8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                } else {
                    Image(systemName: "pawprint.fill").font(.system(size: 80)).foregroundStyle(.white.opacity(0.35))
                        .frame(maxWidth: .infinity).frame(height: 230)
                }
                Spacer(minLength: 12)
                HStack(alignment: .top) {
                    stat(result.km, "км")
                    Spacer()
                    stat("\(result.minutes)", "мин")
                    Spacer()
                    stat(result.pace, "мин/км")
                }
            }
            .padding(24)
        }
        .frame(width: 320, height: 460)
        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(DS.number(30)).foregroundStyle(.white)
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
        }
    }
}

struct PetWalkSummaryView: View {
    let result: PetWalkResult
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s16) {
                    PetWalkCard(result: result)
                        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
                    if let image {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("Прогулка", image: Image(uiImage: image))) {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.arrow.up")
                                Text("Поделиться").font(.system(.subheadline, weight: .bold))
                            }
                            .foregroundStyle(DS.onLime)
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(DS.lime, in: Capsule())
                        }
                    }
                }
                .padding(DS.s16)
            }
            .warmScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            .onAppear(perform: render)
        }
    }

    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: PetWalkCard(result: result))
        renderer.scale = 3
        image = renderer.uiImage
    }
}

// MARK: - Экран записи

struct PetWalkTrackerView: View {
    let pets: [Pet]
    let initial: Pet
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @StateObject private var rec = WalkRecorder()
    @State private var selected: Set<UUID> = []
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var result: PetWalkResult?

    var body: some View {
        ZStack(alignment: .bottom) {
            map
            VStack(spacing: 0) {
                topBar
                Spacer()
                panel
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear {
            if selected.isEmpty { selected = [initial.id] }
            rec.prepare()
        }
        .onDisappear { rec.teardown() }
        .sheet(item: $result, onDismiss: { dismiss() }) { r in PetWalkSummaryView(result: r) }
        .sensoryFeedback(.impact, trigger: rec.state)
    }

    private var map: some View {
        Map(position: $camera) {
            UserAnnotation()
            if rec.coordinates.count > 1 {
                MapPolyline(coordinates: rec.coordinates).stroke(DS.lime, lineWidth: 6)
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControls { }
        .overlay(LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false))
    }

    private var topBar: some View {
        HStack {
            if rec.state == .idle {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 40, height: 40).background(.ultraThinMaterial, in: Circle())
                }
            }
            Spacer()
            if rec.state != .idle {
                HStack(spacing: 6) {
                    Circle().fill(rec.state == .running ? DS.lime : DS.yellow).frame(width: 8, height: 8)
                    Text(rec.state == .running ? "Идёт прогулка" : "Пауза").font(.system(.footnote, weight: .bold)).foregroundStyle(.white)
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
            }
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, DS.s16)
        .padding(.top, 58)
    }

    // MARK: Нижняя панель

    private var panel: some View {
        VStack(spacing: DS.s16) {
            if rec.state == .idle { startPanel } else { livePanel }
        }
        .padding(DS.s16)
        .padding(.bottom, DS.s16)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous))
    }

    @ViewBuilder
    private var startPanel: some View {
        if rec.status == .denied || rec.status == .restricted {
            Text("Нет доступа к геолокации. Разреши её в настройках, чтобы записывать маршрут.")
                .font(.footnote).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
            Button("Открыть настройки") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.system(.subheadline, weight: .bold))
        } else {
            if pets.count > 1 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("КТО ГУЛЯЕТ").font(.system(size: 11, weight: .semibold)).tracking(0.8).foregroundStyle(.white.opacity(0.7))
                    FlowLayout(spacing: 8) {
                        ForEach(pets) { p in
                            Button {
                                if selected.contains(p.id) { if selected.count > 1 { selected.remove(p.id) } } else { selected.insert(p.id) }
                            } label: { AuroraChip(text: p.emoji + " " + p.name, active: selected.contains(p.id)) }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button { rec.start() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                    Text("Начать прогулку").font(.system(.headline, weight: .bold))
                }
                .foregroundStyle(DS.onLime)
                .frame(maxWidth: .infinity).padding(.vertical, 18)
                .background(DS.lime, in: Capsule())
            }
            .buttonStyle(PressStyle())
            .opacity(rec.authorized && rec.hasFix ? 1 : 0.55)
            .disabled(!(rec.authorized && rec.hasFix))
            if !rec.hasFix && rec.authorized {
                Text("Ищу сигнал GPS…").font(.caption).foregroundStyle(.white.opacity(0.7))
            }
        }
    }

    private var livePanel: some View {
        VStack(spacing: DS.s16) {
            HStack(alignment: .top) {
                liveStat(timeText(rec.elapsed), "время")
                Spacer()
                liveStat(String(format: "%.2f", rec.distance / 1000).replacingOccurrences(of: ".", with: ","), "км")
                Spacer()
                liveStat(paceText, "мин/км")
            }
            HStack(spacing: DS.s12) {
                Button { rec.state == .running ? rec.pause() : rec.resume() } label: {
                    Text(rec.state == .running ? "Пауза" : "Продолжить").font(.system(.headline, weight: .bold))
                        .foregroundStyle(DS.onLime).frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(DS.lime, in: Capsule())
                }
                Button { finish() } label: {
                    Text("Завершить").font(.system(.headline, weight: .bold))
                        .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(.white.opacity(0.18), in: Capsule())
                }
            }
            .buttonStyle(PressStyle())
        }
    }

    private func liveStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(DS.number(38)).foregroundStyle(.white).monospacedDigit()
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
        }
    }

    private func timeText(_ t: TimeInterval) -> String {
        let s = Int(t)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60)
    }

    private var paceText: String {
        guard rec.distance > 50, rec.elapsed > 0 else { return "—" }
        let sec = rec.elapsed / (rec.distance / 1000)
        return String(format: "%d:%02d", Int(sec) / 60, Int(sec) % 60)
    }

    // MARK: Сохранение

    private func finish() {
        let start = rec.startDate ?? Date.now
        let minutes = max(1, Int((rec.elapsed / 60).rounded()))
        let coords = rec.coordinates
        let distance = rec.distance
        rec.finish()
        let chosen = pets.filter { selected.contains($0.id) }
        let route = PetRouteStore.encode(coords)
        for p in chosen {
            let log = PetRecord(petID: p.id, kind: PetKind.routineLog.rawValue, date: start)
            log.extra = "extra"
            log.category = "Прогулка"
            log.title = "Прогулка"
            log.value = Double(minutes)
            log.unit = "мин"
            log.distance = distance
            log.routeData = route
            modelContext.insert(log)
        }
        try? modelContext.save()
        FlightCenter.shared.fire("Прогулка записана", icon: "figure.walk")
        result = PetWalkResult(names: chosen.map { $0.name }, date: start, minutes: minutes, distance: distance, coords: coords)
    }
}

/// Кольцо дневной цели.
struct PetGoalRing: View {
    let progress: Double
    let value: String
    let caption: String

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.22), lineWidth: 10)
            Circle().trim(from: 0, to: min(max(progress, 0.001), 1))
                .stroke(DS.lime, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(DS.Motion.move, value: progress)
            VStack(spacing: 0) {
                Text(value).font(DS.number(22)).foregroundStyle(.white)
                Text(caption).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
            }
        }
        .frame(width: 92, height: 92)
    }
}
