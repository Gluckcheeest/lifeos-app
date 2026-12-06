import SwiftUI
import SwiftData

/// «Сферы жизни»: колесо баланса (радар) и карточки сфер с оценкой 0–10.
struct LifeAreasListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LifeArea.name) private var allAreas: [LifeArea]
    @State private var isPresentingNewArea = false
    @State private var showArchive = false

    private var areas: [LifeArea] { allAreas.filter { $0.isArchived == showArchive } }

    private var average: Double {
        areas.isEmpty ? 0 : Double(areas.map(\.score).reduce(0, +)) / Double(areas.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Сферы жизни", subtitle: "Колесо баланса") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewArea = true }
                }

                HStack(spacing: 8) {
                    ForEach([(false, "В фокусе"), (true, "Архив")], id: \.0) { flag, title in
                        Button { withAnimation(DS.Motion.tap) { showArchive = flag } } label: {
                            Chip(text: title, color: DS.ink, filled: showArchive == flag)
                        }.buttonStyle(PressStyle())
                    }
                }

                if areas.count >= 3 && !showArchive {
                    VStack(spacing: DS.s8) {
                        BalanceWheel(areas: areas).frame(height: 280)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(average.formatted(.number.precision(.fractionLength(1))))
                                .font(DS.number(34))
                                .contentTransition(.numericText(value: average))
                            Text("средний баланс из 10").font(.footnote).foregroundStyle(DS.inkSoft)
                        }
                    }
                    .card()
                }

                if areas.isEmpty {
                    EmptyHint(systemImage: "chart.pie", text: showArchive ? "Архив пуст." : "Добавь сферы жизни — здоровье, финансы, отношения.").card()
                }

                ForEach(areas) { area in
                    NavigationLink(value: area) { LifeAreaCard(area: area) }
                        .buttonStyle(PressStyle())
                        .contextMenu {
                            Button(area.isArchived ? "Вернуть из архива" : "В архив", systemImage: "archivebox") {
                                withAnimation { area.isArchived.toggle() }; try? modelContext.save()
                            }
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                modelContext.delete(area); try? modelContext.save()
                            }
                        }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: LifeArea.self) { LifeAreaDetailView(area: $0) }
        .sheet(isPresented: $isPresentingNewArea) {
            NavigationStack { LifeAreaEditView(area: nil) }
        }
    }
}

private struct BalanceWheel: View {
    let areas: [LifeArea]

    private func point(_ index: Int, value: Double, in size: CGSize) -> CGPoint {
        let n = Double(areas.count)
        let angle = (Double(index) / n) * 2 * .pi - .pi / 2
        let radius = min(size.width, size.height) / 2 - 36
        let r = radius * value
        return CGPoint(x: size.width / 2 + CGFloat(cos(angle)) * r, y: size.height / 2 + CGFloat(sin(angle)) * r)
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { level in
                    Path { p in
                        for i in areas.indices {
                            let pt = point(i, value: level, in: size)
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                        p.closeSubpath()
                    }
                    .stroke(DS.line, lineWidth: 0.7)
                }
                Path { p in
                    for i in areas.indices {
                        let pt = point(i, value: Double(areas[i].score) / 10, in: size)
                        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                    }
                    p.closeSubpath()
                }
                .fill(DS.accent.opacity(0.22))
                .overlay(
                    Path { p in
                        for i in areas.indices {
                            let pt = point(i, value: Double(areas[i].score) / 10, in: size)
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                        p.closeSubpath()
                    }
                    .stroke(DS.accent, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                )
                .animation(DS.Motion.move, value: areas.map(\.score))

                ForEach(Array(areas.enumerated()), id: \.offset) { i, area in
                    let pt = point(i, value: 1.18, in: size)
                    Text(area.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(DS.inkSoft)
                        .frame(width: 70)
                        .position(pt)
                }
            }
        }
    }
}

private struct LifeAreaCard: View {
    let area: LifeArea

    var body: some View {
        HStack(spacing: DS.s16) {
            ZStack {
                ProgressRing(value: Double(area.score) / 10, lineWidth: 6, color: .white)
                Text("\(area.score)").font(DS.number(16)).foregroundStyle(.white)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 4) {
                Text(area.name).font(.system(.headline, weight: .semibold)).foregroundStyle(.white)
                Text("\(area.goals.count) целей · \(area.ideas.count) проектов · \(area.books.count) книг")
                    .font(.footnote).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.white.opacity(0.85))
        }
        .padding(DS.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glowTile(Gamma.forName(area.name), tl: 26, tr: 40, br: 26, bl: 26)
    }

    private var scoreColor: Color {
        area.score >= 7 ? DS.green : (area.score >= 5 ? DS.yellow : DS.red)
    }
}

private struct LifeAreaDetailView: View {
    @Bindable var area: LifeArea
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack(spacing: DS.s16) {
                    ZStack {
                        ProgressRing(value: area.progress, lineWidth: 8, color: DS.green)
                        Text("\(Int(area.progress * 100))%").font(DS.number(15))
                    }.frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Название", text: $area.name).font(DS.title(24))
                        Text("Прогресс по целям сферы").font(.footnote).foregroundStyle(DS.inkSoft)
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    Text("ОЦЕНКА СФЕРЫ").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    HStack {
                        Text("\(area.score)")
                            .font(DS.number(48))
                            .contentTransition(.numericText(value: Double(area.score)))
                        Text("/ 10").foregroundStyle(DS.inkSoft)
                        Spacer()
                        Stepper("", value: $area.score.animation(DS.Motion.tap), in: 0...10).labelsHidden()
                    }
                }
                .card()
                .sensoryFeedback(.selection, trigger: area.score)

                group("Цели", icon: "target", items: area.goals.map(\.title))
                group("Проекты и идеи", icon: "lightbulb", items: area.ideas.map(\.title))
                group("Книги", icon: "book", items: area.books.map(\.title))

                Button {
                    withAnimation { area.isArchived.toggle() }; try? modelContext.save()
                } label: {
                    Label(area.isArchived ? "Вернуть из архива" : "Отправить в архив", systemImage: "archivebox")
                        .font(.system(.subheadline, weight: .semibold)).foregroundStyle(DS.inkSoft)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                }.buttonStyle(PressStyle())
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationTitle(area.name)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { try? modelContext.save() }
    }

    @ViewBuilder
    private func group(_ title: String, icon: String, items: [String]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: DS.s8) {
                Label(title, systemImage: icon).font(.system(.headline, weight: .semibold))
                ForEach(items, id: \.self) { Text("• \($0)").font(.subheadline).foregroundStyle(DS.ink) }
            }
            .card()
        }
    }
}

/// Add/edit form for a single life area.
struct LifeAreaEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private let existingArea: LifeArea?
    @State private var name: String
    @State private var score: Double

    init(area: LifeArea?) {
        self.existingArea = area
        _name = State(initialValue: area?.name ?? "")
        _score = State(initialValue: Double(area?.score ?? 5))
    }

    var body: some View {
        Form {
            TextField("Название сферы", text: $name)
            Stepper("Оценка: \(Int(score))/10", value: $score, in: 0...10)
        }
        .navigationTitle(existingArea == nil ? "Новая сфера" : "Сфера")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        let area = existingArea ?? LifeArea(name: name)
        area.name = name
        area.score = Int(score)

        if existingArea == nil {
            modelContext.insert(area)
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    LifeAreasListView()
        .modelContainer(PreviewData.container)
}
