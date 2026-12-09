import CoreGraphics

/// Posições dos nós de uma floresta, como `layoutForest` do guia: cada nó fica centrado sobre
/// os filhos, e cada subárvore ocupa a largura do que for maior, ela ou os filhos.
public struct TreeLayout: Sendable {
    public struct Node: Sendable, Identifiable {
        public let tree: GuideTree
        /// Centro horizontal e topo.
        public let x: CGFloat
        public let y: CGFloat
        public let width: CGFloat
        public let height: CGFloat
        public var id: Int { tree.id }
        public var frame: CGRect { CGRect(x: x - width / 2, y: y, width: width, height: height) }
    }

    public struct Edge: Sendable {
        public let parent: Int
        public let child: Int
        public let from: CGPoint
        public let to: CGPoint
        /// A aresta leva a um nó fantasma (tracejado).
        public let dashed: Bool
    }

    public let nodes: [Node]
    public let edges: [Edge]
    public let size: CGSize
    public let nodeHeight: CGFloat

    public init(
        roots: [GuideTree], charWidth: CGFloat = 7.9, gapX: CGFloat = 12, gapY: CGFloat = 22, rootGap: CGFloat = 22,
        minNodeWidth: CGFloat = 30, nodeHeight: CGFloat? = nil
    ) {
        let padX: CGFloat = 11
        func anyTag(_ t: GuideTree) -> Bool { t.tag != nil || t.children.contains(where: anyTag) }
        let h: CGFloat = nodeHeight ?? (roots.contains(where: anyTag) ? 42 : 28)

        func width(_ t: GuideTree) -> CGFloat {
            let label = CGFloat(t.label.count) * charWidth
            let tag = CGFloat(t.tag?.count ?? 0) * 6.3
            return max(minNodeWidth, max(label, tag) + 2 * padX)
        }

        struct Info { var w: CGFloat; var cw: CGFloat; var span: CGFloat; var cx: CGFloat = 0; var y: CGFloat = 0 }
        var info: [Int: Info] = [:]
        var nodes: [Node] = []
        var edges: [Edge] = []
        var maxDepth = 0

        @discardableResult
        func measure(_ t: GuideTree) -> CGFloat {
            let w = width(t)
            var cw: CGFloat = 0
            for (i, c) in t.children.enumerated() { cw += measure(c) + (i > 0 ? gapX : 0) }
            let span = max(w, cw)
            info[t.id] = Info(w: w, cw: cw, span: span)
            return span
        }

        @discardableResult
        func place(_ t: GuideTree, left: CGFloat, depth: Int) -> CGFloat {
            var inf = info[t.id]!
            var cx: CGFloat
            if t.children.isEmpty {
                cx = left + inf.span / 2
            } else {
                var x = left + (inf.span - inf.cw) / 2
                var centers: [CGFloat] = []
                for c in t.children {
                    centers.append(place(c, left: x, depth: depth + 1))
                    x += info[c.id]!.span + gapX
                }
                cx = (centers.first! + centers.last!) / 2
                cx = min(max(cx, left + inf.w / 2), left + inf.span - inf.w / 2)
            }
            let y = CGFloat(depth) * (h + gapY)
            inf.cx = cx
            inf.y = y
            info[t.id] = inf
            nodes.append(Node(tree: t, x: cx, y: y, width: inf.w, height: h))
            maxDepth = max(maxDepth, depth)
            for c in t.children {
                let ci = info[c.id]!
                edges.append(Edge(parent: t.id, child: c.id, from: CGPoint(x: cx, y: y + h), to: CGPoint(x: ci.cx, y: ci.y), dashed: c.cls == "is-ghost"))
            }
            return cx
        }

        var left: CGFloat = 0
        for r in roots {
            measure(r)
            place(r, left: left, depth: 0)
            left += info[r.id]!.span + rootGap
        }
        self.nodes = nodes
        self.edges = edges
        self.nodeHeight = h
        size = roots.isEmpty ? .zero : CGSize(width: left - rootGap, height: CGFloat(maxDepth + 1) * h + CGFloat(maxDepth) * gapY)
    }
}
