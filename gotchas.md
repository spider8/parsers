# Gotchas

Coisas que custaram tempo neste projeto e a regra que evita repetir.

## SVG no macOS

- **O CoreSVG (NSImage) ignora `marker-end`.** Texto e tracejado saem certos, as pontas de seta
  somem. Regra: o `extract-guide.mjs` desenha a ponta como um `path` explícito.
- **Classes CSS não chegam ao SVG.** Regra: o extrator resolve as classes `d-*` em atributos
  com as cores do tema escuro. Só figuras estáticas, sem `id`, passam por isso; as que têm
  `id` são diagramas interativos e viram views.

## Visual do macOS

- **O SwiftPM grava a versão mínima do pacote como versão do SDK no executável.** Com
  `.macOS(.v15)`, o binário dizia "sdk 15.0" mesmo compilado com o Xcode novo, e o AppKit rodava
  o app no modo de compatibilidade: sem Liquid Glass, barra lateral colada na borda, seleção
  azul. Regra: o pacote mira macOS 26, e quem duvidar confere com
  `otool -l build/Parsers.app/Contents/MacOS/Parsers | grep -A4 LC_BUILD_VERSION`.
- **Item de barra de ferramentas declarado dentro do `.inspector` fica no canto direito mesmo
  com o painel fechado.** Declarar o mesmo botão também na barra principal duplica o botão.
- **`.inspector` aplicado dentro da coluna de detalhe fica embaixo da barra de ferramentas**, que
  vira uma faixa opaca atravessando a janela. Aplicado ao `NavigationSplitView`, o painel ocupa a
  altura toda e ganha a sua parte da barra, como no app de referência.
- **`.toolbarBackgroundVisibility(.hidden)` desliga o efeito de borda da rolagem.** Ele some com a
  linha sob a barra, mas o texto de qualquer tela que rola passa nítido por baixo do caminho e
  dos botões. Regra: não usar; o painel continua de altura total sem ele.
- **`NSRulerView` vertical ganha uma borda rígida (`NSHardPocketView`) que o macOS 26 estica até
  o topo da janela.** Com a barra transparente, isso vira um fio subindo do editor. Recortar a
  régua não adianta, porque quem desenha é o sistema. Regra: a margem dos números de linha é uma
  view comum ao lado da rolagem (`LineNumberGutter`), e para achar quem desenha um traço
  estranho, `[[NSApp windows].firstObject.contentView.superview _subtreeDescription]` pelo lldb.
- **Cor fixa de fundo em trechos de código não serve no vidro.** `Theme.codeBackground` sobre o
  painel translúcido vira um bloco escuro. Regra: fundos dentro do texto são brancos com
  opacidade, que funcionam nos dois fundos.

- **`frame(minWidth:)` na janela menor que a soma das colunas não encolhe nada.** Com 1100
  declarado e 260 + 560 + 340 de colunas, no mínimo a janela inteira saía centralizada e
  cortada dos dois lados. Declare só a altura; a largura mínima sai das colunas (1160).
- **Diagrama largo dentro da coluna de leitura alarga a página toda**, e o texto corrido passa
  a ser cortado junto. Os de painéis lado a lado rolam de lado abaixo de 680 pt
  (`scrollsSideways(below:)` em `DemoKit.swift`), sempre dentro do mesmo `ScrollView` para não
  perder o passo ao redimensionar. 680 é o que sobra na janela padrão; acima disso nada rola.

- As Boas-vindas não têm painel e pedem 720 pt de detalhe (três cartões e a lista em 660 pt
  fixos); as outras telas, 560. O mínimo do detalhe muda com a rota em `ContentView`.
- "Da fila à árvore" não rola de lado: abaixo de 600 pt o texto das etapas desce para baixo do
  desenho (`AnyLayout`, para a etapa não se perder na troca).
- O cartão azul-escuro da bancada é escuro nas duas aparências de propósito: é a prancheta do
  app, com tinta e fios próprios (`Blue` em `BenchView.swift`), e foi conferido legível no claro.

## Estado salvo

- **`Codable` sintetizado exige todas as chaves, mesmo as que têm valor padrão.** Um campo novo
  em `SavedState` faria o progresso antigo falhar ao decodificar, e o `ProgressStore` começaria
  do zero sem avisar. Regra: `SavedState` tem `init(from:)` com `decodeIfPresent` em tudo, e
  todo campo novo entra lá.

## Swift 6

- **`didSet` que chama método não roda no `init`, mas ler outra propriedade armazenada antes
  de todas estarem prontas não compila.** No `BenchModel`, o valor inicial vem de constantes
  estáticas, não de `self.source`.
