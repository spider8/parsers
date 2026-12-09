import CoreGraphics
import Foundation

/// Um passo de traçado. `turn` é um quarto de círculo até `to`, que começa na direção em
/// que o traço vinha (horizontal ou vertical) e termina na outra.
public enum RailroadStep: Hashable, Sendable {
    case move(CGPoint)
    case line(CGPoint)
    case turn(corner: CGPoint, to: CGPoint)
}

public struct RailroadBox: Hashable, Sendable {
    public enum Kind: Sendable { case terminal, nonterminal, special }
    public let kind: Kind
    public let label: String
    public let rect: CGRect
}

/// Um diagrama de sintaxe pronto para desenhar.
public struct RailroadDiagram: Sendable {
    public let size: CGSize
    public let strokes: [[RailroadStep]]
    public let boxes: [RailroadBox]
    /// Setas que indicam o sentido de volta das repetições.
    public let arrows: [[CGPoint]]
}

/// Monta diagramas de sintaxe no mesmo desenho do playground: caixas arredondadas para
/// terminais, retângulos para não terminais, trilhos com curvas de raio fixo.
public enum Railroad {
    static let radius: CGFloat = 10
    static let boxHeight: CGFloat = 26
    static let verticalSpace: CGFloat = 10
    static let paddingX: CGFloat = 11
    static let gap: CGFloat = 12
    /// Largura de um caractere da fonte monoespaçada de 12 pt.
    public static let charWidth: CGFloat = 7.3

    public static func diagram(for expr: GrammarExpr, maxWidth: CGFloat = 640) -> RailroadDiagram {
        var layout = node(expr)
        let ml: CGFloat = 20, mr: CGFloat = 20, mt: CGFloat = 10, mb: CGFloat = 12
        if layout.width + ml + mr > maxWidth, case .sequence(let items) = expr {
            let parts = items.map(node)
            let limit = max(160, maxWidth - ml - mr - 2 * radius)
            var rows: [[Node]] = [[]]
            var width: CGFloat = 0
            for part in parts {
                let add = (rows[rows.count - 1].isEmpty ? 0 : gap) + part.width
                if !rows[rows.count - 1].isEmpty, width + add > limit {
                    rows.append([part])
                    width = part.width
                } else {
                    rows[rows.count - 1].append(part)
                    width += add
                }
            }
            if rows.count > 1 { layout = stack(rows.map(sequence)) }
        }
        var out = Canvas()
        let x = ml, y = mt + layout.up, ye = y + layout.exitY
        // Começo: duas barras e o trilho de entrada.
        out.stroke([.move(CGPoint(x: x - 12, y: y - 7)), .line(CGPoint(x: x - 12, y: y + 7))])
        out.stroke([.move(CGPoint(x: x - 7, y: y - 7)), .line(CGPoint(x: x - 7, y: y + 7))])
        out.stroke([.move(CGPoint(x: x - 7, y: y)), .line(CGPoint(x: x, y: y))])
        layout.draw(&out, x, y)
        let xe = x + layout.width
        out.stroke([.move(CGPoint(x: xe, y: ye)), .line(CGPoint(x: xe + 7, y: ye))])
        out.stroke([.move(CGPoint(x: xe + 7, y: ye - 7)), .line(CGPoint(x: xe + 7, y: ye + 7))])
        out.stroke([.move(CGPoint(x: xe + 12, y: ye - 7)), .line(CGPoint(x: xe + 12, y: ye + 7))])
        return RailroadDiagram(
            size: CGSize(width: ml + layout.width + mr, height: mt + layout.up + layout.down + mb),
            strokes: out.strokes, boxes: out.boxes, arrows: out.arrows
        )
    }

    // MARK: Layout

    struct Canvas {
        var strokes: [[RailroadStep]] = []
        var boxes: [RailroadBox] = []
        var arrows: [[CGPoint]] = []
        mutating func stroke(_ s: [RailroadStep]) { strokes.append(s) }
    }

    /// Caminho com curvas: cada curva alterna entre sair na horizontal e na vertical.
    struct Pen {
        var steps: [RailroadStep] = []
        var at: CGPoint
        var horizontal = true

        init(_ p: CGPoint) { at = p; steps = [.move(p)] }

        mutating func h(_ x: CGFloat) { at = CGPoint(x: x, y: at.y); steps.append(.line(at)); horizontal = true }
        mutating func v(_ y: CGFloat) { at = CGPoint(x: at.x, y: y); steps.append(.line(at)); horizontal = false }
        mutating func arc(_ dx: CGFloat, _ dy: CGFloat) {
            let to = CGPoint(x: at.x + dx, y: at.y + dy)
            let corner = horizontal ? CGPoint(x: to.x, y: at.y) : CGPoint(x: at.x, y: to.y)
            steps.append(.turn(corner: corner, to: to))
            at = to
            horizontal.toggle()
        }
    }

    struct Node {
        var width: CGFloat
        var up: CGFloat
        var down: CGFloat
        var exitY: CGFloat = 0
        var draw: (inout Canvas, CGFloat, CGFloat) -> Void
    }

    static func node(_ e: GrammarExpr) -> Node {
        switch e {
        case .terminal(let t): box(.terminal, t == " " ? "␣" : t)
        case .range(let a, let b): box(.terminal, a + "–" + b)
        case .nonterminal(let n): box(.nonterminal, n)
        case .special(let t): box(.special, t)
        case .sequence(let items): sequence(items.map(node))
        case .choice(let items): choice(items.map(node))
        case .optional(let item): optional(node(item))
        case .repetition(let item): optional(more(node(item)))
        }
    }

