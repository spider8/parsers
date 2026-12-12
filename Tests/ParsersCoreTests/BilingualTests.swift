import Foundation
import Testing
@testable import ParsersCore

// Os dois idiomas têm o mesmo curso: mesmos capítulos, blocos, exercícios e testes, e nenhum
// trecho de um idioma esquecido no outro.

@Test func languageFollowsArgumentThenChoiceThenSystem() {
    #expect(AppLanguage.resolve(argument: "pt", saved: "en", preferred: ["en-US"]) == .pt)
    #expect(AppLanguage.resolve(argument: "EN", saved: "pt", preferred: ["pt-BR"]) == .en)
    #expect(AppLanguage.resolve(argument: "fr", saved: "pt", preferred: ["en-US"]) == .pt)
    #expect(AppLanguage.resolve(argument: nil, saved: "en", preferred: ["pt-BR"]) == .en)
    #expect(AppLanguage.resolve(argument: nil, saved: nil, preferred: ["pt-BR", "en-US"]) == .pt)
    #expect(AppLanguage.resolve(argument: nil, saved: nil, preferred: ["pt-PT"]) == .pt)
    #expect(AppLanguage.resolve(argument: nil, saved: nil, preferred: ["pt"]) == .pt)
    #expect(AppLanguage.resolve(argument: nil, saved: nil, preferred: ["en-GB", "pt-BR"]) == .en)
    #expect(AppLanguage.resolve(argument: nil, saved: nil, preferred: ["fr-FR"]) == .en)
    #expect(AppLanguage.resolve(argument: nil, saved: nil, preferred: []) == .en)
}