- **`@retroactive Identifiable` em `String` só para `.sheet(item:)` vaza para o módulo
  inteiro.** Regra: um tipo pequeno com `id`, privado à tela.

## Conteúdo extraído

- **Os textos vieram de duas páginas web e falavam de navegador, de editor que sublinha tipos e
  de botões que o app não tem.** Regra: `guide.json` e `exercises.json` não se editam à mão; a
  frase é trocada na lista `WEB_WORDING` do extrator (`tools/extract-*.mjs`), que falha se o
  trecho original sumir da fonte.

- Número citado no guia se confere na página citada. "15% a 20% do tempo do V8 em parsing, em
  2017" não estava no post do pré-parser (que é de 2019) e saiu; a correção vai em
  `tools/sources/guia-de-parsers.html` e o JSON é regenerado.

## JSON do guia

- **Número inteiro vem como `2.0` do JavaScript.** Trocar `".0"` por `""` estraga `10.05`.
  Regra: conferir se o `Double` é inteiro antes de formatar.
- **Legenda vazia no `guide.json` é `""`, não `null`.** `DemoView` trata as duas como ausência,
  para o cartão não ganhar uma faixa vazia.

## Atalhos de teclado

- **Atalho sem modificador (setas) num `.keyboardShortcut` rouba as teclas dos campos de
  texto.** Regra: atalhos do app sempre com ⌘.

## Testar no app aberto

- Para abrir numa tela: `./build.sh run -route <rota>`; com `-anchor <id>` o capítulo ou a
  biblioteca rola até uma seção ou um diagrama (`-route chapter:lr -anchor demo-lr`), e
  `-appearance light|dark|light-hc|dark-hc` troca a aparência só daquela execução.
- `-window LxA` abre a janela num tamanho; `-window 100x100` dá o mínimo real. O tamanho fica
  salvo, então termine com `-window 1440x900`.
- **Com a tela bloqueada, `screencapture -l` responde "could not create image from window".** O
  app está aberto e certo; não há foto enquanto a sessão não for desbloqueada.
- **`screencapture -l` da janela às vezes traz um retângulo cinza abaixo dela.** O app não tem
  janela a mais (confira com `CGWindowListCopyWindowInfo`); é a captura. Repita a foto.
- Com o app em segundo plano, `TextField` do SwiftUI nem sempre aceita texto por
  acessibilidade, e o texto pode cair na barra lateral, que navega por letra digitada. O
  `NSTextView` do editor aceita. Para conferir um laboratório, prefira os botões.
- Depois de editar o `calc.gram` num teste, volte com "Restaurar o original": ele fica salvo
  no progresso.
- **O Dock guarda o ícone de um app pelo caminho do bundle.** Um app que já rodou sem ícone
  continua genérico no Dock mesmo depois de ganhar um, porque `rm -rf` e recompilar no mesmo
  lugar não avisa o sistema. Regra: o `build.sh` roda `lsregister -f` no app depois de assinar;
  para um Dock que já guardou o genérico, `killall Dock` e reabrir o app.
- **O painel ficava fechado depois de passar pelas Boas-vindas.** O `isPresented` do
  `.inspector` é `showInspector && !welcome`, e ao entrar nas Boas-vindas o SwiftUI devolve
  `false` pelo `set`, que gravava a preferência. O `set` agora ignora o valor quando a rota é
  as Boas-vindas, lendo `nav.route` na hora: quem recebe o `false` é o binding criado antes da
  troca de tela, e um `let welcome` capturado ainda vale `false`. Só apareceu clicando (na VM);
  as capturas por argumento passavam `-showInspector` e escondiam o defeito.
- **O Experimentar se refaz junto com os testes.** O rastro na tela era do código de antes:
  depois de carregar a solução ou recomeçar, continuava mostrando as chamadas antigas, e o
  clique numa caixa apontava para linhas do código novo. `runTests` agora refaz o rastro com
  a mesma entrada (`traceInput`), sem tocar no que está sendo digitado no campo.
- **Caixa estreita do rastro mostra a inicial da regra.** Uma regra que consome um caractere
  tem 17 pt; o sistema punha "…" no lugar do nome inteiro. `CallBox` corta o nome para o que
  cabe (a inicial, ou o prefixo com reticências a partir de quatro letras).
- **Confira também com "Aumentar contraste" do sistema ligado**, não só com `-appearance
  light-hc`: o azul da seleção escurece e a borda suave de rolagem some. Dois defeitos só
  apareceram assim: o ícone colorido da linha selecionada sumia no azul (agora `RowIcon` fica
  branco com `backgroundProminence == .increased`), e a lista passava por baixo do cabeçalho
  `calc.gram`, com o texto de uma linha sobre o do outro (o cabeçalho agora é `safeAreaBar`
  com borda dura, como o rodapé). Na VM o ajuste só liga pelos Ajustes do Sistema; `defaults
  write com.apple.universalaccess` é recusado.

