# Como portar um diagrama do Guia de Parsers para o app

Briefing para quem porta os diagramas interativos restantes (em paralelo, cada um num worktree).

## O projeto

App nativo de macOS em SwiftUI (Swift 6, macOS 15), em `~/Learn/parsers`. Ele ensina
parsers e migra para o nativo dois artefatos HTML: o "Playground de descida recursiva" e o
"Guia de Parsers" (`tools/sources/guia-de-parsers.html`). Os capítulos do guia já são páginas
nativas. Cada `<figure>` interativa virou um bloco `.demo(GuideDemo)` que
`Sources/Parsers/DemoView.swift` despacha pelo id. As demos ainda não portadas mostram
"Diagrama interativo em construção".

## Leia antes de escrever

- `Sources/Parsers/Demos/DemoKit.swift`: peças prontas. `TokenChip`/`TokenStrip`,
  `TreeView` (floresta com nós coloridos por `kind`, `fresh` destaca nós),
  `StepperBar` (início/anterior/reproduzir/próximo, régua e mensagem HTML do passo),
  `DemoInput` (campo com exemplos em chips), `ChipStyle`, `ErrorCaret`, `DemoPanel`,
  `PanelLabel`, `FlowLayout`, `CallStackView` (em RecursiveDescentDemo.swift) e `KindColor`.
- `Sources/Parsers/Demos/RecursiveDescentDemo.swift` e `PrattLab.swift` são os dois modelos
  já portados. Siga a forma deles.
- `Sources/ParsersCore/GuideEngine.swift`: roda o `Engine` do guia
  (`Resources/js/guide-engine.js`, extraído sem mudanças) no JavaScriptCore. Use
  `evaluate(_:)` para chamar o motor e decodificar JSON. Objetos com `label` e `kind` ganham
  um `id` estável, decodificável como `GuideTree`. `Set` vira array e `Map` vira objeto. Use
  `__try(fn)` para devolver `{value}` ou `{error: {message, at}}` em vez de lançar
  `ParseError`, e `__trace(tokens, fn)` para juntar os tokens a um rastro.
- `Sources/ParsersCore/TreeLayout.swift` e `Theme.swift` (cores; `TokenPalette`).
- `Sources/Parsers/ChapterView.swift`: `FigureCard`, `SVGFigure` e `RichTextView`
  (desenha o HTML simples das mensagens: `<code>`, `<b>`, `<em>`, listas).
- `Resources/guide.json`: o bloco de cada demo, com title, caption, steps e options.
- No HTML original, para cada demo: a marcação da `<figure>` e a função `initXxx` do script
  de interface (perto da linha 2492). O CSS fica no topo do arquivo, com o tema escuro nas
  linhas 39–48. O motor fica nas linhas 1894–2490.

## Regras

1. Uma `struct` SwiftUI por demo, em `Sources/Parsers/Demos/<Nome>Demo.swift`. Elas usam
   `@Environment(AppModel.self)` para chegar a `app.engine` e `app.guide`.
2. Uma ponte JS nova vai numa extensão em `Sources/ParsersCore/GuideEngine+<Assunto>.swift`:
   tipos `Decodable` para o resultado, uma `static let` com o JS e um método que chama
   `define(script)` e depois `evaluate(...)`. Não edite `GuideEngine.swift`, `DemoKit.swift`,
   `AppModel.swift` nem `ChapterView.swift`. Se precisar de uma peça comum nova, crie um
   arquivo seu.
3. Para ver o resultado você pode ligar a demo em `DemoView.swift` (um `case` no `switch`),
   mas **reverta esse arquivo antes do commit** (`git checkout Sources/Parsers/DemoView.swift`).
   Quem integra liga tudo depois.
4. Testes do que for lógica (ponte, rastros, decodificação) em
   `Tests/ParsersCoreTests/GuideEngine<Assunto>Tests.swift`, com Swift Testing
   (`import Testing`, `@MainActor @Test`). Confira valores concretos que o motor devolve.
5. Fidelidade ao original: os mesmos controles, exemplos, rótulos e mensagens em português,
   e o mesmo comportamento. Onde o original usa scroll ou hover, use o equivalente do macOS
   (botões de etapa, seleção por clique). Não invente conteúdo novo.
6. Código com cara de humano: comentários curtos em português, só onde explicam o porquê. Nada
   de cabeçalhos decorativos. Nomes de tipos e funções em inglês, como no resto do projeto.
7. Não rode `./build.sh run` nem abra o app: outras sessões usam o mesmo app e o mesmo
   bundle id. Verifique com `swift build` (sem warnings novos) e `swift test` (tudo passando).
8. Commit no seu branch com mensagem em português e o trailer
   `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Sem push.

## O que devolver

O nome do branch, os arquivos criados, e para cada demo o `case "<id>": <View>()` para o
`DemoView.swift`. Diga também o que ficou diferente do original e por quê.