private func json(_ language: AppLanguage, _ file: String) throws -> [String: Any] {
    let data = try Data(contentsOf: ResourceLocator.directory(for: language).appendingPathComponent(file))
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

/// O esqueleto de um capítulo: tipo e identificadores de cada bloco, na ordem.
private func skeleton(_ chapter: [String: Any]) -> [String] {
    let blocks = chapter["blocks"] as? [[String: Any]] ?? []
    return blocks.map { block in
        let keys = ["type", "id", "anchor", "level"].compactMap { key in block[key].map { "\(key)=\($0)" } }
        let counts = block.compactMap { key, value in (value as? [Any]).map { "\(key)#\($0.count)" } }.sorted()
        return (keys + counts).joined(separator: " ")
    }
}

@Test func guideHasTheSameShapeInBothLanguages() throws {
    let en = try #require(try json(.en, "guide.json")["chapters"] as? [[String: Any]])
    let pt = try #require(try json(.pt, "guide.json")["chapters"] as? [[String: Any]])
    #expect(en.map { $0["id"] as? String } == pt.map { $0["id"] as? String })
    for (a, b) in zip(en, pt) {
        #expect(skeleton(a) == skeleton(b), "\(a["id"] ?? "?")")
    }
    let enCode = try #require(try json(.en, "guide.json")["rdCode"] as? [String: Any])
    let ptCode = try #require(try json(.pt, "guide.json")["rdCode"] as? [String: Any])
    #expect(Set(enCode.keys) == Set(ptCode.keys))
}

@Test func exercisesHaveTheSameShapeInBothLanguages() throws {
    let en = try ExerciseBook.load(from: ResourceLocator.directory(for: .en))
    let pt = try ExerciseBook.load(from: ResourceLocator.directory(for: .pt))
    #expect(en.modules.count == pt.modules.count)
    #expect(en.exercises.map(\.id) == pt.exercises.map(\.id))
    for (a, b) in zip(en.exercises, pt.exercises) {
        #expect(a.module == b.module, "\(a.id)")
        #expect(a.level == b.level, "\(a.id)")
        #expect(a.hints.count == b.hints.count, "\(a.id)")
        #expect(a.links.map(\.url) == b.links.map(\.url), "\(a.id)")
        // As entradas podem ter nomes traduzidos (soma(1,2) e sum(1,2)); o resto é igual.
        #expect(a.tests.count == b.tests.count, "\(a.id)")
        #expect(a.tests.map(\.reject) == b.tests.map(\.reject), "\(a.id)")
        #expect(a.tests.map(\.pos) == b.tests.map(\.pos), "\(a.id)")
    }
}

@Test func libraryHasTheSameShapeInBothLanguages() throws {
    let en = try ScannerLibrary.load(from: ResourceLocator.directory(for: .en))
    let pt = try ScannerLibrary.load(from: ResourceLocator.directory(for: .pt))
    #expect(en.methods.map(\.key) == pt.methods.map(\.key))
    #expect(en.mistakes.count == pt.mistakes.count)
    #expect(en.pick.count == pt.pick.count)
    #expect(en.tokenStream.count == pt.tokenStream.count)
    // A Biblioteca aponta linhas do scanner.ts: os dois arquivos precisam ter as mesmas linhas.
    for file in ["scanner.ts", "scanner.d.ts"] {
        let lines = try AppLanguage.allCases.map { language in
            try String(contentsOf: ResourceLocator.directory(for: language).appendingPathComponent(file), encoding: .utf8)
                .components(separatedBy: "\n").count
        }
        #expect(lines[0] == lines[1], "\(file)")
    }
}

// MARK: Texto esquecido no outro idioma

/// Palavras que só existem em português (ou acentos que o inglês não usa).
private let portuguese = try! NSRegularExpression(
    pattern: #"[ãõçâêôÃÕÇÂÊÔ]|\b(não|é|são|está|então|também|você|uma|para|com|sem|quando|cada|regra|entrada|saída|árvore|esperava|encontrou|depois|isso|essa|esse|aqui|ainda|já|só|pelo|pela|número|função|laço|exercício|capítulo|dica)\b"#,
    options: [.caseInsensitive]
)
/// Palavras comuns que não existem em português.
private let english = try! NSRegularExpression(pattern: #"\b(the|which|you|your|when|with|returns|should|would|there|their)\b"#)

/// Texto corrido de um valor JSON: sem SVG, sem marcação e sem código, que tem nomes próprios.
private func prose(_ value: Any, path: String = "", into out: inout [(String, String)]) {
    switch value {
    case let dict as [String: Any]:
        for (key, v) in dict where !["svg", "url", "anchor", "in", "out", "outShort", "outPretty", "starter",
                                     "solution", "sample", "grammar", "returns", "code", "example", "signature",
                                     "prelude", "factoryPrelude", "declarations", "rdCode", "segments", "spans"].contains(key) {
            prose(v, path: path + "/" + key, into: &out)
        }
    case let list as [Any]:
        for (i, v) in list.enumerated() { prose(v, path: "\(path)[\(i)]", into: &out) }
    case let text as String:
        let plain = text
            .replacingOccurrences(of: #"<svg[\s\S]*?</svg>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"<(code|pre|kbd)>[\s\S]*?</\1>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"https?://\S+"#, with: " ", options: .regularExpression)
        out.append((path, plain))
    default:
        break
    }
}

private func leftovers(_ language: AppLanguage, matching pattern: NSRegularExpression, allowed: Set<String> = []) throws -> [String] {
    var found: [String] = []
    for file in ["guide.json", "exercises.json", "library.json"] {
        var texts: [(String, String)] = []
        prose(try json(language, file), into: &texts)
        // Títulos das fontes citadas ficam no idioma original.
        for (path, text) in texts where !(path.contains("/items[") && path.hasSuffix("/title")) {
            for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let word = String(text[Range(match.range, in: text)!])
                if allowed.contains(word) { continue }
                let around = text.index(text.startIndex, offsetBy: max(0, match.range.location - 30), limitedBy: text.endIndex) ?? text.startIndex
                found.append("\(file)\(path): …\(text[around...].prefix(70))")
            }
        }
    }
    return found
}

@Test func englishContentHasNoPortugueseLeft() throws {
    // "façade" é a palavra inglesa (as árvores red-green do Roslyn); "é" aparece como o
    // caractere que um escape é produz no exercício de JSON.
    let found = try leftovers(.en, matching: portuguese, allowed: ["ç", "é"])
    #expect(found.isEmpty, "\(found.prefix(10).joined(separator: "\n"))")
}

@Test func portugueseContentHasNoEnglishLeft() throws {
    let found = try leftovers(.pt, matching: english)
    #expect(found.isEmpty, "\(found.prefix(10).joined(separator: "\n"))")
}

/// Todo texto de um valor JSON, código e dados de teste incluídos. Ids e âncoras ficam
/// de fora: são os mesmos nos dois idiomas, porque as rotas e o progresso usam eles.
private func allStrings(_ value: Any, path: String = "", into out: inout [(String, String)]) {
    switch value {
    case let dict as [String: Any]:
        for (key, v) in dict where !["svg", "id", "anchor", "chapter", "link", "href"].contains(key) { allStrings(v, path: path + "/" + key, into: &out) }
    case let list as [Any]:
        for (i, v) in list.enumerated() { allStrings(v, path: "\(path)[\(i)]", into: &out) }
    case let text as String:
        out.append((path, text))
    default:
        break
    }
}

@Test func englishCodeAndTestDataHaveNoPortuguese() throws {
    // O teste acima pula código e entradas de teste; aqui entram eles, contra os nomes
    // em português que os exemplos costumavam usar.
    let names = try NSRegularExpression(
        pattern: #"\b(não|esperava|nome|idade|soma|valor|pessoas|apelido|cidade|ola|olá|mundo|fim|linha|coluna|resultado|exemplo|comentário)\b"#,
        options: [.caseInsensitive]
    )
    var found: [String] = []
    for file in ["guide.json", "exercises.json", "library.json"] {
        var texts: [(String, String)] = []
        allStrings(try json(.en, file), into: &texts)
        for (path, text) in texts where names.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
            found.append("\(file)\(path): \(text.prefix(80))")
        }
    }
    #expect(found.isEmpty, "\(found.prefix(10).joined(separator: "\n"))")
}

@Test func englishLibrarySourceHasNoPortugueseComments() throws {
    for file in ["scanner.ts", "scanner.d.ts"] {
        let text = try String(contentsOf: ResourceLocator.directory(for: .en).appendingPathComponent(file), encoding: .utf8)
        let hits = portuguese.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            String(text[Range(match.range, in: text)!])
        }
        #expect(hits.isEmpty, "\(file): \(hits.prefix(5))")
    }
}