- **No escuro com "Aumentar contraste"**, o sistema deixa texto e ícone da linha selecionada num
  azul-claro apagado. Todo rótulo de linha da barra lateral leva `whiteWhenSelected()`, e o
  ícone também: ele não herda o estilo do `Label`, nem obedece a `.tint`. Fora da seleção o
  modificador não mexe em nada, para a cor do sistema continuar valendo. Só se vê com o
  sistema da VM no escuro; `-appearance dark` sozinho mostra o mesmo defeito.

- **O extrator jogava fora o `<br>`** e colava as palavras vizinhas: a seta do par de gramáticas
  saía "elimina arecursãoà esquerda". `textOf` agora troca `<br>` por espaço.
- **Comentário de código tem largura.** A caixa de código não rola de lado; um comentário de fim
  de linha com mais de uns 48 caracteres é cortado. Depois de mexer num, abra o capítulo.
- Leitura completa do guia, da biblioteca e dos enunciados em 10 de dezembro de 2026: números do
  benchmark de generalizados, do levantamento de 2021, do GCC 4.1 e do Go 1.6 conferidos nas
  fontes citadas.

- **Conferência passo a passo dos diagramas (10 de dezembro de 2026).** Rastros da descida
  recursiva, LL(1), SLR, derivações, Earley, packrat e do laço do Pratt tirados do motor e
  conferidos à mão; não havia passo errado. O que apareceu estava em volta dos passos:
  - o código de `factor()` mostrado ao lado do diagrama não tinha o ramo de erro que o rastro
    relata. Código mostrado e rastro precisam contar a mesma história;
  - "N caminhos" no Earley aparecia também em previsões repetidas, onde não quer dizer árvores.
    Só o item completo mostra a contagem;
  - os itens de "Para mexer" no painel tinham ícone de toque e não faziam nada. Agora rolam até
    o diagrama. Ícone que sugere ação sem ação é defeito.

- **Captura do README é PNG, não JPEG.** JPEG não tem transparência: os cantos arredondados da
  janela saíam com um fundo branco em volta, que aparece no GitHub em tema escuro. As capturas
  são PNG de 1440 px de largura (`sips -Z 1440` sobre a foto Retina), com 320 a 480 KB cada.
- As capturas saem da VM: `~/polimento/parsers.sh -route <rota> -appearance dark`, depois
  `~/polimento/foto.sh <nome>` (`winid` + `screencapture -o -x -l`), e `vmpal_copy_out` de
  `polimento/fotos`. `git rm` do último arquivo apaga a pasta: recrie antes de gravar.

- **Ação que só existe no menu do app ninguém acha.** "Zerar o progresso…" ficava só em
  Parsers › Zerar o progresso…; agora também está no botão … e no menu de contexto do rodapé
  de progresso da barra lateral, perto do que ela afeta.

- **`DisclosureGroup` só abre pela setinha.** O título não responde ao clique. Nas seções de
  exercícios da barra lateral e no "Ver o rastro" do laboratório de Pratt, o rótulo ocupa a
  largura toda (`frame(maxWidth: .infinity)` + `contentShape`) e alterna o mesmo estado com
  `onTapGesture`. A setinha continua funcionando.

## Dois idiomas (12 de dezembro de 2026)

- **O português é extraído, o inglês é mantido à mão.** Os extratores geram `Resources/pt/*` e
  o JavaScript de `Resources/js`; `Resources/en/*` é tradução. Mudou o conteúdo em português,
  leve a mudança para o inglês: os testes de `BilingualTests` falham se os dois perderem a
  mesma forma (capítulos, blocos, exercícios, ids, quantidade de testes e dicas).
- **O JavaScript bilíngue é um patch sobre o extraído.** Os extratores escrevem `Resources/js`
  por `tools/write-js.mjs`, que aplica `tools/bilingual/<arquivo>.patch` depois. Editou
  `runtime.js` (ou outro) à mão, rode `node tools/write-js.mjs --diff runtime.js` para refazer
  o patch; sem isso a próxima extração apaga as mensagens em inglês.
- **Nada tem idioma padrão no código.** Com `language: AppLanguage = .en` nos construtores, o
  `RailroadView` chamava `EBNF.parse` sem idioma e as mensagens de erro da gramática saíam em
  inglês com o app em português, sem nenhum aviso. Todo construtor e toda função que gera texto
  recebe o idioma; o compilador aponta quem esqueceu.
