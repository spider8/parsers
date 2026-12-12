import ParsersCore
import SwiftUI

/// "Conflito shift/reduce": com E + E na pilha e * na entrada, as duas ações valem pela
/// gramática, e cada uma leva a uma árvore.
struct ConflictDemo: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 5) {
                Text("\(app.l("Input", "Entrada")) \(Text("1 + 2 * 3").foregroundStyle(Theme.text)). \(app.l("The stack holds", "A pilha contém"))")
                symbol("E", "nt")
                symbol("+", "op")
                symbol("E", "nt")
                Text(app.l("and the next token is", "e o próximo token é"))
                symbol("*", "op")
                Text(".").padding(.leading, -3)
            }
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(Theme.secondary)

            DashedRule(axis: .horizontal)

            HStack(alignment: .top, spacing: 0) {
                ConflictOption(
                    title: app.l("Option A: reduce", "Opção A: reduce"),
                    note: app.l("closes E + E now", "fecha E + E agora"),
                    tree: Self.reduceTree,
                    reading: "(1 + 2) * 3",
                    value: "9",
                    right: false
                )
                DashedRule(axis: .vertical)
                ConflictOption(
                    title: app.l("Option B: shift", "Opção B: shift"),
                    note: app.l("pushes * and keeps going", "empilha o * e continua"),
                    tree: Self.shiftTree,
                    reading: "1 + (2 * 3)",
                    value: "7",
                    right: true
                )
            }
        }
    }

    private func symbol(_ text: String, _ kind: String) -> some View {
        StackSymbolChip(symbol: text, kind: kind)
    }

    private static func num(_ id: Int, _ v: Int) -> GuideTree { GuideTree(id: id, label: "\(v)", kind: "num") }

    private static let reduceTree = GuideTree(id: 1, label: "*", kind: "op", children: [
        GuideTree(id: 2, label: "+", kind: "op", children: [num(3, 1), num(4, 2)]),
        num(5, 3),
    ])

    private static let shiftTree = GuideTree(id: 1, label: "+", kind: "op", children: [
        num(2, 1),
        GuideTree(id: 3, label: "*", kind: "op", children: [num(4, 2), num(5, 3)]),
    ])
}

private struct ConflictOption: View {
    @Environment(AppModel.self) private var app
    let title: String
    let note: String
    let tree: GuideTree
    let reading: String
    let value: String
    let right: Bool

    var body: some View {
        VStack(spacing: 10) {
            PanelLabel(title, note: note)
                .frame(maxWidth: .infinity, alignment: .leading)
            TreeView(roots: [tree], minHeight: 120)
            HStack(spacing: 6) {
                Text("\(reading) =")
                    .foregroundStyle(Theme.prose)
                Text(value)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.text)
                Text(right ? app.l("right", "certa") : app.l("wrong", "errada"))
                    .font(Theme.label(9))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(right ? Theme.pass : Theme.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .overlay(Capsule().strokeBorder(right ? Theme.pass : Theme.tertiary))
            }
            .font(.system(size: 13, design: .monospaced))
        }
        .padding(14)
        .frame(maxWidth: .infinity)
    }
}

private struct DashedRule: View {
    let axis: Axis

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            path.move(to: .zero)
            path.addLine(to: axis == .horizontal ? CGPoint(x: size.width, y: 0) : CGPoint(x: 0, y: size.height))
            ctx.stroke(path, with: .color(Theme.edge), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .frame(width: axis == .vertical ? 1 : nil, height: axis == .horizontal ? 1 : nil)
        .frame(maxWidth: axis == .horizontal ? .infinity : nil, maxHeight: axis == .vertical ? .infinity : nil)
    }
}
