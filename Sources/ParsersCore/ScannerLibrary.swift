import Foundation

/// O guia da biblioteca do playground (Scanner, TokenStream, ParseError), extraído para
/// Resources/library.json por tools/extract-playground.mjs.
public struct ScannerLibrary: Decodable, Sendable {
    public struct Pick: Decodable, Sendable {
        public let grammar: String
        public let situation: String
        public let code: String
    }

    public struct Mistake: Decodable, Sendable {
        public let title: String
        public let code: String
        public let why: String
        public let fix: String
    }

    public struct Method: Decodable, Sendable {
        /// "Scanner.check", a mesma chave do índice do código-fonte.
        public let key: String
        public let signature: String
        /// olha, consome, consome se casar, consome ou lança, lança, cria.
        public let kind: String
        public let what: String
        public let returns: String
        public let use: String
        public let example: String
        public let care: String
    }

    public struct Counterpart: Decodable, Sendable {
        public let scanner: String
        public let scannerReturns: String
        public let tokenStream: String
        public let difference: String
    }

    public let pick: [Pick]
    public let mistakes: [Mistake]
    public let methods: [Method]
    public let tokenStream: [Counterpart]

    public static func load(from resources: URL) throws -> ScannerLibrary {
        let data = try Data(contentsOf: resources.appendingPathComponent("library.json"))
        return try JSONDecoder().decode(ScannerLibrary.self, from: data)
    }
}

/// Índice do scanner.ts: cada classe, método, tipo e função auxiliar com as linhas que ocupa,
/// comentário de documentação incluído. É o que o botão "ver código" mostra.
public struct LibrarySource: Sendable {
    public struct Item: Sendable, Identifiable {
        public let key: String
        public let label: String
        public let group: String
        /// Linhas, contadas de 1, do comentário até a chave que fecha.
        public let lines: ClosedRange<Int>
        public let isHeader: Bool
        public var id: String { key }
    }

    public let text: String
    public let items: [Item]

    public init(text: String, language: AppLanguage) {
        self.text = text
        let typesGroup = language.pick("Types", "Tipos")
        let helpersGroup = language.pick("Helpers", "Auxiliares")
        let lines = text.components(separatedBy: "\n")
        func docStart(_ k: Int) -> Int {
            var j = k - 1
            while j >= 0, lines[j].range(of: #"^\s*(/\*\*|\*)"#, options: .regularExpression) != nil { j -= 1 }
            return j + 2
        }
        func blockEnd(_ k: Int, indent: String) -> Int {
            (k..<lines.count).first { lines[$0] == indent + "}" }.map { $0 + 1 } ?? k + 1
        }
        func name(_ line: String, _ pattern: String) -> String? {
            guard let r = line.range(of: pattern, options: .regularExpression) else { return nil }
            return String(line[r].split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "#" || $0 == "_") }).last ?? "")
        }

        var items: [Item] = []
        var owner: String?
        for (k, line) in lines.enumerated() {
            if let cls = name(line, #"^class\s+\w+"#) {
                owner = cls
                items.append(Item(key: cls, label: cls, group: cls, lines: docStart(k)...blockEnd(k, indent: ""), isHeader: true))
            } else if let type = name(line, #"^interface\s+\w+"#) {
                owner = nil
                items.append(Item(key: type, label: type, group: typesGroup, lines: docStart(k)...blockEnd(k, indent: ""), isHeader: false))
            } else if let type = name(line, #"^type\s+\w+"#) {
                owner = nil
                items.append(Item(key: type, label: type, group: typesGroup, lines: docStart(k)...(k + 1), isHeader: false))
            } else if let fn = name(line, #"^function\s+\w+"#) {
                owner = nil
                items.append(Item(key: fn, label: fn + "()", group: helpersGroup, lines: docStart(k)...blockEnd(k, indent: ""), isHeader: false))
            } else if let cls = owner, let method = name(line, #"^ {2}#?\w+(?=\()"#), !method.hasPrefix("__") {
                let label = method == "constructor" ? method : method + "()"
                items.append(Item(key: cls + "." + method, label: label, group: cls, lines: docStart(k)...blockEnd(k, indent: "  "), isHeader: false))
            } else if line.hasPrefix("}") {
                owner = nil
            }
        }
        self.items = items
    }

    public func item(_ key: String) -> Item? { items.first { $0.key == key } }

    /// O trecho de uma chave, ou nil se ela não existe no arquivo.
    public func excerpt(_ key: String) -> String? {
        guard let item = item(key) else { return nil }
        let lines = text.components(separatedBy: "\n")
        return lines[(item.lines.lowerBound - 1)..<min(item.lines.upperBound, lines.count)].joined(separator: "\n")
    }
}

