import Charts
import ParsersCore
import SwiftUI

/// "Chamadas de regra para analisar ((…(1)…))": quantas chamadas a regra `expr` faz com e sem
/// o cache do packrat, em escala logarítmica.
struct PackratDemo: View {
    @Environment(AppModel.self) private var app
    @State private var points: [PackratPoint] = []
    @State private var depth = 8

    static let naiveColor = Color.adaptive(dark: 0xE0903C, light: 0x9A5800)
    static let memoColor = Color.adaptive(dark: 0x6FA0F5, light: 0x1F5FBF)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                LabelText(app.l("nested parentheses", "parênteses aninhados"))
                Slider(value: Binding(get: { Double(depth) }, set: { depth = Int($0.rounded()) }), in: 1...12, step: 1)
                    .frame(minWidth: 160, maxWidth: 320)
                    .accessibilityLabel(app.l("Nested parentheses", "Parênteses aninhados"))
                    .accessibilityValue("\(depth)")
                if let point {
                    Text(point.src)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: 4))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .controlSize(.small)

            if let point {
                HStack(alignment: .top, spacing: 24) {
                    Readout(title: app.l("Without memoization", "Sem memoização"), swatch: Self.naiveColor, value: point.naive, unit: app.l(" calls", " chamadas"))
                    Readout(title: app.l("With packrat", "Com packrat"), swatch: Self.memoColor, value: point.memo, unit: app.l(" calls", " chamadas"))
                    Readout(title: app.l("Ratio", "Razão"), value: point.ratio, unit: "×")
                }
                PackratChart(points: points, depth: $depth)
            }
        }
        .task {
            // Sem cache, a profundidade 12 faz mais de 3 milhões de chamadas: mede uma vez só.
            if points.isEmpty { points = app.engine.packratCalls() }
        }
    }

    private var point: PackratPoint? { points.first { $0.depth == depth } }
}

private struct Readout: View {
    @Environment(AppModel.self) private var app
    let title: String
    var swatch: Color?
    let value: Int
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let swatch {
                    Rectangle().fill(swatch).frame(width: 14, height: 2)
                }
                LabelText(title)
            }
            Text("\(Text(value.formatted(.number.locale(app.language.locale))).font(.system(size: 20, weight: .bold, design: .monospaced)).foregroundStyle(Theme.text))\(Text(unit).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.secondary))")
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .frame(minWidth: 150, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct PackratChart: View {
    @Environment(AppModel.self) private var app
    let points: [PackratPoint]
    @Binding var depth: Int

    private static let decades = (0...7).map { pow(10, Double($0)) }

    private var decadeLabels: [String] {
        switch app.language {
        case .en: ["1", "10", "100", "1k", "10k", "100k", "1M", "10M"]
        case .pt: ["1", "10", "100", "1 mil", "10 mil", "100 mil", "1 mi", "10 mi"]
        }
    }

    var body: some View {
        let levelsLabel = app.l("Levels", "Níveis")
        let callsLabel = app.l("Calls", "Chamadas")
        let trailingPad: CGFloat = app.language == .en ? 144 : 124
        Chart {
            // Linhas de grade só sobre a faixa dos dados, deixando livre o espaço dos rótulos.
            ForEach(Self.decades, id: \.self) { v in
                RuleMark(xStart: .value(levelsLabel, 1), xEnd: .value(levelsLabel, 12), y: .value(callsLabel, v))
                    .foregroundStyle(Theme.hairline)
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            RuleMark(x: .value(levelsLabel, depth))
                .foregroundStyle(Theme.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            series(app.l("without memoization", "sem memoização"), color: PackratDemo.naiveColor, calls: \.naive)
            series(app.l("with packrat", "com packrat"), color: PackratDemo.memoColor, calls: \.memo)
        }
        .chartXScale(domain: 1...12, range: .plotDimension(startPadding: 6, endPadding: trailingPad))
        .chartYScale(domain: 1...10_000_000, type: .log)
        .chartXAxis {
            AxisMarks(values: Array(1...12)) {
                AxisValueLabel(anchor: .top, collisionResolution: .disabled).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: Self.decades) { value in
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(decadeLabels[Int(log10(v).rounded())])
                    }
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            }
        }
        .chartXAxisLabel(position: .bottom, alignment: .center) {
            Text(app.l("levels of nested parentheses", "níveis de parênteses aninhados"))
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.prose)
                .padding(.trailing, trailingPad)
        }
        .chartLegend(.hidden)
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let location) = phase { pick(location, proxy: proxy, geo: geo) }
                    }
                    .gesture(SpatialTapGesture().onEnded { pick($0.location, proxy: proxy, geo: geo) })
                    .help(tooltip)
            }
        }
        .frame(height: 290)
        .accessibilityLabel(app.l(
            "Log-scale chart: calls without memoization triple at each level of parentheses; with packrat they grow by two calls per level.",
            "Gráfico em escala logarítmica: o número de chamadas sem memoização triplica a cada nível de parênteses; com packrat cresce duas chamadas por nível."
        ))
    }

    @ChartContentBuilder
    private func series(_ name: String, color: Color, calls: KeyPath<PackratPoint, Int>) -> some ChartContent {
        let levelsLabel = app.l("Levels", "Níveis")
        let callsLabel = app.l("Calls", "Chamadas")
        let seriesLabel = app.l("Series", "Série")
        ForEach(points) { p in
            let y = p[keyPath: calls]
            // Qualificado: o editor de código tem o seu próprio LineMark.
            Charts.LineMark(x: .value(levelsLabel, p.depth), y: .value(callsLabel, y), series: .value(seriesLabel, name))
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            PointMark(x: .value(levelsLabel, p.depth), y: .value(callsLabel, y))
                .symbol {
                    let size: CGFloat = p.depth == depth ? 12 : 8
                    Circle()
                        .fill(color)
                        .overlay(Circle().strokeBorder(Theme.node, lineWidth: 2))
                        .frame(width: size + 4, height: size + 4)
                }
                .annotation(position: .trailing, alignment: .leading, spacing: 8) {
                    if p.depth == points.last?.depth {
                        Text(name)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                    }
                }
        }
    }

    private var tooltip: String {
        guard let p = points.first(where: { $0.depth == depth }) else { return "" }
        let naive = p.naive.formatted(.number.locale(app.language.locale))
        return app.l(
            "\(p.depth) \(p.depth == 1 ? "level" : "levels"): \(naive) calls without memoization, \(p.memo) with packrat",
            "\(p.depth) níveis: \(naive) chamadas sem memoização, \(p.memo) com packrat"
        )
    }

    private func pick(_ location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) {
        guard let anchor = proxy.plotFrame else { return }
        let plot = geo[anchor]
        guard plot.minY...plot.maxY ~= location.y, let x: Double = proxy.value(atX: location.x - plot.minX) else { return }
        let d = min(12, max(1, Int(x.rounded())))
        if d != depth { depth = d }
    }
}
