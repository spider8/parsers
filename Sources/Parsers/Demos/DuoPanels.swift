import SwiftUI

/// Dois painéis lado a lado separados por um traço vertical, como `.duo` do guia. `split` é a
/// fração da largura que fica com o da esquerda.
struct DuoPanels<Leading: View, Trailing: View>: View {
    var split: CGFloat = 0.5
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        SplitLayout(split: split) {
            VStack(alignment: .leading, spacing: 10) { leading }
                .padding(.trailing, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 10) { trailing }
                .padding(.leading, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .overlay(alignment: .leading) {
                    DashedRule()
                        .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .frame(width: 1)
                }
        }
    }
}

/// Divide a largura entre duas colunas, `split` para a primeira, e dá às duas a altura da mais
/// alta (assim o traço do meio de `DuoPanels` vai até o fim).
struct SplitLayout: Layout {
    let split: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        return CGSize(width: width, height: height(subviews, width: width))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = columns(bounds.width)
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }

    private func columns(_ width: CGFloat) -> [CGFloat] {
        [width * split, width * (1 - split)]
    }

    private func height(_ subviews: Subviews, width: CGFloat) -> CGFloat {
        zip(subviews, columns(width))
            .map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
            .max() ?? 0
    }
}

private struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}
