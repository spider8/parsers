<p align="center"><img src="docs/icon.png" width="160" alt="Ícone do Parsers: uma árvore sintática de 1 + 2 * 3"></p>

<h1 align="center">Parsers</h1>

<p align="center"><em>do texto à árvore</em></p>

<p align="center">
Um app nativo para macOS para aprender como um parser funciona: um guia com diagramas que andam<br>
passo a passo, 19 exercícios em que você escreve o parser e os testes dizem na hora se ele aceita<br>
o que deve, e uma bancada que monta a mesma árvore com três técnicas diferentes.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript no JavaScriptCore">
</p>

![Boas-vindas](docs/screenshots/boas-vindas.png)

Feito em SwiftUI com o visual Liquid Glass do macOS 26, Swift 6 com concorrência estrita. O
código dos exercícios é TypeScript e roda no próprio app, no JavaScriptCore, sem servidor nem
Node.

## O guia

Quinze capítulos, dos fundamentos às técnicas que os compiladores de verdade usam: o que um
parser faz, gramáticas, as duas famílias (top-down e bottom-up), descida recursiva, LL(1) por
tabela, Pratt, LR e LALR, PEG e packrat, combinadores, Earley e GLR, erros e recuperação, um
comparativo, quem usa o quê, glossário e fontes.

O texto fica numa coluna de leitura com serifa. Ao lado, um painel de vidro traz o índice da
página, os diagramas para mexer e os exercícios ligados ao capítulo.

![Capítulo sobre Pratt](docs/screenshots/capitulo.png)

Os 19 diagramas do guia são interativos. Você escolhe ou digita uma entrada e acompanha o
parser token a token: a fila de tokens, a pilha de chamadas, a tabela de decisão e a árvore
sendo montada. Há também a ambiguidade de uma gramática, os conflitos de um LR, a memória de
um packrat e a recuperação depois de um erro.

![Descida recursiva, passo a passo](docs/screenshots/diagrama.png)

## Exercícios

Dezenove exercícios em cinco módulos (primeiros passos, recursão e estrutura, expressões,
linguagens de verdade e técnicas de produção), do parser de uma sequência simples até um
interpretador de mini-linguagem.

![Exercício](docs/screenshots/exercicio.png)

- **Editor nativo** com realce de TypeScript, números de linha e a linha do erro marcada.
- **Testes** que rodam a cada mudança no código (ou com ⌘↩) e mostram o esperado e o obtido,
  incluindo a posição em que o parser rejeitou a entrada.
- **Experimentar:** digite uma entrada qualquer e veja cada regra que o seu parser chamou.
- **Console** com a saída de `console.log`, separada por teste.
- **Dicas** que aparecem uma de cada vez, e a **solução**, que o app confirma antes de mostrar.
- O painel ao lado traz o enunciado, a gramática em diagrama de sintaxe ou EBNF e o que o
  `parse` deve devolver.

O código, os testes passados e as dicas vistas ficam salvos, e o progresso aparece na barra
lateral e nas Boas-vindas.

## Gramática e bancada

O `calc.gram` é a gramática de uma calculadora, em EBNF, e dá para editá-la. O app analisa a
gramática enquanto você digita: aponta recursão à esquerda, nomes sem regra e regras que nunca
são alcançadas, e desenha um diagrama de sintaxe para cada regra.

![Gramática](docs/screenshots/gramatica.png)

Na bancada, a mesma expressão passa por descida recursiva, Pratt ou LR(1). A régua volta no
tempo, token a token ou redução a redução, e a árvore é remontada só até o passo escolhido. A
receita troca a técnica, a associatividade de `^` e o lookahead, e mostra que o caminho muda
mas a árvore final é a mesma.

![Bancada de parsing](docs/screenshots/bancada.png)

## Biblioteca do Scanner

A referência dos objetos que todos os exercícios usam: como cada construção do EBNF vira
código, os métodos de `Scanner` e `TokenStream`, qual escolher em cada caso, os erros mais
comuns e um laboratório para aplicar os métodos num texto e ver o cursor andar.

![Biblioteca do Scanner](docs/screenshots/biblioteca.png)

## Atalhos

| Atalho | Ação |
|---|---|
| ⌘↩ | Rodar os testes do exercício |
| ⌘[ e ⌘] | Voltar e avançar entre as telas |
| ⌥⌘0 | Mostrar ou esconder o painel de leitura |

## Rodar

Precisa do macOS 26 e do Xcode 26 (ou das ferramentas de linha de comando com o Swift 6.2).

```bash
./build.sh run
```

Compila em release, monta `build/Parsers.app` e abre. Para abrir direto numa tela:

```bash
./build.sh run -route chapter:pratt
```

Rotas: `welcome`, `chapter:<id>` (ids em `Sources/Parsers/Catalog.swift`), `exercise:<id>`,
`grammar`, `bench`, `library`. Sem `-route`, o app reabre na última tela.

Três argumentos ajudam a conferir uma tela: `-anchor <id>` rola o capítulo ou a biblioteca até
uma seção ou um diagrama, `-appearance` (`light`, `dark`, `light-hc` ou `dark-hc`) troca a
aparência só daquela execução, e `-window 1440x900` abre a janela num tamanho (`100x100` dá o
menor que ela aceita). Sem `-appearance`, o app segue a aparência do sistema.

```bash
./build.sh run -route chapter:lr -anchor demo-lr -appearance light
```

## Testar

```bash
swift test
```

Os testes ficam em `Tests/ParsersCoreTests` e cobrem a lógica: os 19 exercícios contra as
soluções de referência no JavaScriptCore, 38 respostas erradas plausíveis que o corretor tem de
recusar, o guia extraído, a ponte com o motor JS do guia, a
bancada, a análise de gramática e a biblioteca.

## Como está organizado

| Pasta | O que tem |
|---|---|
| `Sources/ParsersCore` | Lógica sem interface: EBNF e diagramas de sintaxe, execução dos exercícios no JavaScriptCore, o motor do guia (`GuideEngine` e as extensões `GuideEngine+…`), `Workbench` (as três técnicas da bancada), `GrammarAnalysis`, `TreeLayout`, `ScannerLibrary` |
| `Sources/Parsers` | O app: navegação, barra lateral, exercícios, capítulos, Gramática, Bancada, Biblioteca, Boas-vindas |
| `Sources/Parsers/Demos` | Um arquivo por diagrama interativo do guia; `DemoKit.swift` tem as peças comuns |
| `Resources` | `exercises.json`, `guide.json`, `library.json` e o JavaScript que roda no app (`js/`) |
| `tools` | Extratores e os artefatos de origem em `tools/sources` |
| `docs/screenshots` | As imagens deste README |

O progresso fica em `~/Library/Application Support/Parsers/progresso.json`: código e
testes de cada exercício, capítulos lidos, o `calc.gram` editado e as telas recentes. Para começar de novo, **Zerar o progresso…** apaga tudo depois de confirmar: está no botão **…** ao lado da
barra de progresso, na barra lateral, e no menu **Parsers**.

## De onde vem o conteúdo

O conteúdo não é escrito à mão no app. Ele é extraído de duas páginas HTML que vieram antes do
app, o Guia de Parsers e o Playground de descida recursiva, guardadas em `tools/sources`:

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

## Créditos

O TypeScript dos exercícios é convertido para JavaScript pelo
[Sucrase](https://github.com/alangpierce/sucrase), distribuído sob a licença MIT.

## Licença

[MIT](LICENSE). O Sucrase, em `Resources/js/sucrase.js` e `tools/sources/sucrase.js`, mantém a
licença MIT dos seus autores.
