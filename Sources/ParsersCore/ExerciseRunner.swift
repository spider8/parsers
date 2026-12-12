import Foundation
import JavaScriptCore

/// Os pedaços de JavaScript que o playground original rodava num Web Worker.
public struct RuntimeSources: Sendable {
    public let shared: String
    public let runtime: String
    public let scanner: String
    public let harness: String
    public let sucrase: String
    /// A biblioteca em TypeScript e as declarações de tipo, para leitura.
    public let scannerTypeScript: String
    public let declarations: String

    /// O runtime é o mesmo nos dois idiomas; a biblioteca em TypeScript, com os comentários, é traduzida.
    public static func load(for language: AppLanguage) throws -> RuntimeSources {
        func read(_ dir: URL, _ name: String) throws -> String {
            try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        }
        let js = ResourceLocator.jsDirectory
        let localized = ResourceLocator.directory(for: language)
        return RuntimeSources(
            shared: try read(js, "shared.js"),
            runtime: try read(js, "runtime.js"),
            scanner: try read(js, "scanner.js"),
            harness: try read(js, "harness.js"),
            sucrase: try read(js, "sucrase.js"),
            scannerTypeScript: try read(localized, "scanner.ts"),
            declarations: try read(localized, "scanner.d.ts")
        )
    }
}

/// Erro que impede o código de rodar: sintaxe, ou o arquivo não compila.
public struct CompileError: Error, Hashable, Sendable {
    public let message: String
    /// Linha no código do aluno, contando de 1.
    public let line: Int?
}

/// Por que uma execução falhou, no formato que o harness do playground produz.
public struct RunError: Decodable, Hashable, Sendable {
    /// "parse" (ParseError), "runtime" (outra exceção) ou "fatal" (laço, recursão, tempo).
    public let kind: String
    public let fatal: String?
    public let message: String
    public let rule: String?
    public let pos: Int?
    public let line: Int?
    public let name: String?

    static func timeout(language: AppLanguage) -> RunError {
        RunError(
            kind: "fatal", fatal: "timeout",
            message: language.pick(
                "Timed out (2.5 s): likely an infinite loop. Check that every iteration of your while loop consumes something from the input.",
                "Tempo esgotado (2,5 s): provável laço infinito. Confira se cada volta do while consome alguma coisa da entrada."
            ),
            rule: nil, pos: nil, line: nil, name: nil
        )
    }

    static func skipped(language: AppLanguage) -> RunError {
        RunError(
            kind: "fatal", fatal: "skipped",
            message: language.pick(
                "Skipped: earlier tests in this run timed out. Fix the infinite loop and run again.",
                "Não rodou: outros testes desta rodada esgotaram o tempo. Corrija o laço infinito e rode de novo."
            ),
            rule: nil, pos: nil, line: nil, name: nil
        )
    }
}

public struct TestOutcome: Hashable, Sendable {
    public let index: Int
    public let passed: Bool
    /// value, rejected, accepted, pos, runtime, fatal ou parse.
    public let why: String?
    public let error: RunError?
    public let got: String?
    public let gotShort: String?
    public let milliseconds: Double
    public let logs: [String]
}

public enum SuiteEvent: Hashable, Sendable {
    case compileFailed(CompileError)
    case test(TestOutcome)
    case finished
}

/// Uma execução de `parse(input)` com o rastro das chamadas de cada regra.
public struct TraceResult: Hashable, Sendable {
    public let ok: Bool
    public let milliseconds: Double
    public let logs: [String]
    public let ruleNames: [String]
    /// Eventos no formato do runtime: [1, regra, início, args, linha] ao entrar,
    /// [0, fim, valor?] ao sair e [2, fim, mensagem] ao sair com exceção.
    public let events: [[JSONValue]]
    public let truncated: Bool
    public let got: String?
    public let error: RunError?
    public let compileError: CompileError?
    /// Posições de erro que o próprio resultado aponta (exercício de recuperação).
    public let marks: [Int]
}

/// Roda o código do aluno no JavaScriptCore, um teste de cada vez, com limite de tempo.
///
/// Cada programa ganha um contexto novo, como o playground criava um Worker novo. Um laço
/// infinito é interrompido pelo watchdog do JavaScriptCore; depois disso o contexto é
/// descartado e os testes seguintes continuam num contexto novo.
///
/// O watchdog depende de uma função privada do sistema. Por isso o Swift também conta o tempo:
/// o JavaScript roda numa fila própria e, se não voltar no prazo mais uma folga, a rodada
/// termina com "tempo esgotado" do mesmo jeito. Uma rodada nunca fica presa.
public final class ExerciseRunner: @unchecked Sendable {
    public static let timeLimit: TimeInterval = 2.5
    /// Quanto o Swift espera além do prazo antes de desistir de um contexto que não voltou.
    static let grace: TimeInterval = 1
    /// Depois de tantos testes com tempo esgotado, os que faltam não rodam: o mesmo laço
    /// faria a rodada inteira custar 2,5 s por teste.
    static let maxTimeouts = 3