- **A conferência de sobras precisa olhar código e dados de teste.** O teste que lia só o texto
  corrido deixou passar "nome", "soma" e "ola, mundo" nas entradas dos testes em inglês.
  `englishCodeAndTestDataHaveNoPortuguese` olha o JSON inteiro, menos ids e âncoras, que são
  os mesmos nos dois idiomas porque rotas e progresso usam eles.
- **A imagem das Boas-vindas é mais larga que a janela.** Os glifos têm tamanho fixo, então um
  `overlay(alignment: .topTrailing)` nela ou no `ScrollView` põe o controle fora da tela. O
  seletor de idioma fica centrado sob o subtítulo.
- **Rótulo maiúsculo em inglês é mais longo.** "HOW IT’S BUILT" cortava na janela mínima; os
  rótulos da ficha do capítulo agora quebram em duas linhas. Conferir a janela mínima em
  inglês, não só em português.
- **Menus do sistema seguem o macOS.** Arquivo, Editar, Janela e Ajuda vêm do AppKit no idioma
  do sistema; só os menus do app (Navegar, Exercício, Idioma) seguem a escolha do app.
- **O idioma inicial é o primeiro da lista do macOS.** No Mac do Anderson ela começa com
  `en-BR`, então o app abre em inglês e o progresso em português (`progresso.json`) só aparece
  depois de escolher Português no menu Idioma. O progresso em inglês vai para
  `progress-en.json`; nenhum dos dois apaga o outro.
- **Capturas por idioma:** `docs/screenshots/*.png` em inglês, `docs/screenshots/pt-BR/*.png`
  em português. Na VM, `~/polimento/parsers/shoot.sh <en|pt> <nome> -route …` abre com
  `-lang` e grava em `~/polimento/parsers/{en,pt-BR}`; o progresso de demonstração está em
  `~/polimento/parsers/demo/`.

## Pratt a fundo (13 de dezembro de 2026)

- **Tabela larga cortava a primeira e a última linha.** Dentro do `ScrollView` horizontal, a
  tabela era medida pelo tamanho ideal e desenhada a 760 pt; o `Grid` ficava mais alto que o
  espaço e perdia cabeçalho e rodapé. Regra: o `Grid` de `GuideTableView` leva `.fixedSize()`.
- **`.frame(maxWidth:)` não limita nada sob proposta `nil`.** Com o `fixedSize`, a célula de
  três linhas passou a invadir a de baixo. A largura máxima da célula é o `CappedWidth` de
  `ChapterView.swift`, um `Layout` que propõe `min(proposta, 220)` e deixa a altura livre.
- **Legenda de figura estática tem largura.** Com Menlo 11 a partir de x≈476, cabem uns 30
  caracteres antes da borda do desenho. Medir na VM depois de mexer numa.
- **Âncora do inglês é a do português.** O teste de paridade compara as âncoras; ao trocar o
  capítulo inglês, copie as âncoras dos títulos do `pt/guide.json`.
- **Código do capítulo de Pratt roda nos testes.** As sete formas e a implementação completa
  saem do `guide.json` e passam por `JavaScriptCore` em `GuideTests`; mudou um trecho, rode os
  testes antes de abrir o app.
- **`PrattTrace` é o `full.js` em Swift.** A demo "Siga o laço" não roda JavaScript; o
  teste `prattLoopDemoParsesLikeTheChapter` compara as duas versões em 32 entradas, erros
  inclusive. Mexeu numa força ou numa mensagem do capítulo, mexa no `PrattTrace` também.
- **Exercício novo não usa template literal.** O código dos exercícios mora dentro de um
  `` R`…` `` no HTML; uma crase lá dentro fecha a string. Para montar a saída, use o ajudante
  `node(...partes)`.
- **Módulo novo desloca o `mod` de quem vem depois.** Inserir "Pratt a fundo" no índice 3
  exigiu renumerar `mod` no HTML e no `en/exercises.json`, que é mantido à mão.
- **O inicial tem que falhar pelo motivo certo.** O código inicial de um exercício deve
  reprovar por `rejected`, `accepted`, `pos` ou `value`, nunca por exceção ou laço infinito.
  No laço de Pratt, use `if (!bp || bp[0] < minBp) break`.
- **A VM pode estar em uso por outra sessão.** Abra o app com `open -g`, capture com
  `screencapture -l <janela>`, faça cópia de `progresso.json` e `progress-en.json` antes de
  pôr o progresso de demonstração e devolva depois (confira o md5). Não desligue a VM nem
  troque a tela; feche só o Parsers.
