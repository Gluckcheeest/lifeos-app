import SwiftUI

/// Карточка погоды для главной: температура, «что надеть», тап — выбор города.
struct WeatherCard: View {
    @AppStorage("cityName") private var cityName = ""
    @AppStorage("cityLat") private var lat = 0.0
    @AppStorage("cityLon") private var lon = 0.0
    @AppStorage("tempUnit") private var unit = "C"
    @StateObject private var store = WeatherStore.shared
    @State private var showPicker = false

    var body: some View {
        Group {
            if cityName.isEmpty {
                Button { showPicker = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "cloud.sun.fill").font(.system(size: 22)).foregroundStyle(DS.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Погода").font(.system(.headline)).foregroundStyle(DS.ink)
                            Text("Выбери город — покажем, что надеть").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft)
                    }
                    .card()
                }
                .buttonStyle(PressStyle())
            } else if let w = store.now {
                Button { showPicker = true } label: { content(w) }
                    .buttonStyle(PressStyle())
            } else {
                HStack(spacing: 12) {
                    if store.failed {
                        Image(systemName: "wifi.slash").foregroundStyle(DS.inkSoft)
                        Text("Погода недоступна").font(.footnote).foregroundStyle(DS.inkSoft)
                    } else {
                        ProgressView()
                        Text("Загружаем погоду…").font(.footnote).foregroundStyle(DS.inkSoft)
                    }
                    Spacer()
                }
                .card()
            }
        }
        .task(id: "\(lat),\(lon),\(unit)") {
            await store.refresh(lat: lat, lon: lon, fahrenheit: unit == "F")
        }
        .sheet(isPresented: $showPicker) { CityPickerView() }
    }

    private func content(_ w: WeatherNow) -> some View {
        let wear = w.wear
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: w.symbol)
                    .font(.system(size: 34))
                    .symbolRenderingMode(.multicolor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Int(w.temp.rounded()))°").font(DS.number(36)).foregroundStyle(DS.ink)
                    Text("\(cityName) · \(w.title)").font(.footnote).foregroundStyle(DS.inkSoft).lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("↑ \(Int(w.high.rounded()))°").font(.footnote.weight(.medium)).foregroundStyle(DS.ink)
                    Text("↓ \(Int(w.low.rounded()))°").font(.footnote).foregroundStyle(DS.inkSoft)
                }
            }
            HStack(spacing: 10) {
                Image(systemName: wear.symbol).foregroundStyle(DS.accent).frame(width: 24)
                Text(wear.text).font(.footnote).foregroundStyle(DS.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(DS.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
        }
        .card()
    }
}

/// Выбор города и единиц измерения.
struct CityPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("cityName") private var cityName = ""
    @AppStorage("cityLat") private var lat = 0.0
    @AppStorage("cityLon") private var lon = 0.0
    @AppStorage("tempUnit") private var unit = "C"

    @State private var query = ""
    @State private var results: [CityResult] = []
    @State private var searching = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Единицы", selection: $unit) {
                        Text("°C").tag("C")
                        Text("°F").tag("F")
                    }
                    .pickerStyle(.segmented)
                }
                if !cityName.isEmpty {
                    Section("Сейчас") {
                        HStack {
                            Text(cityName)
                            Spacer()
                            Button("Убрать", role: .destructive) {
                                cityName = ""; lat = 0; lon = 0
                                WeatherStore.shared.now = nil
                            }
                        }
                    }
                }
                Section("Найти город") {
                    TextField("Название города", text: $query)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                    if searching { ProgressView() }
                    ForEach(results) { city in
                        Button {
                            cityName = city.name
                            lat = city.lat
                            lon = city.lon
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(city.name).foregroundStyle(DS.ink)
                                if !city.country.isEmpty {
                                    Text(city.country).font(.footnote).foregroundStyle(DS.inkSoft)
                                }
                            }
                        }
                    }
                }
            }
            .glassForm()
            .navigationTitle("Город")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            .task(id: query) {
                try? await Task.sleep(nanoseconds: 350_000_000)
                if Task.isCancelled { return }
                searching = true
                let found = await WeatherStore.search(query)
                if Task.isCancelled { return }
                results = found
                searching = false
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Отдельный экран погоды из меню «Ещё».
struct WeatherScreen: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Погода", subtitle: "Что надеть сегодня")
                WeatherCard()
                Text("Данные: Open-Meteo. Совет считается по ощущаемой температуре и осадкам.")
                    .font(.caption).foregroundStyle(DS.inkSoft).padding(.horizontal, 4)
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .toolbar(.hidden, for: .navigationBar)
    }
}
