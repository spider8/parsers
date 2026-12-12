import ParsersCore
import SwiftUI

/// "minha situação": cada chip destaca na tabela do comparativo as técnicas que servem e troca
/// a nota. Clicar de novo no chip ativo tira o filtro.
struct TechniquePickDemo: View {
    @Environment(AppModel.self) private var app
    let demo: GuideDemo
    @State private var selected: String?

    var body: some View {
        let pick = selected.flatMap { TechniquePick.all(for: app.language)[$0] }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                LabelText(app.l("my situation", "minha situação"))
                FlowLayout(spacing: 6) {
                    ForEach(demo.options ?? [], id: \.self) { option in
                        let key = option[0]
                        Button(option[1]) { selected = selected == key ? nil : key }
                            .buttonStyle(ChipStyle(selected: selected == key))
                            .accessibilityAddTraits(selected == key ? .isSelected : [])
                    }
                }
            }

            Text(pick?.note ?? TechniquePick.unfiltered(for: app.language))
                .font(.system(size: 14))
                .foregroundStyle(Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)

            if let table = demo.table {
                GuideTableView(table: table, highlighted: pick?.rows ?? [])
            }
        }
    }
}