    static func box(_ kind: RailroadBox.Kind, _ label: String) -> Node {
        let w = max((CGFloat(label.count) * charWidth + 2 * paddingX).rounded(), 28)
        let h = boxHeight
        return Node(width: w, up: h / 2, down: h / 2) { c, x, y in
            c.boxes.append(RailroadBox(kind: kind, label: label, rect: CGRect(x: x, y: y - h / 2, width: w, height: h)))
        }
    }

    static func sequence(_ items: [Node]) -> Node {
        guard !items.isEmpty else { return Node(width: 0, up: 0, down: 0) { _, _, _ in } }
        let w = items.reduce(0) { $0 + $1.width } + gap * CGFloat(items.count - 1)
        return Node(width: w, up: items.map(\.up).max()!, down: items.map(\.down).max()!) { c, x, y in
            var cx = x
            for (k, item) in items.enumerated() {
                if k > 0 {
                    c.stroke([.move(CGPoint(x: cx, y: y)), .line(CGPoint(x: cx + gap, y: y))])
                    cx += gap
                }
                item.draw(&c, cx, y)
                cx += item.width
            }
        }
    }

    static func choice(_ items: [Node]) -> Node {
        let r = radius
        let inner = items.map(\.width).max() ?? 0
        let w = inner + 4 * r
        var ys: [CGFloat] = [0]
        for k in items.indices.dropFirst() {
            ys.append(ys[k - 1] + max(2 * r, items[k - 1].down + verticalSpace + items[k].up))
        }
        return Node(width: w, up: items[0].up, down: ys.last! + items.last!.down) { c, x, y in
            for (k, item) in items.enumerated() {
                let yk = y + ys[k]
                if k == 0 {
                    c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + 2 * r, y: y))])
                    item.draw(&c, x + 2 * r, y)
                    c.stroke([.move(CGPoint(x: x + 2 * r + item.width, y: y)), .line(CGPoint(x: x + w, y: y))])
                } else {
                    var left = Pen(CGPoint(x: x, y: y))
                    left.arc(r, r); left.v(yk - r); left.arc(r, r)
                    c.stroke(left.steps)
                    item.draw(&c, x + 2 * r, yk)
                    var right = Pen(CGPoint(x: x + 2 * r + item.width, y: yk))
                    right.h(x + w - 2 * r); right.arc(r, -r); right.v(y + r); right.arc(r, -r)
                    c.stroke(right.steps)
                }
            }
        }
    }

    static func optional(_ item: Node) -> Node {
        let r = radius
        let w = item.width + 4 * r
        let d = max(2 * r, item.up + verticalSpace)
        return Node(width: w, up: d, down: item.down) { c, x, y in
            let yb = y - d
            var p = Pen(CGPoint(x: x, y: y))
            p.arc(r, -r); p.v(yb + r); p.arc(r, -r); p.h(x + w - 2 * r); p.arc(r, r); p.v(y - r); p.arc(r, r)
            c.stroke(p.steps)
            c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + 2 * r, y: y))])
            item.draw(&c, x + 2 * r, y)
            c.stroke([.move(CGPoint(x: x + 2 * r + item.width, y: y)), .line(CGPoint(x: x + w, y: y))])
        }
    }

    static func more(_ item: Node) -> Node {
        let r = radius
        let w = item.width + 2 * r
        let d = max(2 * r, item.down + verticalSpace)
        return Node(width: w, up: item.up, down: d) { c, x, y in
            let yl = y + d, xe = x + r + item.width, ax = x + r + item.width / 2
            c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + r, y: y))])
            item.draw(&c, x + r, y)
            c.stroke([.move(CGPoint(x: xe, y: y)), .line(CGPoint(x: x + w, y: y))])
            var p = Pen(CGPoint(x: xe, y: y))
            p.arc(r, r); p.v(yl - r); p.arc(-r, r); p.h(x + r); p.arc(-r, -r); p.v(y + r); p.arc(r, -r)
            c.stroke(p.steps)
            c.arrows.append([CGPoint(x: ax + 3, y: yl - 4), CGPoint(x: ax - 2, y: yl), CGPoint(x: ax + 3, y: yl + 4)])
        }
    }

    static func stack(_ rows: [Node]) -> Node {
        let r = radius
        let inner = rows.map(\.width).max() ?? 0
        let w = inner + 2 * r
        var ys: [CGFloat] = [0], ms: [CGFloat] = []
        for k in rows.indices.dropFirst() {
            ms.append(ys[k - 1] + max(2 * r, rows[k - 1].down + verticalSpace))
            ys.append(ms[k - 1] + max(2 * r, rows[k].up + verticalSpace))
        }
        return Node(width: w, up: rows[0].up, down: ys.last! + rows.last!.down, exitY: ys.last!) { c, x, y in
            c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + r, y: y))])
            for (k, row) in rows.enumerated() {
                let yk = y + ys[k]
                row.draw(&c, x + r, yk)
                if k < rows.count - 1 {
                    let ym = y + ms[k], yn = y + ys[k + 1]
                    var p = Pen(CGPoint(x: x + r + row.width, y: yk))
                    p.h(x + r + inner); p.arc(r, r); p.v(ym - r); p.arc(-r, r); p.h(x + r); p.arc(-r, r); p.v(yn - r); p.arc(r, r)
                    c.stroke(p.steps)
                } else {
                    c.stroke([.move(CGPoint(x: x + r + row.width, y: yk)), .line(CGPoint(x: x + w, y: yk))])
                }
            }
        }
    }
}
