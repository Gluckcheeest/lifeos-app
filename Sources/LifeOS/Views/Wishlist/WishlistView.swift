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
                ScreenHeader(title: "Wishlist", subtitle: "\(items.filter { !$0.isArchived }.count) желаний") {
                    CircleIconButton(systemImage: "plus") {
                        let item = WishItem(title: "")
                        modelContext.insert(item)
                        editing = item
                    }
                }
                Picker("", selection: $showArchive) {
                    Text("Хочу").tag(false)
                    Text("Архив").tag(true)
                }
                .pickerStyle(.segmented)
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
        .sheet(item: $editing) { item in NavigationStack { WishEditView(item: item) } }
    }

    private func section(_ title: String, _ list: [WishItem]) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title.uppercased()).font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(list) { item in
                    Button { editing = item } label: { tile(item) }.buttonStyle(PressStyle())
                }
            }
        }
    }

    private func tile(_ item: WishItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let data = item.photoData {
                CoverImage(data: data, height: 110)
            } else {
                Rectangle().fill(DS.surfaceHigh).frame(height: 110)
                    .overlay(Image(systemName: "gift").font(.title).foregroundStyle(DS.inkSoft))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title.isEmpty ? "Без названия" : item.title).font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.ink).lineLimit(2)
                if let p = item.price { Text(p.formatted(.number.precision(.fractionLength(0)))).font(DS.number(13)).foregroundStyle(DS.inkSoft) }
                if !item.priority.isEmpty { Text(item.priority).font(.caption2).foregroundStyle(DS.pink) }
                if item.price != nil && item.savedAmount > 0 { ProgressView(value: item.savedProgress).tint(DS.green) }
                if item.isArchived && !item.archiveReason.isEmpty { Text(item.archiveReason).font(.caption2).foregroundStyle(DS.inkSoft) }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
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
                    item.price = Double(priceText.replacingOccurrences(of: ",", with: "."))
                    try? modelContext.save(); dismiss()
                }
            }
        }
    }
}
