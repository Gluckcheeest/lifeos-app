import SwiftUI
import SwiftData

/// «Мои привычки» — свои привычки с отметкой за день, серией, галереей шаблонов и архивом.
struct CustomHabitsSection: View {
    let date: Date
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CustomHabit.createdAt) private var all: [CustomHabit]
    @State private var showGallery = false
    @State private var showArchive = false
    @AppStorage("habitSortDone") private var sortDoneLast = true

    private var active: [CustomHabit] {
        let list = all.filter { !$0.isArchived }
        guard sortDoneLast else { return list }
        return list.filter { !$0.isDone(on: date) } + list.filter { $0.isDone(on: date) }
    }
    private var archived: [CustomHabit] { all.filter { $0.isArchived } }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                SectionHeader("Мои привычки", subtitle: active.isEmpty ? nil : "\(active.filter { $0.isDone(on: date) }.count) из \(active.count)")
                Button { showGallery = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(DS.ink)
                        .frame(width: 44, height: 44)
                        .background(DS.surface, in: Circle())
                        .overlay(Circle().strokeBorder(DS.line, lineWidth: 0.5))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Добавить привычку")
            }

            if active.isEmpty {
                VStack(spacing: DS.s12) {
                    EmptyHint(systemImage: "sparkles", text: "Добавь свою привычку: выбери из галереи или создай с нуля.")
                    Button { showGallery = true } label: {
                        Text("Открыть галерею")
                            .font(.system(.subheadline, weight: .semibold))
                            .padding(.horizontal, DS.s16).padding(.vertical, 10)
                            .background(DS.accent, in: Capsule())
                            .foregroundStyle(DS.bg)
                    }
                    .buttonStyle(PressStyle())
                }
                .frame(maxWidth: .infinity)
                .card()
            } else {
                VStack(spacing: 0) {
                    ForEach(active) { habit in
                        CustomHabitRow(habit: habit, date: date)
                        if habit.id != active.last?.id { Divider().overlay(DS.line) }
                    }
                }
                .padding(.horizontal, DS.s16)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
            }

            if !archived.isEmpty {
                Button { withAnimation(DS.Motion.tap) { showArchive.toggle() } } label: {
                    Label(showArchive ? "Скрыть архив" : "Архив (\(archived.count))", systemImage: "archivebox")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(DS.inkSoft)
                }
                if showArchive {
                    ForEach(archived) { habit in
                        HStack {
                            Image(systemName: habit.icon).foregroundStyle(DS.inkSoft)
                            Text(habit.title).foregroundStyle(DS.inkSoft)
                            Spacer()
                            Button("Вернуть") {
                                habit.isArchived = false
                                try? modelContext.save()
                            }
                            .font(.system(.footnote, weight: .semibold))
                            Button(role: .destructive) {
                                modelContext.delete(habit)
                                try? modelContext.save()
                            } label: { Image(systemName: "trash") }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .sheet(isPresented: $showGallery) { HabitGallerySheet() }
    }
}

private struct CustomHabitRow: View {
    @Bindable var habit: CustomHabit
    let date: Date
    @Environment(\.modelContext) private var modelContext
    @State private var showStats = false

    var body: some View {
        HStack(spacing: DS.s12) {
            Image(systemName: habit.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(habit.isDone(on: date) ? DS.bg : DS.ink)
                .frame(width: 40, height: 40)
                .background(habit.isDone(on: date) ? DS.green : DS.surfaceHigh, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.title)
                    .font(.system(.body, weight: .medium))
                    .foregroundStyle(DS.ink)
                if habit.streak > 0 {
                    Label("\(habit.streak) \(PetStore.plural(habit.streak, "день", "дня", "дней")) подряд", systemImage: "flame.fill")
                        .font(.caption).foregroundStyle(DS.inkSoft)
                } else if !habit.quote.isEmpty {
                    Text(habit.quote).font(.caption).foregroundStyle(DS.inkSoft).lineLimit(1)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { showStats = true }
            Spacer(minLength: 0)
            Button {
                withAnimation(DS.Motion.tap) { habit.toggle(on: date) }
                try? modelContext.save()
            } label: {
                Image(systemName: habit.isDone(on: date) ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26))
                    .foregroundStyle(habit.isDone(on: date) ? DS.green : DS.inkSoft)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PressStyle())
            .sensoryFeedback(.success, trigger: habit.isDone(on: date))
            .accessibilityLabel(habit.isDone(on: date) ? "Снять отметку" : "Отметить")
        }
        .padding(.vertical, 6)
        .sheet(isPresented: $showStats) { HabitStatsView(habit: habit) }
        .contextMenu {
            Button { showStats = true } label: { Label("Статистика", systemImage: "chart.bar") }
            Button {
                habit.isArchived = true
                try? modelContext.save()
            } label: { Label("В архив", systemImage: "archivebox") }
            Button(role: .destructive) {
                modelContext.delete(habit)
                try? modelContext.save()
            } label: { Label("Удалить", systemImage: "trash") }
        }
    }
}

/// Галерея шаблонов по категориям + создание своей привычки.
struct HabitGallerySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var existing: [CustomHabit]
    @State private var category = 0
    @State private var creating = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    Button { creating = true } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "plus.circle.fill").font(.system(size: 24))
                            Text("Создать свою привычку").font(.system(.body, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                        .foregroundStyle(DS.ink)
                        .padding(DS.s16)
                        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
                    }
                    .buttonStyle(PressStyle())

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(HabitTemplates.categories.enumerated()), id: \.offset) { index, cat in
                                Button { withAnimation(DS.Motion.tap) { category = index } } label: {
                                    Text(cat.name)
                                        .font(.system(.footnote, weight: .semibold))
                                        .padding(.horizontal, 14).padding(.vertical, 9)
                                        .foregroundStyle(category == index ? DS.bg : DS.ink)
                                        .background(category == index ? DS.accent : DS.surfaceHigh, in: Capsule())
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }

                    VStack(spacing: 0) {
                        let items = HabitTemplates.categories[category].items
                        ForEach(items, id: \.title) { item in
                            let added = existing.contains { $0.title == item.title && !$0.isArchived }
                            HStack(spacing: DS.s12) {
                                Image(systemName: item.icon)
                                    .frame(width: 40, height: 40)
                                    .background(DS.surfaceHigh, in: Circle())
                                    .foregroundStyle(DS.ink)
                                Text(item.title).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink)
                                Spacer()
                                Button {
                                    modelContext.insert(CustomHabit(title: item.title, icon: item.icon))
                                    try? modelContext.save()
                                } label: {
                                    Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                                        .font(.system(size: 26))
                                        .foregroundStyle(added ? DS.green : DS.ink)
                                        .frame(width: 44, height: 44)
                                }
                                .disabled(added)
                            }
                            .padding(.vertical, 4)
                            if item.title != items.last?.title { Divider().overlay(DS.line) }
                        }
                    }
                    .padding(.horizontal, DS.s16)
                    .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
                }
                .padding(DS.s16)
            }
            .warmScreen()
            .navigationTitle("Галерея привычек")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            .navigationDestination(isPresented: $creating) { NewHabitForm(onSaved: { dismiss() }) }
        }
    }
}

private struct NewHabitForm: View {
    var onSaved: () -> Void
    @Environment(\.modelContext) private var modelContext
    @State private var title = ""
    @State private var quote = ""
    @State private var icon = HabitTemplates.icons[0]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s8) {
                    TextField("Название привычки", text: $title).font(DS.title(22))
                    Divider().overlay(DS.line)
                    TextField("Девиз (необязательно)", text: $quote, axis: .vertical)
                        .font(.subheadline).foregroundStyle(DS.inkSoft)
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    Text("Значок").font(.system(.footnote, weight: .semibold)).foregroundStyle(DS.inkSoft)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                        ForEach(HabitTemplates.icons, id: \.self) { name in
                            Button { icon = name } label: {
                                Image(systemName: name)
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(maxWidth: .infinity).frame(height: 46)
                                    .foregroundStyle(icon == name ? DS.bg : DS.ink)
                                    .background(icon == name ? DS.accent : DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                .card()
            }
            .padding(DS.s16)
        }
        .warmScreen()
        .navigationTitle("Новая привычка")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Создать") {
                    let t = title.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    modelContext.insert(CustomHabit(title: t, icon: icon, quote: quote))
                    try? modelContext.save()
                    onSaved()
                }
                .fontWeight(.semibold)
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}
