<p align="center"><img src="docs/icon.png" width="160" alt="Ícone do Parsers: uma árvore sintática de 1 + 2 * 3"></p>

<h1 align="center">Parsers</h1>

<p align="center"><em>do texto à árvore</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um app nativo para macOS para aprender como um parser funciona: um guia com diagramas que andam<br>
passo a passo, 25 exercícios em que você escreve o parser e os testes dizem na hora se ele aceita<br>
o que deve, e uma bancada que monta a mesma árvore com três técnicas diferentes.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
</p>

![Boas-vindas](docs/screenshots/pt-BR/welcome.png)

Feito em SwiftUI com o visual Liquid Glass do macOS 26, Swift 6 com concorrência estrita. O
código dos exercícios é TypeScript e roda no próprio app, no JavaScriptCore, sem servidor nem
Node.

## Idiomas

O app inteiro existe em português do Brasil e em inglês: interface, guia, exercícios, testes,
dicas, mensagens de erro do corretor e a biblioteca. Na primeira vez ele abre no primeiro idioma
da lista de idiomas preferidos do macOS (português de qualquer região dá português; qualquer outro
dá inglês). Para trocar, use o menu **Idioma** (**Language**, com o app em inglês) ou o seletor
das Boas-vindas: a troca é na hora e fica guardada. `-lang pt` ou `-lang en` força um idioma só
naquela execução. Os menus do sistema (Arquivo, Editar, Janela, Ajuda) seguem o idioma do macOS.

## O guia

Quinze capítulos, dos fundamentos às técnicas que os compiladores de verdade usam: o que um
parser faz, gramáticas, as duas famílias (top-down e bottom-up), descida recursiva, LL(1) por
tabela, Pratt, LR e LALR, PEG e packrat, combinadores, Earley e GLR, erros e recuperação, um
comparativo, quem usa o quê, glossário e fontes.

O texto fica numa coluna de leitura com serifa. Ao lado, um painel de vidro traz o índice da
página, os diagramas para mexer e os exercícios ligados ao capítulo.

![Capítulo sobre Pratt](docs/screenshots/pt-BR/chapter.png)

Os 19 diagramas do guia são interativos. Você escolhe ou digita uma entrada e acompanha o
parser token a token: a fila de tokens, a pilha de chamadas, a tabela de decisão e a árvore
sendo montada. Há também a ambiguidade de uma gramática, os conflitos de um LR, a memória de
um packrat e a recuperação depois de um erro.

![Descida recursiva, passo a passo](docs/screenshots/pt-BR/diagram.png)

## Exercícios

Vinte e cinco exercícios em seis módulos (primeiros passos, recursão e estrutura, expressões,
Pratt a fundo, linguagens de verdade e técnicas de produção), do parser de uma sequência simples
até um interpretador de mini-linguagem.

![Exercício](docs/screenshots/pt-BR/exercise.png)

- **Editor nativo** com realce de TypeScript, números de linha e a linha do erro marcada.
- **Testes** que rodam a cada mudança no código (ou com ⌘↩) e mostram o esperado e o obtido,
  incluindo a posição em que o parser rejeitou a entrada.
- **Experimentar:** digite uma entrada qualquer e veja cada regra que o seu parser chamou.
- **Console** com a saída de `console.log`, separada por teste.
- **Dicas** que aparecem uma de cada vez, e a **solução**, que o app confirma antes de mostrar.
- O painel ao lado traz o enunciado, a gramática em diagrama de sintaxe ou EBNF e o que o
  `parse` deve devolver.

O código, os testes passados e as dicas vistas ficam salvos, cada idioma com o seu, e o
progresso aparece na barra lateral e nas Boas-vindas.

## Gramática e bancada

O `calc.gram` é a gramática de uma calculadora, em EBNF, e dá para editá-la. O app analisa a
gramática enquanto você digita: aponta recursão à esquerda, nomes sem regra e regras que nunca
são alcançadas, e desenha um diagrama de sintaxe para cada regra.

![Gramática](docs/screenshots/pt-BR/grammar.png)

Na bancada, a mesma expressão passa por descida recursiva, Pratt ou LR(1). A régua volta no
tempo, token a token ou redução a redução, e a árvore é remontada só até o passo escolhido. A
receita troca a técnica, a associatividade de `^` e o lookahead, e mostra que o caminho muda
mas a árvore final é a mesma.

![Bancada de parsing](docs/screenshots/pt-BR/bench.png)

## Biblioteca do Scanner

A referência dos objetos que todos os exercícios usam: como cada construção do EBNF vira
código, os métodos de `Scanner` e `TokenStream`, qual escolher em cada caso, os erros mais
comuns e um laboratório para aplicar os métodos num texto e ver o cursor andar.

![Biblioteca do Scanner](docs/screenshots/pt-BR/library.png)

## Atalhos

| Atalho | Ação |
|---|---|
| ⌘↩ | Rodar os testes do exercício |
| ⌘[ e ⌘] | Voltar e avançar entre as telas |
| ⌘1 a ⌘4 | Boas-vindas, Gramática, Bancada de parsing e Biblioteca do Scanner |
| ⌥⌘0 | Mostrar ou esconder o painel de leitura |

## Rodar

