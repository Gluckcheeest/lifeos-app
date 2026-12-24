import SwiftUI
import WatchConnectivity

@main
struct LifeOSWatchApp: App {
    @StateObject private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchContentView().environmentObject(model)
        }
    }
}

final class WatchModel: NSObject, ObservableObject, WCSessionDelegate {
    @Published var payload: WatchPayload = .empty
    private let cacheKey = "watchPayload"

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let cached = try? JSONDecoder().decode(WatchPayload.self, from: data) {
            payload = cached
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func toggle(_ item: WatchItem) {
        // Сразу меняем на часах, телефон подтвердит свежим снимком.
        if let i = payload.items.firstIndex(where: { $0.id == item.id }) {
            if item.group == "Питомцы" {
                payload.items.remove(at: i)
            } else {
                payload.items[i].done.toggle()
            }
            cache()
        }
        let s = WCSession.default
        let message = [WatchPayload.toggleKey: item.id]
        if s.activationState == .activated, s.isReachable {
            s.sendMessage(message, replyHandler: nil) { _ in s.transferUserInfo(message) }
        } else {
            s.transferUserInfo(message)
        }
    }

    private func cache() {
        if let data = try? JSONEncoder().encode(payload) { UserDefaults.standard.set(data, forKey: cacheKey) }
    }

    private func receive(_ context: [String: Any]) {
        guard let data = context[WatchPayload.contextKey] as? Data,
              let value = try? JSONDecoder().decode(WatchPayload.self, from: data) else { return }
        DispatchQueue.main.async {
            self.payload = value
            self.cache()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        receive(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }
}

struct WatchContentView: View {
    @EnvironmentObject var model: WatchModel

    private func items(_ group: String) -> [WatchItem] { model.payload.items.filter { $0.group == group } }

    var body: some View {
        NavigationStack {
            List {
                if model.payload.items.isEmpty {
                    Text("Открой Life OS на телефоне, чтобы загрузить дела.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                section("Питомцы")
                section("Привычки")
            }
            .navigationTitle("Сегодня")
        }
    }

    @ViewBuilder
    private func section(_ group: String) -> some View {
        let list = items(group)
        if !list.isEmpty {
            Section(group) {
                ForEach(list) { item in
                    Button { model.toggle(item) } label: { row(item) }
                }
            }
        }
    }

    private func row(_ item: WatchItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(item.done ? Color.green : Color.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.system(.footnote, weight: .semibold)).lineLimit(2)
                if !item.detail.isEmpty { Text(item.detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
        .opacity(item.done ? 0.6 : 1)
    }
}
