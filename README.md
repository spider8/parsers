<p align="center"><img src="docs/icon.png" width="160" alt="Parsers icon: a syntax tree of 1 + 2 * 3"></p>

<h1 align="center">Parsers</h1>

<p align="center"><em>from text to tree</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A native macOS app for learning how parsers work: a guide whose diagrams step through a parse,<br>
25 exercises where you write the parser and tests tell you right away whether it accepts what it should,<br>
and a workbench that builds the same tree with three different techniques.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/TypeScript-JavaScriptCore-3178C6?logo=typescript&logoColor=white" alt="TypeScript on JavaScriptCore">
</p>

![Welcome](docs/screenshots/welcome.png)

Built in SwiftUI with the Liquid Glass look of macOS 26, in Swift 6 with strict concurrency.
Exercise code is TypeScript and runs inside the app on JavaScriptCore, with no server and no
Node.

## Languages

The whole app exists in English and in Brazilian Portuguese: interface, guide, exercises, tests,
hints, grader error messages, and the library. On first launch it follows the first language in
your macOS preferred languages (Portuguese from any region gives Portuguese; anything else gives
English). To switch, use the **Language** menu (**Idioma** when the app is in Portuguese) or the
picker on the Welcome screen: the switch is immediate and remembered. `-lang en` or `-lang pt`
forces a language for a single run. System menus (File, Edit, Window, Help) follow the macOS
language.

## The guide

Fifteen chapters, from the fundamentals to the techniques real compilers use: what a parser does,
grammars, the two families (top-down and bottom-up), recursive descent, table-driven LL(1), Pratt,
LR and LALR, PEG and packrat, combinators, Earley and GLR, errors and recovery, a comparison, who
uses what, a glossary, and references.

The text sits in a serif reading column. Beside it, a glass panel holds the page outline, the
interactive diagrams, and the exercises linked to the chapter.

![Chapter on Pratt parsing](docs/screenshots/chapter.png)

All 19 diagrams in the guide are interactive. Pick or type an input and follow the parser token by
token: the token queue, the call stack, the decision table, and the tree as it is built. There are
also a grammar's ambiguity, an LR parser's conflicts, a packrat parser's memo table, and recovery
after an error.

![Recursive descent, step by step](docs/screenshots/diagram.png)

## Exercises

Twenty-five exercises in six modules (first steps, recursion and structure, expressions, Pratt
in depth, real languages, and production techniques), from parsing a simple sequence up to an
interpreter for a mini-language.

![Exercise](docs/screenshots/exercise.png)

- **Native editor** with TypeScript highlighting, line numbers, and the error line marked.
- **Tests** that run on every edit (or with ⌘↩) and show expected and actual output, including the
  position where the parser rejected the input.
- **Try it:** type any input and see every rule your parser called.
- **Console** with `console.log` output, grouped by test.
- **Hints** revealed one at a time, and the **solution**, which the app confirms before showing.
- The panel beside the editor holds the prompt, the grammar as a syntax diagram or EBNF, and what
  `parse` should return.

Your code, passed tests, and revealed hints are saved, separately for each language, and progress
shows in the sidebar and on the Welcome screen.

## Grammar and bench

`calc.gram` is a calculator grammar in EBNF, and you can edit it. The app analyzes the grammar as
you type, pointing out left recursion, names without a rule, and rules that can never be reached,
and draws a syntax diagram for every rule.

![Grammar](docs/screenshots/grammar.png)

On the bench, the same expression goes through recursive descent, Pratt, or LR(1). The slider
moves back in time, token by token or reduction by reduction, and the tree is rebuilt only up to
the chosen step. The recipe switches the technique, the associativity of `^`, and the lookahead,
and shows that the path changes while the final tree stays the same.

![Parsing bench](docs/screenshots/bench.png)

## Scanner library

The reference for the objects every exercise uses: how each EBNF construct becomes code, the
methods of `Scanner` and `TokenStream`, which one to pick in each case, the most common mistakes,
and a lab for applying the methods to a text and watching the cursor move.

![Scanner library](docs/screenshots/library.png)

## Shortcuts

| Shortcut | Action |
|---|---|
| ⌘↩ | Run the exercise tests |
| ⌘[ and ⌘] | Go back and forward between screens |
| ⌘1 to ⌘4 | Welcome, Grammar, Parsing Bench, and Scanner Library |
| ⌥⌘0 | Show or hide the reading panel |

## Running

Requires macOS 26 and Xcode 26 (or the command-line tools with Swift 6.2).

