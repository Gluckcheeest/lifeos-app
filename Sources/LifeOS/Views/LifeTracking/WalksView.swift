import SwiftUI
import SwiftData
import MapKit
import CoreLocation

/// «Прогулки»: запись маршрута на карте и история пройденного.
struct WalksView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WalkRecord.date, order: .reverse) private var walks: [WalkRecord]
    @State private var tracking = false
    @State private var opened: PetWalkResult?

    private var totalKm: Double { walks.reduce(0) { $0 + $1.distance } / 1000 }
    private var totalMinutes: Int { walks.reduce(0) { $0 + $1.minutes } }

    private func result(_ w: WalkRecord) -> PetWalkResult {
        PetWalkResult(names: ["Моя прогулка"], date: w.date, minutes: w.minutes, distance: w.distance, coords: PetRouteStore.decode(w.routeData))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Прогулки", subtitle: "Маршруты на карте")

                Button { tracking = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "figure.walk")
                        Text("Начать прогулку").font(.system(.headline, weight: .bold))
                    }
                    .foregroundStyle(DS.onLime)
                    .frame(maxWidth: .infinity).padding(.vertical, 18)
                    .background(DS.lime, in: Capsule())
                }
                .buttonStyle(PressStyle())

                HStack(spacing: DS.s12) {
                    tile(String(format: "%.1f", totalKm).replacingOccurrences(of: ".", with: ","), "км всего")
                    tile("\(walks.count)", "прогулок")
                    tile("\(totalMinutes / 60) ч \(totalMinutes % 60) м", "в пути")
                }

                if walks.isEmpty {
                    EmptyHint(systemImage: "map", text: "Запиши первую прогулку: маршрут сохранится и появится здесь.")
                        .frame(maxWidth: .infinity).card()
                } else {
                    SectionHeader("История")
                    VStack(spacing: 0) {
                        ForEach(walks) { w in
                            Button { opened = result(w) } label: { row(w) }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        modelContext.delete(w); try? modelContext.save()
                                    } label: { Label("Удалить", systemImage: "trash") }
                                }
                            if w.id != walks.last?.id { Divider().overlay(DS.line) }
                        }
                    }
                    .padding(.horizontal, DS.s16)
                    .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $tracking) { PersonWalkTrackerView() }
        .sheet(item: $opened) { PetWalkSummaryView(result: $0) }
    }

    private func tile(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(DS.number(22)).foregroundStyle(DS.ink).minimumScaleFactor(0.7).lineLimit(1)
            Text(caption).font(.caption).foregroundStyle(DS.inkSoft)
        }
        .frame(maxWidth: .infinity).card(padding: 12)
    }

    private func row(_ w: WalkRecord) -> some View {
        let coords = PetRouteStore.decode(w.routeData)
        return HStack(spacing: DS.s12) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.rS, style: .continuous).fill(DS.surfaceHigh)
                if coords.count > 1 {
                    PetRouteShape(coords: coords)
                        .stroke(DS.green, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .padding(8)
                } else {
                    Image(systemName: "figure.walk").foregroundStyle(DS.inkSoft)
                }
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: "%.2f км", w.distance / 1000).replacingOccurrences(of: ".", with: ","))
                    .font(.system(.body, weight: .semibold)).foregroundStyle(DS.ink)
                Text(w.date.formatted(.dateTime.locale(DS.ru).day().month(.wide).hour().minute()) + " · \(w.minutes) мин")
                    .font(.caption).foregroundStyle(DS.inkSoft)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(DS.inkSoft)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// Запись прогулки человека: карта, таймер, дистанция. Использует тот же рекордер, что и прогулки с питомцем.
struct PersonWalkTrackerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @StateObject private var rec = WalkRecorder()
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var result: PetWalkResult?

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $camera) {
                UserAnnotation()
                if rec.coordinates.count > 1 {
                    MapPolyline(coordinates: rec.coordinates).stroke(DS.lime, lineWidth: 6)
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .mapControls { }
            .overlay(LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false))

            VStack(spacing: 0) {
                HStack {
                    if rec.state == .idle {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 40, height: 40).background(.ultraThinMaterial, in: Circle())
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, DS.s16).padding(.top, 58)
                Spacer()
                VStack(spacing: DS.s16) {
                    if rec.state == .idle { startPanel } else { livePanel }
                }
                .padding(DS.s16).padding(.bottom, DS.s16)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous))
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear { rec.prepare() }
        .onDisappear { rec.teardown() }
        .sheet(item: $result, onDismiss: { dismiss() }) { PetWalkSummaryView(result: $0) }
        .sensoryFeedback(.impact, trigger: rec.state)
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
            Button { rec.start() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                    Text("Начать").font(.system(.headline, weight: .bold))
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

    private func finish() {
        let start = rec.startDate ?? Date.now
        let minutes = max(1, Int((rec.elapsed / 60).rounded()))
        let coords = rec.coordinates
        let distance = rec.distance
        rec.finish()
        let walk = WalkRecord()
        walk.date = start; walk.minutes = minutes; walk.distance = distance
        walk.routeData = PetRouteStore.encode(coords)
        modelContext.insert(walk)
        try? modelContext.save()
        FlightCenter.shared.fire("Прогулка записана", icon: "figure.walk")
        result = PetWalkResult(names: ["Моя прогулка"], date: start, minutes: minutes, distance: distance, coords: coords)
    }
}
