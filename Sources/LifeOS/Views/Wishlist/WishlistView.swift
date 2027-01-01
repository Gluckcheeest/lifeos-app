import SwiftUI
import SwiftData

/// «Wishlist»: желания по категориям с фото, ценой и архивом.
struct WishlistView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WishItem.date, order: .reverse) private var items: [WishItem]
    @State private var showArchive = false
    @State private var editing: WishItem?

    private var shown: [WishItem] { items.filter { $0.isArchived == showArchive } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Желания", subtitle: "\(items.filter { !$0.isArchived }.count) желаний") {
                    CircleIconButton(systemImage: "plus") {
                        let item = WishItem(title: "")
                        modelContext.insert(item)
                        editing = item
                    }
                }
                AuroraHero(gamma: .tasks, caption: "Хочу", value: "\(items.filter { !$0.isArchived }.count)",
                           subtitle: "Накоплено: \(Int(items.filter { !$0.isArchived }.reduce(0) { $0 + $1.savedAmount }))", icon: "gift")
                    .appear(0)
                AuroraSegmented(selection: $showArchive, items: [(false, "Хочу"), (true, "Архив")])
                if shown.isEmpty { EmptyHint(systemImage: "gift", text: "Здесь пока пусто.").card() }
                ForEach(WishItem.categories, id: \.self) { cat in
                    let list = shown.filter { $0.category == cat }
                    if !list.isEmpty { section(cat, list) }
                }
                let other = shown.filter { !WishItem.categories.contains($0.category) }
                if !other.isEmpty { section("Другое", other) }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .sheet(item: $editing, onDismiss: removeBlank) { item in NavigationStack { WishEditView(item: item) } }
    }

    /// Убирает пустые записи, созданные кнопкой «+», если окно закрыли без ввода.
    private func removeBlank() {
        for item in items where item.title.trimmingCharacters(in: .whitespaces).isEmpty { modelContext.delete(item) }
        try? modelContext.save()
    }

    private func section(_ title: String, _ list: [WishItem]) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            LazyVGrid(columns: list.count == 1 ? [GridItem(.flexible())] : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(list) { item in
                    Button { editing = item } label: { tile(item) }.buttonStyle(PressStyle())
                }
            }
        }
    }

    private func tile(_ item: WishItem) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let data = item.photoData {
                CoverImage(data: data, height: 150)
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom))
            } else {
                Image(systemName: "gift.fill").font(.system(size: 34)).foregroundStyle(.white.opacity(0.35))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(DS.s12)
            }
            VStack(alignment: .leading, spacing: 3) {
                if !item.priority.isEmpty {
                    Text(item.priority.uppercased()).font(.system(size: 9, weight: .bold)).tracking(0.8)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.white.opacity(0.22), in: Capsule())
                }
                Text(item.title.isEmpty ? "Без названия" : item.title).font(.system(.subheadline, weight: .semibold)).lineLimit(2)
                if let p = item.price { Text(p.formatted(.number.precision(.fractionLength(0)))).font(DS.number(13)).opacity(0.9) }
                if item.price != nil && item.savedAmount > 0 { ProgressView(value: item.savedProgress).tint(.white) }
                if item.isArchived && !item.archiveReason.isEmpty { Text(item.archiveReason).font(.caption2).opacity(0.85) }
            }
            .foregroundStyle(.white)
            .padding(DS.s12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150)
        .glowTile(Gamma.forName(item.category.isEmpty ? item.title : item.category), tl: 24, tr: 24, br: 24, bl: 24)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .appear(abs(item.title.hashValue) % 6)
    }
}

struct WishEditView: View {
    @Bindable var item: WishItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var priceText = ""

    var body: some View {
        Form {
            TextField("Название", text: $item.title)
            Picker("Категория", selection: $item.category) {
                Text("—").tag("")
                ForEach(WishItem.categories, id: \.self) { Text($0).tag($0) }
            }
            TextField("Цена", text: $priceText).keyboardType(.decimalPad)
            Picker("Приоритет", selection: $item.priority) {
                Text("—").tag("")
                ForEach(WishItem.priorities, id: \.self) { Text($0).tag($0) }
            }
            Stepper("Насколько хочу: \(item.wantLevel)/5", value: $item.wantLevel, in: 1...5)
            TextField("Где купить", text: $item.store)
            DatePicker("Хочу к дате", selection: Binding(get: { item.targetDate ?? .now }, set: { item.targetDate = $0 }), displayedComponents: .date)
            Stepper("Накоплено: \(Int(item.savedAmount))", value: $item.savedAmount, in: 0...1_000_000, step: 10)
            TextField("Ссылка", text: $item.link).textInputAutocapitalization(.never).keyboardType(.URL)
            DatePicker("Дата", selection: $item.date, displayedComponents: .date)
            TextField("Заметки", text: $item.notes, axis: .vertical)
            Section("Фото") {
                if let data = item.photoData { CoverImage(data: data, height: 140).listRowInsets(EdgeInsets()) }
                CoverPicker(data: $item.photoData) { Label("Выбрать фото", systemImage: "photo") }
            }
            Section("Архив") {
                Toggle("В архиве", isOn: $item.isArchived)
                if item.isArchived {
                    Picker("Причина", selection: $item.archiveReason) {
                        Text("—").tag("")
                        ForEach(WishItem.archiveReasons, id: \.self) { Text($0).tag($0) }
                    }
                }
            }
            Button("Удалить", role: .destructive) { modelContext.delete(item); try? modelContext.save(); dismiss() }
        }
        .glassForm()
        .navigationTitle("Желание")
        .onAppear { if let p = item.price { priceText = String(Int(p)) } }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    FlightCenter.shared.fire("Желание сохранено", icon: "gift.fill")
                    item.price = Double(priceText.replacingOccurrences(of: ",", with: "."))
                    try? modelContext.save(); dismiss()
                }
            }
        }
    }
}
