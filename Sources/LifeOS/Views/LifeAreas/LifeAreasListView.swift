import SwiftUI
import SwiftData

/// «Сферы жизни»: колесо баланса (радар) и карточки сфер с оценкой 0–10.
struct LifeAreasListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LifeArea.name) private var allAreas: [LifeArea]
    @State private var isPresentingNewArea = false
    @State private var showArchive = false

    private var areas: [LifeArea] { allAreas.filter { $0.isArchived == showArchive } }
    private var avgScore: Int {
        let act = allAreas.filter { !$0.isArchived }
        return act.isEmpty ? 0 : Int((Double(act.map(\.score).reduce(0, +)) / Double(act.count)).rounded())
    }

    private var average: Double {
        areas.isEmpty ? 0 : Double(areas.map(\.score).reduce(0, +)) / Double(areas.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Сферы жизни", subtitle: "Колесо баланса") {
                    CircleIconButton(systemImage: "plus") { isPresentingNewArea = true }
                }

                AuroraHero(gamma: .habits, caption: "Баланс жизни", value: "\(avgScore)",
                           subtitle: "средняя оценка из 10 · сфер: \(allAreas.filter { !$0.isArchived }.count)",
                           progress: Double(avgScore) / 10, icon: "chart.pie.fill")
                    .appear(0)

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

    private var active: Int { area.goals.filter { $0.status == .inProgress }.count }
    private var done: Int { area.goals.filter { $0.status == .complete }.count }

    var body: some View {
        VStack(spacing: 0) {
            header
            info
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
    }

    @ViewBuilder
    private var header: some View {
        if let data = area.coverData {
            CoverImage(data: data, height: 150)
        } else {
            let gamma = Gamma.forName(area.name)
            LinearGradient(colors: gamma.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(height: 110)
                .overlay(alignment: .bottomTrailing) {
                    Text(area.emoji.isEmpty ? "" : area.emoji)
                        .font(.system(size: 54)).opacity(0.35).padding(DS.s12)
                }
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: DS.s8) {
                if !area.emoji.isEmpty { Text(area.emoji).font(.title2) }
                Text(area.name).font(.system(.headline, weight: .semibold)).foregroundStyle(DS.ink)
                Spacer()
                ZStack {
                    ProgressRing(value: Double(area.score) / 10, lineWidth: 4, color: DS.green)
                    Text("\(area.score)").font(DS.number(12)).foregroundStyle(DS.ink)
                }
                .frame(width: 34, height: 34)
            }
            Text("ПРОЕКТЫ: \(area.goals.count)")
                .font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundStyle(DS.inkSoft)
            HStack(spacing: DS.s16) {
                Label("В работе: \(active)", systemImage: "headphones")
                Label("Завершено: \(done)", systemImage: "checkmark")
            }
            .font(.footnote).foregroundStyle(DS.inkSoft)
            HStack(spacing: DS.s8) {
                Text(String(format: "%.0f%%", area.progress * 100))
                    .font(DS.number(12)).foregroundStyle(DS.ink)
                ProgressView(value: area.progress).tint(DS.green)
            }
        }
        .padding(DS.s16)
    }
}

private struct LifeAreaDetailView: View {
    @Bindable var area: LifeArea
    @Environment(\.modelContext) private var modelContext
    @State private var showQuestions = false

    private var answers: Binding<[String]> { $area.answers }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                heroBlock.appear(0)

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
                .card().appear(1)
                .sensoryFeedback(.selection, trigger: area.score)

                TextArea(title: "Фокус по сфере", text: $area.focus, minHeight: 70).card().appear(2)
                TextArea(title: "Быстрые заметки", text: $area.quickNotes, minHeight: 90).card().appear(3)

                questionsBlock

                group("Проекты и цели", icon: "target", items: area.goals.map { "\($0.title) · \($0.status.rawValue == "complete" ? "готово" : (Int($0.progress * 100).description + "%"))" })
                group("Достижения", icon: "star", items: area.achievements.map(\.title))
                group("Идеи", icon: "lightbulb", items: area.ideas.map(\.title))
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

    private var heroBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let data = area.coverData {
                CoverImage(data: data, height: 190)
            }
            HStack(spacing: DS.s12) {
                TextField("🙂", text: $area.emoji).font(.system(size: 34)).frame(width: 52).multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Название", text: $area.name).font(DS.title(24))
                    Text("Прогресс по проектам: \(Int(area.progress * 100))%").font(.footnote).foregroundStyle(DS.inkSoft)
                }
                Spacer()
                CoverPicker(data: $area.coverData) {
                    Image(systemName: "photo").font(.headline).foregroundStyle(DS.ink)
                        .frame(width: 40, height: 40).background(DS.surfaceHigh, in: Circle())
                }
            }
            .padding(DS.s16)
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(DS.line, lineWidth: 0.5))
    }

    private var questionsBlock: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Button {
                withAnimation(DS.Motion.tap) { showQuestions.toggle() }
            } label: {
                HStack {
                    Label("Рефлексивные вопросы по сфере", systemImage: "questionmark.bubble").font(.system(.headline, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(showQuestions ? 180 : 0))
                }
                .foregroundStyle(DS.ink)
            }
            .buttonStyle(.plain)
            if showQuestions {
                ForEach(Array(LifeArea.reflectionQuestions.enumerated()), id: \.offset) { index, question in
                    TextArea(title: question, text: answerBinding(answers, index, count: LifeArea.reflectionQuestions.count), minHeight: 70, caps: false)
                }
            }
        }
        .card().appear(4)
    }

    @ViewBuilder
    private func group(_ title: String, icon: String, items: [String]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: DS.s8) {
                Label(title, systemImage: icon).font(.system(.headline, weight: .semibold))
                ForEach(items, id: \.self) { Text("• \($0)").font(.subheadline).foregroundStyle(DS.ink) }
            }
            .card().appear(5)
        }
    }
}

/// Add/edit form for a single life area.
struct LifeAreaEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private let existingArea: LifeArea?
    @State private var name: String
    @State private var emoji: String
    @State private var score: Double
    @State private var cover: Data?

    init(area: LifeArea?) {
        self.existingArea = area
        _name = State(initialValue: area?.name ?? "")
        _emoji = State(initialValue: area?.emoji ?? "")
        _score = State(initialValue: Double(area?.score ?? 5))
        _cover = State(initialValue: area?.coverData)
    }

    var body: some View {
        Form {
            TextField("Название сферы", text: $name)
            TextField("Эмодзи", text: $emoji)
            Stepper("Оценка: \(Int(score))/10", value: $score, in: 0...10)
            Section("Обложка") {
                if let cover { CoverImage(data: cover, height: 120).listRowInsets(EdgeInsets()) }
                CoverPicker(data: $cover) { Label(cover == nil ? "Выбрать фото" : "Заменить фото", systemImage: "photo") }
            }
        }
        .glassForm()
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
        area.emoji = emoji
        area.score = Int(score)
        area.coverData = cover

        if existingArea == nil {
            modelContext.insert(area)
        }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Сфера сохранена", icon: "chart.pie.fill")
        dismiss()
    }
}

#Preview {
    LifeAreasListView()
        .modelContainer(PreviewData.container)
}