// MARK: Mensagens do runtime

private func firstOutcome(_ code: String, exercise id: String, test: Int = 0, language: AppLanguage) async throws -> TestOutcome {
    let book = try ExerciseBook.load(from: ResourceLocator.directory(for: language))
    let exercise = try #require(book.exercise(id: id))
    let runner = ExerciseRunner(sources: try RuntimeSources.load(for: language), language: language)
    for await event in runner.suite(code: code, exercise: exercise, tests: [exercise.tests[test]]) {
        if case .test(let outcome) = event { return outcome }
    }
    Issue.record("no outcome")
    throw CancellationError()
}

@Test(arguments: AppLanguage.allCases)
func scannerErrorsSpeakTheSelectedLanguage(_ language: AppLanguage) async throws {
    // "12:30" com um parser que exige "-" no lugar de ":".
    let code = "function parse(src: string) { const s = new Scanner(src); s.expect(/[0-9]+/); s.expect('-'); }"
    let outcome = try await firstOutcome(code, exercise: "hora", language: language)
    let message = try #require(outcome.error?.message)
    #expect(message.contains(language.pick("expected \"-\", got \":\"", "esperava \"-\", encontrou \":\"")), "\(message)")
}

@Test(arguments: AppLanguage.allCases)
func runtimeFailuresSpeakTheSelectedLanguage(_ language: AppLanguage) async throws {
    let noParse = try await firstOutcome("const x = 1;", exercise: "hora", language: language)
    #expect(noParse.error?.message == language.pick(
        "Define a parse(src) function at the top level.",
        "Defina uma função parse(src) no topo do código."
    ))
    let leftRecursive = """
    let s: Scanner;
    function parse(src: string) { s = new Scanner(src); return expr(); }
    function expr(): number { const l = expr(); s.expect('-'); return l; }
    """
    let loop = try await firstOutcome(leftRecursive, exercise: "subtracao", language: language)
    #expect(loop.error?.message.hasPrefix(language.pick("Left recursion: ", "Recursão à esquerda: ")) == true, "\(loop.error?.message ?? "")")
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func diagramStepsSpeakTheSelectedLanguage(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    let accepted = engine.lrTrace("1 + 2")
    #expect(accepted.ok)
    #expect(accepted.steps.last?.msg.contains(language.pick("The stack holds the complete tree", "A pilha guarda a árvore completa")) == true)
    let rejected = engine.recursiveDescent("1 + * 2")
    #expect(!rejected.ok)
    #expect(rejected.steps.last?.msg.hasPrefix(language.pick("Syntax error: ", "Erro de sintaxe: ")) == true)
    let english = engine.recursiveDescent("(1 + 2) * 3").steps.map(\.msg).joined(separator: " ")
    if language == .en {
        #expect(portuguese.firstMatch(in: english, range: NSRange(english.startIndex..., in: english)) == nil, "\(english.prefix(200))")
    }
}
