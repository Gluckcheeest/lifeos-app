import SwiftUI

/// Настройка нижней панели: какие вкладки показывать и в каком порядке.
struct TabBarSettingsView: View {
    @AppStorage(AppTab.storageKey) private var raw = AppTab.defaultRaw

    private var bar: [AppTab] { AppTab.parse(raw, includeMore: false) }
    private var rest: [AppTab] { AppTab.allCases.filter { $0 != .more && !bar.contains($0) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                Text("В панели помещается до \(AppTab.maxBar) вкладок и «Ещё». Остальные разделы всегда доступны через «Ещё».")
                    .font(.footnote).foregroundStyle(DS.inkSoft)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(bar.enumerated()), id: \.element.id) { index, tab in
                        HStack(spacing: DS.s12) {
                            Image(systemName: tab.filledIcon)
                                .frame(width: 36, height: 36)
                                .background(DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                                .foregroundStyle(DS.ink)
                            Text(tab.title).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink)
                            Spacer()
                            iconButton("chevron.up", enabled: index > 0) { move(index, by: -1) }
                            iconButton("chevron.down", enabled: index < bar.count - 1) { move(index, by: 1) }
                            iconButton("minus.circle", enabled: bar.count > 1) { remove(tab) }
                        }
                        .padding(.vertical, 6)
                        Divider().overlay(DS.line)
                    }
                    HStack(spacing: DS.s12) {
                        Image(systemName: "ellipsis")
                            .frame(width: 36, height: 36)
                            .background(DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                            .foregroundStyle(DS.inkSoft)
                        Text("Ещё").font(.system(.body, weight: .medium)).foregroundStyle(DS.inkSoft)
                        Spacer()
                        Text("всегда последняя").font(.caption).foregroundStyle(DS.inkSoft)
                    }
                    .padding(.vertical, 6)
                }
                .card()

                if !rest.isEmpty {
                    Text("ДОСТУПНО").font(.system(.caption, weight: .semibold)).tracking(0.8).foregroundStyle(DS.inkSoft)
                    VStack(spacing: 0) {
                        ForEach(rest) { tab in
                            HStack(spacing: DS.s12) {
                                Image(systemName: tab.filledIcon)
                                    .frame(width: 36, height: 36)
                                    .background(DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                                    .foregroundStyle(DS.ink)
                                Text(tab.title).font(.system(.body, weight: .medium)).foregroundStyle(DS.ink)
                                Spacer()
                                iconButton("plus.circle", enabled: bar.count < AppTab.maxBar) { add(tab) }
                            }
                            .padding(.vertical, 6)
                            if tab != rest.last { Divider().overlay(DS.line) }
                        }
                    }
                    .card()
                }

                Button {
                    withAnimation(DS.Motion.tap) { raw = AppTab.defaultRaw }
                } label: {
                    Text("Сбросить по умолчанию")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(DS.inkSoft)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
        }
        .navigationTitle("Нижняя панель")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: raw)
    }

    private func iconButton(_ name: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(enabled ? DS.ink : DS.inkSoft.opacity(0.4))
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func save(_ tabs: [AppTab]) {
        withAnimation(DS.Motion.tap) { raw = tabs.map(\.rawValue).joined(separator: ",") }
    }

    private func move(_ index: Int, by delta: Int) {
        var list = bar
        let target = index + delta
        guard list.indices.contains(index), list.indices.contains(target) else { return }
        list.swapAt(index, target)
        save(list)
    }

    private func remove(_ tab: AppTab) {
        save(bar.filter { $0 != tab })
    }

    private func add(_ tab: AppTab) {
        guard bar.count < AppTab.maxBar else { return }
        save(bar + [tab])
    }
}