/// O laboratório do cursor: aplica os métodos do Scanner num texto e registra o que cada um
/// devolve e se o cursor andou. Mesma lógica do laboratório do playground original.
public struct CursorLab: Sendable {
    public enum Operation: String, CaseIterable, Sendable {
        case peek, check, match, expect, next, skipWs, expectEnd

        public var needsPattern: Bool { [.check, .match, .expect].contains(self) }
    }

    public enum Highlight: Sendable, Equatable { case look, eat }

    public struct Entry: Sendable, Equatable, Identifiable {
        public let id: Int
        public let call: String
        public let result: String
        public let isError: Bool
        public let from: Int
        public let to: Int
    }

    public var source: String { didSet { reset() } }
    public var language: AppLanguage
    public private(set) var pos = 0
    /// Faixa em caracteres que o último check/match/expect casou.
    public private(set) var highlight: (range: Range<Int>, kind: Highlight)?
    public private(set) var log: [Entry] = []
    private var nextID = 0

    public init(source: String = "-42, x", language: AppLanguage) {
        self.source = source
        self.language = language
    }

    public mutating func reset() {
        pos = 0
        highlight = nil
        log = []
    }

    public mutating func run(_ op: Operation, pattern text: String) {
        let chars = Array(source)
        let before = pos
        let pattern = Pattern(text)
        if op.needsPattern, pattern == nil || text.isEmpty {
            record("s.\(op.rawValue)(…)", language.pick("invalid pattern", "padrão inválido"), error: true, from: before)
            return
        }
        let call = "s.\(op.rawValue)(\(op.needsPattern ? pattern!.display : ""))"
        let current = pos < chars.count ? String(chars[pos]) : ""
        var result = "undefined"
        var error = false
        var mark: (Range<Int>, Highlight)?

        switch op {
        case .peek:
            result = quoted(current)
        case .next:
            if pos >= chars.count {
                error = true
                result = language.pick("ParseError: unexpected end of input", "ParseError: fim inesperado da entrada")
            } else {
                result = quoted(current)
                pos += 1
            }
        case .check, .match, .expect:
            let found = pattern!.match(in: chars, at: pos)
            if let found {
                result = quoted(found)
                let range = pos..<(pos + found.count)
                if op == .check {
                    if !found.isEmpty { mark = (range, .look) }
                } else {
                    mark = (range, .eat)
                    pos += found.count
                }
            } else if op == .expect {
                error = true
                result = language.pick(
                    "ParseError at position \(pos): expected \(pattern!.display), got \(describe(current))",
                    "ParseError na posição \(pos): esperava \(pattern!.display), encontrou \(describe(current))"
                )
            } else {
                result = "null"
            }
        case .skipWs:
            while pos < chars.count, " \t\n\r".contains(chars[pos]) { pos += 1 }
        case .expectEnd:
            if pos < chars.count {
                error = true
                result = language.pick(
                    "ParseError at position \(pos): expected end of input, got \(describe(current))",
                    "ParseError na posição \(pos): esperava fim da entrada, encontrou \(describe(current))"
                )
            }
        }
        highlight = error ? nil : mark.map { (range: $0.0, kind: $0.1) }
        record(call, result, error: error, from: before)
    }

    private mutating func record(_ call: String, _ result: String, error: Bool, from: Int) {
        log.insert(Entry(id: nextID, call: call, result: result, isError: error, from: from, to: pos), at: 0)
        nextID += 1
        if log.count > 8 { log.removeLast(log.count - 8) }
    }

    private func quoted(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private func describe(_ c: String) -> String { c.isEmpty ? language.pick("end of input", "fim da entrada") : quoted(c) }

    /// Um texto literal ou um /RegExp/flags, como o campo Padrão do laboratório aceita.
    struct Pattern {
        let literal: String?
        let regex: NSRegularExpression?
        let display: String

        init?(_ text: String) {
            if let m = text.wholeMatch(of: /\/(.+)\/([a-z]*)/) {
                var options: NSRegularExpression.Options = []
                if m.2.contains("i") { options.insert(.caseInsensitive) }
                if m.2.contains("s") { options.insert(.dotMatchesLineSeparators) }
                if m.2.contains("m") { options.insert(.anchorsMatchLines) }
                guard let re = try? NSRegularExpression(pattern: String(m.1), options: options) else { return nil }
                literal = nil
                regex = re
                display = text
            } else {
                literal = text
                regex = nil
                display = "\"" + text + "\""
            }
        }

        /// O que casa começando exatamente em `pos`, como uma RegExp grudenta (flag y).
        func match(in chars: [Character], at pos: Int) -> String? {
            let rest = String(chars[min(pos, chars.count)...])
            if let literal {
                return !literal.isEmpty && rest.hasPrefix(literal) ? literal : nil
            }
            let ns = rest as NSString
            guard let m = regex?.firstMatch(in: rest, options: .anchored, range: NSRange(location: 0, length: ns.length)) else { return nil }
            return ns.substring(with: m.range)
        }
    }
}