    private let sources: RuntimeSources
    private let language: AppLanguage
    private let usesWatchdog: Bool
    private let queue = DispatchQueue(label: "parsers.runner", qos: .userInitiated)
    private var compiler: JSContext?

    public convenience init(sources: RuntimeSources, language: AppLanguage) {
        self.init(sources: sources, language: language, usesWatchdog: true)
    }

    /// Sem o watchdog, só o prazo do Swift interrompe a espera. Existe para os testes.
    init(sources: RuntimeSources, language: AppLanguage, usesWatchdog: Bool) {
        self.sources = sources
        self.language = language
        self.usesWatchdog = usesWatchdog
    }

    // MARK: API

    public func suite(code: String, exercise: Exercise, tests: [ExerciseTest]? = nil) -> AsyncStream<SuiteEvent> {
        let tests = tests ?? exercise.tests
        let cancel = CancelFlag()
        return AsyncStream { continuation in
            continuation.onTermination = { _ in cancel.set() }
            queue.async {
                self.runSuite(code: code, exercise: exercise, tests: tests, cancel: cancel) { continuation.yield($0) }
                continuation.yield(.finished)
                continuation.finish()
            }
        }
    }

    public func trace(code: String, exercise: Exercise, input: String) async -> TraceResult {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.runTrace(code: code, exercise: exercise, input: input))
            }
        }
    }

    /// Só a compilação (tirar os tipos e montar o programa), para mostrar erros de sintaxe.
    public func check(code: String, exercise: Exercise) async -> CompileError? {
        await withCheckedContinuation { continuation in
            queue.async {
                switch self.compile(code: code, exercise: exercise) {
                case .success: continuation.resume(returning: nil)
                case .failure(let error): continuation.resume(returning: error)
                }
            }
        }
    }

    // MARK: Compilação

    private struct Program {
        let source: String
        let offset: Int
        let userLines: Int
    }

    private func compilerContext() -> JSContext {
        if let compiler { return compiler }
        let ctx = JSContext()!
        ctx.evaluateScript("var self = this;")
        ctx.evaluateScript(sources.sucrase)
        ctx.evaluateScript(sources.shared)
        compiler = ctx
        return ctx
    }

    private func compile(code: String, exercise: Exercise) -> Result<Program, CompileError> {
        let ctx = compilerContext()
        ctx.exception = nil
        guard let strip = ctx.objectForKeyedSubscript("__tsStrip"),
              let stripped = strip.call(withArguments: [code]), ctx.exception == nil,
              let js = stripped.toString()
        else {
            let e = ctx.exception
            ctx.exception = nil
            let raw = e?.objectForKeyedSubscript("message")?.toString() ?? language.pick("syntax error", "erro de sintaxe")
            let message = raw.replacingOccurrences(of: #"\s*\(\d+:\d+\)\s*$"#, with: "", options: .regularExpression)
            let line = e?.objectForKeyedSubscript("loc")?.objectForKeyedSubscript("line")
            return .failure(CompileError(
                message: "SyntaxError: " + message,
                line: line.flatMap { $0.isNumber ? Int($0.toInt32()) : nil }
            ))
        }

        let parts: [String: String] = [
            "shared": sources.shared, "runtime": sources.runtime,
            "scanner": sources.scanner, "harness": sources.harness,
        ]
        var ex: [String: String] = [:]
        if let p = exercise.prelude { ex["prelude"] = p }
        if let p = exercise.factoryPrelude { ex["fprelude"] = p }
        let built = ctx.objectForKeyedSubscript("__buildWorkerSrc").call(withArguments: [js, parts, ex])!
        return .success(Program(
            source: built.objectForKeyedSubscript("src").toString(),
            offset: Int(built.objectForKeyedSubscript("offset").toInt32()),
            userLines: Int(built.objectForKeyedSubscript("userLines").toInt32())
        ))
    }

    // MARK: Execução

    private static let sourceURL = URL(string: "parser.js")!

    /// O lugar do Worker: `self.postMessage` guarda as mensagens para o Swift ler.
    private static let shim = """
    var self = this;
    self.location = { href: 'parser.js' };
    var __outbox = [];
    self.postMessage = function (m) { __outbox.push(m); };
    var performance = { now: function () { return __nowMs(); } };
    var __parseJSON = JSON.parse;
    function __send(json, marksField) {
      __outbox = [];
      self.onmessage({ data: __parseJSON(json) });
      var out = __outbox.map(function (m) {
        if (marksField && m.type === 'run') {
          var v = m.value;
          m.marks = v && Array.isArray(v[marksField]) ? v[marksField].filter(function (p) { return Number.isInteger(p); }) : [];
        }
        delete m.value;
        return m;
      });
      return JSON.stringify(out);
    }
    """

    private enum Reply {
        case messages([[String: Any]])
        /// O watchdog interrompeu o JavaScript: o contexto morreu, mas a thread voltou.
        case interrupted
        /// O JavaScript não voltou nem depois da folga. A thread dele continua presa.
        case stuck
    }

    /// Um contexto do JavaScriptCore e a fila onde tudo dele acontece.
    ///
    /// Nenhum `JSValue` deste contexto pode nascer em outra thread: ao ser liberado ele pede a
    /// trava da máquina virtual, e se o JavaScript estiver preso num laço a thread que o libera
    /// (a do runner, ao esvaziar o autorelease pool) fica presa junto.
    private final class Sandbox: @unchecked Sendable {
        private let context: JSContext
        private let watchdog: Watchdog?
        private let worker: DispatchQueue

        init(program: Program, language: AppLanguage, usesWatchdog: Bool, compileError: inout CompileError?) {
            let worker = DispatchQueue(label: "parsers.sandbox", qos: .userInitiated)
            let (context, error) = worker.sync {
                autoreleasepool { () -> (JSContext, CompileError?) in
                    let context = JSContext(virtualMachine: JSVirtualMachine())!
                    let start = DispatchTime.now().uptimeNanoseconds
                    let now: @convention(block) () -> Double = {
                        Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                    }
                    context.setObject(now, forKeyedSubscript: "__nowMs" as NSString)
                    context.evaluateScript("var __LANG = '\(language.rawValue)';\n" + ExerciseRunner.shim)
                    context.evaluateScript(program.source, withSourceURL: ExerciseRunner.sourceURL)
                    guard let e = context.exception else { return (context, nil) }
                    context.exception = nil
                    return (context, Self.compileError(e, program: program, language: language))
                }
            }
            self.worker = worker
            self.context = context
            watchdog = usesWatchdog ? Watchdog(context: context) : nil
            compileError = error
        }

        static func compileError(_ e: JSValue, program: Program, language: AppLanguage) -> CompileError {
            var line: Int?
            if let l = e.objectForKeyedSubscript("line"), l.isNumber { line = Int(l.toInt32()) - program.offset }
            var tail = false
            if let l = line, l > program.userLines { line = program.userLines; tail = true }
            if let l = line, l < 1 { line = nil }
            let name = e.objectForKeyedSubscript("name")?.toString() ?? "Error"
            let message = e.objectForKeyedSubscript("message")?.toString() ?? language.pick("syntax error", "erro de sintaxe")
            let suffix = tail ? language.pick(
                " (at end of code: missing a closing brace or parenthesis?)",
                " (no fim do código: falta fechar alguma chave ou parêntese?)"
            ) : ""
            return CompileError(message: "\(name): \(message)\(suffix)", line: line)
        }

        /// Manda uma mensagem ao harness e espera a resposta até o prazo mais a folga.
        func send(_ message: [String: Any], marksField: String?) -> Reply {
            guard let data = try? JSONSerialization.data(withJSONObject: message),
                  let json = String(data: data, encoding: .utf8)
            else { return .interrupted }
            let answer = Answer()
            let done = DispatchSemaphore(value: 0)
            worker.async { [self] in
                autoreleasepool { answer.set(call(json, marksField: marksField)) }
                done.signal()
            }
            let deadline = DispatchTime.now() + ExerciseRunner.timeLimit + ExerciseRunner.grace
            guard done.wait(timeout: deadline) == .success else { return .stuck }
            guard let text = answer.text, let data = text.data(using: .utf8),
                  let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
            else { return .interrupted }
            return .messages(list)
        }

        /// O texto que o harness devolveu, ou nil quando o watchdog interrompeu a execução.
        private func call(_ json: String, marksField: String?) -> String? {
            watchdog?.arm(seconds: ExerciseRunner.timeLimit)
            defer { watchdog?.disarm() }
            let fn = context.objectForKeyedSubscript("__send")!
            let result = fn.call(withArguments: [json, marksField as Any])
            if context.exception != nil || watchdog?.fired == true {
                context.exception = nil
                return nil
            }
            return result?.toString()
        }
    }

    private final class Answer: @unchecked Sendable {
        private let lock = NSLock()
        private var value: String?
        var text: String? { lock.withLock { value } }
        func set(_ text: String?) { lock.withLock { value = text } }
    }

    private func runSuite(code: String, exercise: Exercise, tests: [ExerciseTest], cancel: CancelFlag, emit: (SuiteEvent) -> Void) {
        let program: Program
        switch compile(code: code, exercise: exercise) {
        case .failure(let error): emit(.compileFailed(error)); return
        case .success(let p): program = p
        }
        let encodedTests: [[String: Any]]
        do {
            let data = try JSONEncoder().encode(tests)
            encodedTests = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] ?? []
        } catch {
            emit(.compileFailed(CompileError(
                message: language.pick("Could not prepare tests: \(error)", "Não consegui preparar os testes: \(error)"),
                line: nil
            )))
            return
        }

        func fail(_ index: Int, _ error: RunError, milliseconds: Double) {
            emit(.test(TestOutcome(index: index, passed: false, why: "fatal", error: error, got: nil,
                                   gotShort: nil, milliseconds: milliseconds, logs: [])))
        }

        var sandbox: Sandbox?
        var timeouts = 0
        for (i, test) in encodedTests.enumerated() {
            if cancel.isSet { return }
            if sandbox == nil {
                var error: CompileError?
                sandbox = Sandbox(program: program, language: language, usesWatchdog: usesWatchdog, compileError: &error)
                if let error { emit(.compileFailed(error)); return }
            }
            let message: [String: Any] = ["type": "suite", "tests": [test], "from": i]
            let reply = sandbox!.send(message, marksField: nil)
            if case .messages(let replies) = reply {
                if let test = replies.first(where: { $0["type"] as? String == "test" }) {
                    emit(.test(Self.outcome(test, index: i)))
                }
                continue
            }
            if cancel.isSet { return }
            fail(i, .timeout(language: language), milliseconds: Self.timeLimit * 1000)
            sandbox = nil
            timeouts += 1
            // Preso, cada teste a mais deixaria outra thread girando; e três esgotados já
            // dizem o que há para dizer.
            var stuck = false
            if case .stuck = reply { stuck = true }
            if stuck || timeouts == Self.maxTimeouts {
                for rest in encodedTests.indices.dropFirst(i + 1) { fail(rest, .skipped(language: language), milliseconds: 0) }
                return
            }
        }
    }

    private func runTrace(code: String, exercise: Exercise, input: String) -> TraceResult {
        let program: Program
        switch compile(code: code, exercise: exercise) {
        case .failure(let error): return .failure(compile: error)
        case .success(let p): program = p
        }
        var compileError: CompileError?
        let sandbox = Sandbox(program: program, language: language, usesWatchdog: usesWatchdog, compileError: &compileError)
        if let compileError { return .failure(compile: compileError) }
        guard case .messages(let replies) = sandbox.send(["type": "run", "input": input], marksField: exercise.marksField),
              let reply = replies.first
        else { return .failure(run: .timeout(language: language)) }

        let events: [[JSONValue]] = (reply["events"] as? [[Any]] ?? []).map { $0.map(Self.json) }
        return TraceResult(
            ok: reply["ok"] as? Bool ?? false,
            milliseconds: reply["ms"] as? Double ?? 0,
            logs: reply["logs"] as? [String] ?? [],
            ruleNames: reply["names"] as? [String] ?? [],
            events: events,
            truncated: reply["truncated"] as? Bool ?? false,
            got: reply["got"] as? String,
            error: Self.runError(reply["err"]),
            compileError: nil,
            marks: reply["marks"] as? [Int] ?? []
        )
    }

    // MARK: Conversões

    private static func outcome(_ m: [String: Any], index: Int) -> TestOutcome {
        TestOutcome(
            index: index,
            passed: m["status"] as? String == "pass",
            why: m["why"] as? String,
            error: runError(m["err"]),
            got: m["got"] as? String,
            gotShort: m["gotShort"] as? String,
            milliseconds: m["ms"] as? Double ?? 0,
            logs: m["logs"] as? [String] ?? []
        )
    }

    private static func runError(_ any: Any?) -> RunError? {
        guard let any, let data = try? JSONSerialization.data(withJSONObject: any) else { return nil }
        return try? JSONDecoder().decode(RunError.self, from: data)
    }

    private static func json(_ any: Any) -> JSONValue {
        switch any {
        case let n as NSNumber:
            return CFGetTypeID(n) == CFBooleanGetTypeID() ? .bool(n.boolValue) : .number(n.doubleValue)
        case let s as String: return .string(s)
        case let a as [Any]: return .array(a.map(json))
        case let o as [String: Any]: return .object(o.mapValues(json))
        default: return .null
        }
    }
}

extension TraceResult {
    static func failure(compile: CompileError) -> TraceResult {
        TraceResult(ok: false, milliseconds: 0, logs: [], ruleNames: [], events: [], truncated: false,
                    got: nil, error: nil, compileError: compile, marks: [])
    }

    static func failure(run: RunError) -> TraceResult {
        TraceResult(ok: false, milliseconds: 0, logs: [], ruleNames: [], events: [], truncated: false,
                    got: nil, error: run, compileError: nil, marks: [])
    }
}

final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}
