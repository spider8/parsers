import Foundation
import Testing
@testable import ParsersCore

private let book = try! ExerciseBook.load(from: ResourceLocator.directory)
private let runner = ExerciseRunner(sources: try! RuntimeSources.load(from: ResourceLocator.directory))

/// Uma resposta errada plausível: a solução de referência com um trecho trocado, do jeito que
/// alguém erraria resolvendo o exercício.
struct WrongAnswer: CustomTestStringConvertible, Sendable {
    let id: String
    let mistake: String
    let find: String
    let replace: String

    var testDescription: String { "\(id): \(mistake)" }
}

private func wrong(_ id: String, _ mistake: String, _ find: String, _ replace: String) -> WrongAnswer {
    WrongAnswer(id: id, mistake: mistake, find: find, replace: replace)
}

private let trailingComma = "{ if (s.check(']')) break; itens.push(elemento()); }"

private let wrongAnswers: [WrongAnswer] = [
    wrong("hora", "aceita lixo depois da hora", "s.expectEnd();", ""),
    wrong("hora", "dígito com repetição", "s.expect(/[0-9]/, 'um dígito');", "s.expect(/[0-9]+/, 'um dígito');"),
    wrong("literais", "false devolve true", "s.expect('false'); return false;", "s.expect('false'); return true;"),
    wrong("literais", "aceita lixo depois do literal", "s.expectEnd();", ""),
    wrong("binario", "soma os bits em vez de deslocar", "v = v * 2 + bit();", "v = v + bit();"),
    wrong("binario", "aceita a entrada vazia", "let v = bit();", "let v = 0;"),
    wrong("numero", "aceita ponto sem dígitos", "if (s.match('.')) digitos();", "if (s.match('.')) while (s.check(/[0-9]/)) s.next();"),
    wrong("numero", "aceita zeros à esquerda", "if (s.match('0')) return;", "s.match('0');"),
    wrong("parenteses", "soma as profundidades dos irmãos", "max = Math.max(max, grupo());", "max = max + grupo();"),
    wrong("parenteses", "aceita parêntese sobrando", "s.expectEnd();", ""),
    wrong("listas", "aceita vírgula no fim", "while (s.match(',')) itens.push(elemento());", "while (s.match(',')) \(trailingComma)"),
    wrong("listas", "esquece o sinal de menos", "s.match('-');", ""),
    wrong("comandos", "aceita vírgula no fim dos argumentos", "while (s.match(',')) args.push(inteiro());", "while (s.match(',')) { if (s.check(')')) break; args.push(inteiro()); }"),
    wrong("comandos", "esquece a alternativa vazia", "return { tipo: 'ref', nome: n };", "s.error('esperava = ou (');"),
    wrong("subtracao", "operandos da subtração trocados", "v = op === '+' ? v + dir : v - dir;", "v = op === '+' ? v + dir : dir - v;"),
    wrong("subtracao", "só um operador", "while (s.check(/[-+]/)) {", "if (s.check(/[-+]/)) {"),
    wrong("precedencia", "só uma multiplicação por termo", #"while (s.check(/[*\/]/)) {"#, #"if (s.check(/[*\/]/)) {"#),
    wrong("precedencia", "parêntese sem fechar", "    s.expect(')');", "    s.match(')');"),
    wrong("potencia", "potência associando à esquerda", "return base ** unario();", "return base ** primario();"),
    wrong("potencia", "menos unário sem repetição", "if (tok('-')) return -unario();", "if (tok('-')) return -potencia();"),
    wrong("operadores", "todo operador associa à direita", "const dir = expr(BP[op] + 1);", "const dir = expr(BP[op]);"),
    wrong("operadores", "ternário associa à esquerda", "const nao = expr(BP['?']);", "const nao = expr(BP['?'] + 1);"),
    wrong("posfixo", "prefixo pega só o primário", "if (op) return { op, arg: unario() };", "if (op) return { op, arg: primario() };"),
    wrong("posfixo", "aceita vírgula no fim dos argumentos", "while (s.match(',')) args.push(expr());", "while (s.match(',')) { if (s.check(')')) break; args.push(expr()); }"),
    wrong("calculadora", "potência associando à esquerda", "if (ts.match('op', '^')) return base ** unario();", "if (ts.match('op', '^')) return base ** primario();"),
    wrong("calculadora", "variável desconhecida passa", "if (!Object.hasOwn(ENV.vars, t.value)) ts.error('variável desconhecida: ' + t.value, t);", ""),
    wrong("json", "aceita caractere de controle na string", "if (c < ' ') s.error('caractere de controle dentro de string');", ""),
    wrong("json", "aceita zeros à esquerda", "-?(0|[1-9][0-9]*)", "-?[0-9]+"),
    wrong("sql", "ordem padrão errada", "dir: d ? d.value : 'ASC'", "dir: d ? d.value : 'DESC'"),
    wrong("sql", "aspas dobradas não viram uma", #"if (s.match("''")) { txt += "'"; continue; }"#, ""),
    wrong("regex", "aceita faixa invertida", "if (ate < de) s.error('faixa invertida: ' + de + '-' + ate, pos);", ""),
    wrong("regex", "esquece o quantificador ?", "const quant = s.match(/[*+?]/);", "const quant = s.match(/[*+]/);"),
    wrong("setas", "não volta o cursor ao falhar", "s.pos = inicio;", ""),
    wrong("setas", "corpo da seta não aceita outra seta", "return { params: ps, corpo: expr() };", "return { params: ps, corpo: soma() };"),
    wrong("mini", "bloco sem escopo próprio", "executa(i.corpo, { vars: new Map(), pai: amb }, saida);", "executa(i.corpo, amb, saida);"),
    wrong("mini", "todo operador associa à direita", "b: expr(BP[t.value] + 1) };", "b: expr(BP[t.value]) };"),
    wrong("panico", "descarta só um token", "      sincroniza();", "      ts.next();"),
    wrong("panico", "não para na próxima instrução", "if (ts.check('kw', 'let') || ts.check('kw', 'print')) return;", ""),
]

@Test func everyExerciseHasWrongAnswers() {
    let covered = Set(wrongAnswers.map(\.id))
    #expect(covered == Set(book.exercises.map(\.id)))
}

@Test(.timeLimit(.minutes(1)), arguments: wrongAnswers)
func wrongAnswerIsRefused(_ answer: WrongAnswer) async {
    let ex = book.exercise(id: answer.id)!
    #expect(ex.solution.components(separatedBy: answer.find).count == 2, "o trecho não aparece uma única vez na solução")
    let code = ex.solution.replacingOccurrences(of: answer.find, with: answer.replace)

    var failed = 0
    var compileError: CompileError?
    for await event in runner.suite(code: code, exercise: ex) {
        switch event {
        case .test(let t): if !t.passed { failed += 1 }
        case .compileFailed(let e): compileError = e
        case .finished: break
        }
    }
    #expect(compileError == nil)
    #expect(failed > 0, "os testes do exercício aceitam esta resposta errada")
}
