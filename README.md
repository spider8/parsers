# Parsers

App nativo de macOS para aprender parsers, do texto à árvore. Junta numa janela só o Guia de
Parsers, os 19 exercícios do Playground de descida recursiva, a Biblioteca do Scanner e uma
bancada que compara descida recursiva, Pratt e LR(1) na mesma expressão.

SwiftUI com o visual Liquid Glass, Swift 6 com concorrência estrita, macOS 26 ou mais novo.

## Rodar

```bash
./build.sh run
```

Compila em release, monta `build/Parsers.app` e abre. Para abrir direto numa tela:

```bash
./build.sh run -route chapter:pratt
```

Rotas: `welcome`, `chapter:<id>` (ids em `Sources/Parsers/Catalog.swift`), `exercise:<id>`,
`grammar`, `bench`, `library`. Sem `-route`, o app reabre na última tela.

## Testar

```bash
swift test
```

Os testes ficam em `Tests/ParsersCoreTests` e cobrem a lógica: os 19 exercícios contra as
soluções de referência no JavaScriptCore, o guia extraído, a ponte com o motor JS do guia, a
bancada, a análise de gramática e a biblioteca. As telas foram conferidas no app aberto.

## Como está organizado

| Pasta | O que tem |
|---|---|
| `Sources/ParsersCore` | Lógica sem interface: EBNF e diagramas de sintaxe, execução dos exercícios no JavaScriptCore, o motor do guia (`GuideEngine` e as extensões `GuideEngine+…`), `Workbench` (as três técnicas da bancada), `GrammarAnalysis`, `TreeLayout`, `ScannerLibrary` |
| `Sources/Parsers` | O app: navegação, barra lateral, exercícios, capítulos, Gramática, Bancada, Biblioteca, Boas-vindas |
| `Sources/Parsers/Demos` | Um arquivo por diagrama interativo do guia; `DemoKit.swift` tem as peças comuns |
| `Resources` | `exercises.json`, `guide.json`, `library.json` e o JavaScript que roda no app (`js/`) |
| `tools` | Extratores e os artefatos de origem em `tools/sources` |

O progresso fica em `~/Library/Application Support/Parsers/progresso.json`: código e
testes de cada exercício, capítulos lidos, o `calc.gram` editado e as telas recentes.

## De onde vem o conteúdo

O conteúdo não é escrito à mão no app. Ele é extraído dos artefatos originais, guardados em
`tools/sources`:

```bash
node tools/extract-playground.mjs
```

```bash
node tools/extract-guide.mjs
```

O primeiro gera `exercises.json`, `library.json` e o runtime em `Resources/js`. O segundo gera
`guide.json` e `js/guide-engine.js`. Os dois só usam o Node, sem dependências. Rodados de novo
sobre os mesmos arquivos, dão o mesmo resultado.

Os quadros do protótipo de design (Boas-vindas, Pratt e Bancada) estão em
`tools/sources/design`. `tools/demo-brief.md` descreve como portar um diagrama do guia para
SwiftUI.
