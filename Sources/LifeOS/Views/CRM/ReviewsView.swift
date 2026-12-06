import SwiftUI
import SwiftData

/// Отзывы клиентов: пять вопросов, источник, статус.
struct ReviewsView: View {
    @Query(sort: \ClientReview.createdAt, order: .reverse) private var reviews: [ClientReview]
    @State private var filter: ReviewStatus = .new
    @State private var editing: ClientReview?
    @State private var isAdding = false

    private var shown: [ClientReview] { reviews.filter { $0.status == filter } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                ScreenHeader(title: "Отзывы", subtitle: "\(reviews.count) всего") {
                    CircleIconButton(systemImage: "plus") { isAdding = true }
                }
                AuroraHero(gamma: .ideas, caption: "Отзывы", value: "\(reviews.count)",
                           subtitle: "новых: \(reviews.filter { $0.status == .new }.count)", icon: "text.bubble.fill")
                    .appear(0)
                HStack(spacing: 6) {
                    ForEach(ReviewStatus.allCases) { st in
                        Button { withAnimation(DS.Motion.tap) { filter = st } } label: {
                            Chip(text: "\(st.title) · \(reviews.filter { $0.status == st }.count)", color: ReviewsView.tint(st), filled: filter == st)
                        }.buttonStyle(PressStyle())
                    }
                }
                if shown.isEmpty {
                    EmptyHint(systemImage: "text.bubble", text: "Здесь пока пусто")
                } else {
                    ForEach(shown) { review in
                        Button { editing = review } label: { card(review) }
                            .buttonStyle(PressStyle())
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, 130)
        }
        .warmScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { review in
            NavigationStack { ReviewEditView(review: review) }
        }
        .sheet(isPresented: $isAdding) {
            NavigationStack { ReviewEditView(review: nil) }
        }
    }

    private func card(_ review: ClientReview) -> some View {
        AuroraRow(gamma: .ideas, index: 0) {
            VStack(alignment: .leading, spacing: DS.s8) {
                HStack {
                    Text(review.title.isEmpty ? (review.client?.name ?? "Без названия") : review.title)
                        .font(.system(.headline, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Text(review.createdAt.formatted(.dateTime.locale(DS.ru).day().month(.abbreviated))).font(.caption).opacity(0.85)
                }
                if let name = review.client?.name, !review.title.isEmpty { Text(name).font(.caption).opacity(0.85) }
                if !review.preview.isEmpty {
                    Text(review.preview).font(.subheadline).opacity(0.95).lineLimit(3).multilineTextAlignment(.leading)
                }
                if !review.sources.isEmpty {
                    FlowLayout(spacing: 6) { ForEach(review.sources, id: \.self) { Chip(text: $0, color: .white, onGlow: true) } }
                }
            }
        }
    }

    static func tint(_ status: ReviewStatus) -> Color {
        switch status {
        case .new: return DS.blue
        case .published: return DS.green
        case .archive: return DS.gray
        }
    }
}

struct ReviewEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Client.name) private var clients: [Client]

    private let existing: ClientReview?
    @State private var title = ""
    @State private var answers = ["", "", "", "", ""]
    @State private var sources: Set<String> = []
    @State private var status: ReviewStatus = .new
    @State private var client: Client?

    init(review: ClientReview?) {
        existing = review
        _title = State(initialValue: review?.title ?? "")
        _answers = State(initialValue: review?.answers ?? ["", "", "", "", ""])
        _sources = State(initialValue: Set(review?.sources ?? []))
        _status = State(initialValue: review?.status ?? .new)
        _client = State(initialValue: review?.client)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    TextField("Название", text: $title).font(.system(.title3, weight: .semibold))
                    Picker("Клиент", selection: $client) {
                        Text("Не выбран").tag(Client?.none)
                        ForEach(clients) { c in Text(c.name).tag(Client?.some(c)) }
                    }
                    .tint(DS.ink)
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text("СТАТУС").font(.system(.caption2, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    FlowLayout(spacing: 6) {
                        ForEach(ReviewStatus.allCases) { st in
                            Button { withAnimation(DS.Motion.tap) { status = st } } label: {
                                Chip(text: st.title, color: ReviewsView.tint(st), filled: status == st)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    Text("КАК УЗНАЛИ ОБО МНЕ").font(.system(.caption2, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft).padding(.top, DS.s8)
                    FlowLayout(spacing: 6) {
                        ForEach(["INSTAGRAM", "THREADS"], id: \.self) { src in
                            Button {
                                withAnimation(DS.Motion.tap) {
                                    if sources.contains(src) { sources.remove(src) } else { sources.insert(src) }
                                }
                            } label: {
                                Chip(text: src, color: DS.yellow, filled: sources.contains(src))
                            }.buttonStyle(PressStyle())
                        }
                    }
                }
                .card()

                ForEach(0..<5, id: \.self) { i in
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(ClientReview.questions[i].uppercased()).font(.system(.caption2, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                        TextField("Ответ клиента", text: $answers[i], axis: .vertical).lineLimit(2...8)
                    }
                    .card()
                }

                if let existing {
                    Button(role: .destructive) {
                        modelContext.delete(existing)
                        try? modelContext.save()
                        dismiss()
                    } label: {
                        Text("Удалить отзыв").frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .warmScreen()
        .navigationTitle(existing == nil ? "Новый отзыв" : "Отзыв")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Сохранить", action: save) }
        }
    }

    private func save() {
        let review = existing ?? ClientReview()
        review.title = title
        review.q1 = answers[0]; review.q2 = answers[1]; review.q3 = answers[2]
        review.q4 = answers[3]; review.q5 = answers[4]
        review.sources = ["INSTAGRAM", "THREADS"].filter { sources.contains($0) }
        review.status = status
        review.client = client
        if existing == nil { modelContext.insert(review) }
        try? modelContext.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        FlightCenter.shared.fire("Отзыв сохранён", icon: "text.bubble.fill")
        dismiss()
    }
}