```bash
git clone https://github.com/spider8/parsers.git
```

```bash
cd parsers && ./build.sh run
```

This builds in release mode, assembles `build/Parsers.app`, and opens it. To open straight on a
screen:

```bash
./build.sh run -route chapter:pratt
```

Routes: `welcome`, `chapter:<id>` (ids in `Sources/Parsers/Catalog.swift`), `exercise:<id>`,
`grammar`, `bench`, `library`. Without `-route`, the app reopens on the last screen.

Four arguments help when checking a screen: `-lang en` or `-lang pt` picks the language,
`-anchor <id>` scrolls a chapter or the library to a section or a diagram, `-appearance`
(`light`, `dark`, `light-hc`, or `dark-hc`) overrides the appearance for that run, and
`-window 1440x900` opens the window at a size (`100x100` gives the smallest it accepts). Without
`-appearance`, the app follows the system appearance.

```bash
./build.sh run -route chapter:lr -anchor demo-lr -appearance light
```

## Testing

```bash
swift test
```

The tests live in `Tests/ParsersCoreTests` and cover the logic in both languages: the 25 exercises
against their reference solutions on JavaScriptCore, 50 plausible wrong answers per language that
the grader must refuse, the guide, the bridge to the guide's JS engine, the bench, grammar
analysis, and the library. Other tests check that the guide, the exercises, and the library have
the same shape in both languages (same chapters, exercises, ids, and tests), that no Portuguese is
left in the English content and no English in the Portuguese content, and that grader and diagram
messages come out in the selected language.

## Project layout

| Path | Contents |
|---|---|
| `Sources/ParsersCore` | Logic with no UI: EBNF and syntax diagrams, running exercises on JavaScriptCore, the guide engine (`GuideEngine` and its `GuideEngine+…` extensions), `Workbench` (the bench's three techniques), `GrammarAnalysis`, `TreeLayout`, `ScannerLibrary`, `AppLanguage` |
| `Sources/Parsers` | The app: navigation, sidebar, exercises, chapters, Grammar, Bench, Library, Welcome |
| `Sources/Parsers/Demos` | One file per interactive guide diagram; `DemoKit.swift` holds the shared pieces |
| `Resources/en`, `Resources/pt` | `exercises.json`, `guide.json`, `library.json`, `scanner.ts`, and `scanner.d.ts` for each language |
| `Resources/js` | The JavaScript that runs in the app, shared by both languages, which receives the language at startup |
| `tools` | Extractors, the source artifacts in `tools/sources`, and the bilingual patches in `tools/bilingual` |
| `docs/screenshots` | The images in this README; the Portuguese README's are in `docs/screenshots/pt-BR` |

Progress lives in `~/Library/Application Support/Parsers/`, one file per language:
`progress-en.json` for English and `progresso.json` for Portuguese. Each holds the code and tests
of every exercise, chapters read, the edited `calc.gram`, and recent screens. To start over,
**Reset Progress…** clears the current language's progress after a confirmation: it is in the
**…** button next to the progress bar in the sidebar, and in the **Parsers** menu.

## Where the content comes from

The Portuguese content is not written by hand in the app. It is extracted from two HTML pages that
came before the app, the Parsers Guide and the Recursive Descent Playground, kept in
`tools/sources`:

```bash
node tools/extract-playground.mjs
```

```bash
node tools/extract-guide.mjs
```

The first generates `Resources/pt/exercises.json`, `library.json`, `scanner.ts`, `scanner.d.ts`,
and the runtime in `Resources/js`. The second generates `Resources/pt/guide.json` and
`js/guide-engine.js`. The extracted JavaScript goes through the patches in `tools/bilingual`, which
add the English messages; if you change one of those files by hand,
`node tools/write-js.mjs --diff runtime.js` regenerates its patch. The extractors need only Node,
with no dependencies, and running them again on the same files gives the same result.

The content in `Resources/en` is a translation maintained by hand: a change to the Portuguese
content has to be carried over to English too, and `swift test` fails when the two stop having
the same shape.

The design prototype frames (Welcome, Pratt, and Bench) are in `tools/sources/design`.
`tools/demo-brief.md` describes how to port a guide diagram to SwiftUI.

## Credits

Exercise TypeScript is converted to JavaScript by [Sucrase](https://github.com/alangpierce/sucrase),
distributed under the MIT license.

## License

[MIT](LICENSE). Sucrase, in `Resources/js/sucrase.js` and `tools/sources/sucrase.js`, keeps its
authors' MIT license.
