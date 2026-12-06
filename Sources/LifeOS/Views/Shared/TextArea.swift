import SwiftUI

/// Подписанное многострочное поле ввода для рефлексий, заметок и т. п.
struct TextArea: View {
    let title: String
    @Binding var text: String
    var minHeight: CGFloat = 90
    var caps = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caps ? title.uppercased() : title)
                .font(.system(caps ? .caption : .subheadline, weight: .semibold))
                .tracking(caps ? 0.8 : 0)
                .foregroundStyle(caps ? DS.inkSoft : DS.ink)
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .frame(minHeight: minHeight)
                .padding(8)
                .background(DS.surfaceHigh.opacity(0.6), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
        }
    }
}

/// Привязка к элементу массива строк с автоматическим добиванием до нужной длины.
func answerBinding(_ array: Binding<[String]>, _ index: Int, count: Int) -> Binding<String> {
    Binding(
        get: { index < array.wrappedValue.count ? array.wrappedValue[index] : "" },
        set: { value in
            var list = array.wrappedValue
            while list.count < count { list.append("") }
            list[index] = value
            array.wrappedValue = list
        }
    )
}
