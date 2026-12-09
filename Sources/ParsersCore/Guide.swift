import Foundation

/// O texto do Guia de Parsers, já dividido em blocos por tools/extract-guide.mjs.
public struct Guide: Decodable, Sendable {
    public let chapters: [Chapter]
    /// O código das três funções que o diagrama de descida recursiva destaca.
    public let rdCode: [String: [CodeSegment]]

    public static func load(from directory: URL) throws -> Guide {
        let data = try Data(contentsOf: directory.appendingPathComponent("guide.json"))
        return try JSONDecoder().decode(Guide.self, from: data)
    }

    public func chapter(id: String) -> Chapter? {
        chapters.first { $0.id == id }
    }
}

public struct Chapter: Decodable, Sendable, Identifiable {
    public let id: String
    public let eyebrow: String
    public let title: String
    public let blocks: [ChapterBlock]

    public var headings: [(text: String, anchor: String)] {
        blocks.compactMap { if case .heading(3, let text, let anchor) = $0 { (text, anchor) } else { nil } }
    }

    public var facts: [Definition] {
        for case .facts(let items) in blocks { return items }
        return []
    }
}

public struct Definition: Decodable, Sendable, Hashable {
    public let term: String
    public let html: String

    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        term = try c.decode(String.self)
        html = try c.decode(String.self)
    }
}

public struct CodeSegment: Decodable, Sendable, Hashable {
    public let text: String
    public let kind: HighlightKind?

    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        text = try c.decode(String.self)
        kind = try c.decodeNil() ? nil : HighlightKind(guideClass: try c.decode(String.self))
    }
}

extension HighlightKind {
    init?(guideClass: String) {
        switch guideClass {
        case "keyword": self = .keyword
        case "function": self = .function
        case "string": self = .string
        case "number": self = .number
        case "comment": self = .comment
        case "nonterminal": self = .nonterminal
        case "terminal": self = .terminal
        case "punctuation": self = .punctuation
        default: return nil
        }
    }
}

/// Código com o realce que veio do original, em vez de recalculado.
public struct CodeSnippet: Decodable, Sendable, Hashable {
    public let grammar: Bool
    public let segments: [CodeSegment]

    public init(segments: [CodeSegment], grammar: Bool = false) {
        self.segments = segments
        self.grammar = grammar
    }

    public var text: String { segments.map(\.text).joined() }

    public var spans: [HighlightSpan] {
        var spans: [HighlightSpan] = []
        var at = 0
        for seg in segments {
            let length = (seg.text as NSString).length
            if let kind = seg.kind { spans.append(HighlightSpan(range: NSRange(location: at, length: length), kind: kind)) }
            at += length
        }
        return spans
    }
}

public struct ProsCons: Decodable, Sendable, Hashable {
    public let pros: [String]
    public let cons: [String]
}

public struct GuideTable: Decodable, Sendable, Hashable {
    public struct Row: Decodable, Sendable, Hashable {
        public let key: String?
        public let cells: [Cell]
    }

    public struct Cell: Decodable, Sendable, Hashable {
        public enum Tone: String, Decodable, Sendable { case good, fair, bad }
        public let html: String
        public let header: Bool
        public let tone: Tone?
    }

    public let id: String?
    public let head: [String]
    public let rows: [Row]
}

public struct GuideColumn: Decodable, Sendable, Hashable {
    public let title: String
    public let html: String
    public let links: [[String]]
}

public struct GrammarPair: Decodable, Sendable, Hashable {
    public struct Side: Decodable, Sendable, Hashable {
        public let caption: String
        public let code: CodeSnippet
    }

    public let before: Side
    public let after: Side
    public let arrow: String
}

public struct GuideReference: Decodable, Sendable, Hashable {
    public let title: String
    public let url: String
    public let note: String
}

/// As cores das figuras em SVG. O extrator escreve cada cor como um nome entre chaves
/// (`fill="{ink}"`), e o app troca pelo valor do tema na aparência atual antes de desenhar.
public enum FigureColor: String, CaseIterable, Sendable {
    case surface, ink, ink2, muted, rule, ruleStrong, accent, accentInk, accentFill, err, errFill, nt, ntEdge

    /// O SVG com cada nome trocado pela cor (`#RRGGBB`) que `colors` dá.
    public static func resolve(_ svg: String, colors: (FigureColor) -> String) -> String {
        allCases.reduce(svg) { $0.replacingOccurrences(of: "{\($1.rawValue)}", with: colors($1)) }
    }
}

public struct GuideFigure: Decodable, Sendable, Hashable {
    public let svg: String
    public let label: String?
    public let title: String?
    public let caption: String?
}

/// Um diagrama interativo do guia. O app desenha cada um pelo id; o texto em volta vem daqui.
public struct GuideDemo: Decodable, Sendable, Hashable {
    public let id: String
    public let title: String?
    public let caption: String?
    /// Figura de fundo, quando o diagrama é um SVG clicável.
    public let svg: String?
    /// Os passos lidos ao lado da figura, quando há.
    public let steps: [String]?
    /// Pares (chave, rótulo) dos filtros, quando há.
    public let options: [[String]]?
    /// A tabela que os filtros destacam, quando há.
    public let table: GuideTable?
}

public enum ChapterBlock: Decodable, Sendable, Hashable {
    case prose(html: String, note: Bool)
    case heading(level: Int, text: String, anchor: String)
    case uses(label: String, html: String)
    case code(CodeSnippet)
    case facts([Definition])
    case glossary([Definition])
    case prosCons(ProsCons)
    case table(GuideTable)
    case columns([GuideColumn])
    case grammarPair(GrammarPair)
    case refs([GuideReference])
    case figure(GuideFigure)
    case demo(GuideDemo)

    private enum Key: String, CodingKey {
        case type, html, note, level, text, anchor, label, items
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let single = try decoder.singleValueContainer()
        switch try c.decode(String.self, forKey: .type) {
        case "prose":
            self = .prose(html: try c.decode(String.self, forKey: .html), note: try c.decode(Bool.self, forKey: .note))
        case "heading":
            self = .heading(
                level: try c.decode(Int.self, forKey: .level),
                text: try c.decode(String.self, forKey: .text),
                anchor: try c.decode(String.self, forKey: .anchor)
            )
        case "uses":
            self = .uses(label: try c.decode(String.self, forKey: .label), html: try c.decode(String.self, forKey: .html))
        case "code": self = .code(try single.decode(CodeSnippet.self))
        case "facts": self = .facts(try c.decode([Definition].self, forKey: .items))
        case "glossary": self = .glossary(try c.decode([Definition].self, forKey: .items))
        case "proscons": self = .prosCons(try single.decode(ProsCons.self))
        case "table": self = .table(try single.decode(GuideTable.self))
        case "columns": self = .columns(try c.decode([GuideColumn].self, forKey: .items))
        case "grammarPair": self = .grammarPair(try single.decode(GrammarPair.self))
        case "refs": self = .refs(try c.decode([GuideReference].self, forKey: .items))
        case "figure": self = .figure(try single.decode(GuideFigure.self))
        case "demo": self = .demo(try single.decode(GuideDemo.self))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "bloco desconhecido: \(other)")
        }
    }
}