Precisa do macOS 26 e do Xcode 26 (ou das ferramentas de linha de comando com o Swift 6.2).

```bash
git clone https://github.com/spider8/parsers.git
```

```bash
cd parsers && ./build.sh run
```

Compila em release, monta `build/Parsers.app` e abre. Para abrir direto numa tela:

```bash
./build.sh run -route chapter:pratt
```

Rotas: `welcome`, `chapter:<id>` (ids em `Sources/Parsers/Catalog.swift`), `exercise:<id>`,
`grammar`, `bench`, `library`. Sem `-route`, o app reabre na última tela.

Quatro argumentos ajudam a conferir uma tela: `-lang pt` ou `-lang en` escolhe o idioma,
`-anchor <id>` rola o capítulo ou a biblioteca até uma seção ou um diagrama, `-appearance`
(`light`, `dark`, `light-hc` ou `dark-hc`) troca a aparência só daquela execução, e
`-window 1440x900` abre a janela num tamanho (`100x100` dá o menor que ela aceita). Sem
`-appearance`, o app segue a aparência do sistema.

```bash
./build.sh run -route chapter:lr -anchor demo-lr -appearance light
```

## Testar

```bash
swift test
```

Os testes ficam em `Tests/ParsersCoreTests` e cobrem a lógica nos dois idiomas: os 25 exercícios
contra as soluções de referência no JavaScriptCore, 50 respostas erradas plausíveis por idioma que
o corretor tem de recusar, o guia, a ponte com o motor JS do guia, a bancada, a análise de
gramática e a biblioteca. Outros testes conferem que o guia, os exercícios e a biblioteca têm a
mesma forma nos dois idiomas (mesmos capítulos, exercícios, ids e testes), que não sobrou português
no conteúdo em inglês nem inglês no conteúdo em português, e que as mensagens do corretor e dos
diagramas saem no idioma escolhido.

## Como está organizado

| Pasta | O que tem |
|---|---|
| `Sources/ParsersCore` | Lógica sem interface: EBNF e diagramas de sintaxe, execução dos exercícios no JavaScriptCore, o motor do guia (`GuideEngine` e as extensões `GuideEngine+…`), `Workbench` (as três técnicas da bancada), `GrammarAnalysis`, `TreeLayout`, `ScannerLibrary`, `AppLanguage` |
| `Sources/Parsers` | O app: navegação, barra lateral, exercícios, capítulos, Gramática, Bancada, Biblioteca, Boas-vindas |
| `Sources/Parsers/Demos` | Um arquivo por diagrama interativo do guia; `DemoKit.swift` tem as peças comuns |
| `Resources/pt`, `Resources/en` | `exercises.json`, `guide.json`, `library.json`, `scanner.ts` e `scanner.d.ts` de cada idioma |
| `Resources/js` | O JavaScript que roda no app, o mesmo nos dois idiomas, que recebe o idioma ao iniciar |
| `tools` | Extratores, os artefatos de origem em `tools/sources` e os patches bilíngues em `tools/bilingual` |
| `docs/screenshots` | As imagens do README em inglês; as deste ficam em `docs/screenshots/pt-BR` |

O progresso fica em `~/Library/Application Support/Parsers/`, um arquivo por idioma:
`progresso.json` para o português e `progress-en.json` para o inglês. Cada um guarda código e
testes de cada exercício, capítulos lidos, o `calc.gram` editado e as telas recentes. Para começar
de novo, **Zerar o progresso…** apaga o progresso do idioma atual depois de confirmar: está no
botão **…** ao lado da barra de progresso, na barra lateral, e no menu **Parsers**.

## De onde vem o conteúdo

O conteúdo em português não é escrito à mão no app. Ele é extraído de duas páginas HTML que
vieram antes do app, o Guia de Parsers e o Playground de descida recursiva, guardadas em
`tools/sources`:

```bash
node tools/extract-playground.mjs
```

```bash
node tools/extract-guide.mjs
```

O primeiro gera `Resources/pt/exercises.json`, `library.json`, `scanner.ts`, `scanner.d.ts` e o
runtime em `Resources/js`. O segundo gera `Resources/pt/guide.json` e `js/guide-engine.js`. O
JavaScript extraído passa pelos patches de `tools/bilingual`, que acrescentam as mensagens em
inglês; se mudar um desses arquivos à mão, `node tools/write-js.mjs --diff runtime.js` refaz o
patch. Os extratores só usam o Node, sem dependências, e rodados de novo sobre os mesmos arquivos
dão o mesmo resultado.

O conteúdo em `Resources/en` é uma tradução mantida à mão: uma mudança no conteúdo em português
precisa ser levada também para o inglês, e `swift test` acusa quando os dois deixam de ter a
mesma forma.

Os quadros do protótipo de design (Boas-vindas, Pratt e Bancada) estão em
`tools/sources/design`. `tools/demo-brief.md` descreve como portar um diagrama do guia para
SwiftUI.

## Créditos

O TypeScript dos exercícios é convertido para JavaScript pelo
[Sucrase](https://github.com/alangpierce/sucrase), distribuído sob a licença MIT.

## Licença

[MIT](LICENSE). O Sucrase, em `Resources/js/sucrase.js` e `tools/sources/sucrase.js`, mantém a
licença MIT dos seus autores.
