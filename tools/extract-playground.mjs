// Extrai do artefato "Playground de descida recursiva" os exercícios e o runtime JS
// que o app roda no JavaScriptCore.
//   node tools/extract-playground.mjs
// Lê tools/sources/playground-descida-recursiva.html e grava o conteúdo em Resources/pt/ e o
// runtime em Resources/js/. Os arquivos de Resources/en/ são a tradução, mantida à mão.
import { readFileSync, writeFileSync, mkdirSync, copyFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import { writeJs } from './write-js.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const source = readFileSync(join(root, 'tools/sources/playground-descida-recursiva.html'), 'utf8');

// O original é um playground web, com editor que confere tipos e sugere métodos. O editor do
// app não faz nenhum dos dois, e a biblioteca fica numa tela própria.
const WEB_WORDING = [
  [' Se uma função devolver o tipo errado, o editor sublinha.', ' Os tipos são só documentação: o app os remove antes de rodar e não confere se batem.'],
  ['O botão <b>Biblioteca</b>, acima do editor, abre o código-fonte inteiro, e a aba <b>Guia da biblioteca</b>, aqui em cima, explica método por método. Ao digitar <code>s.</code> no editor, ele sugere os métodos com a explicação de cada um.',
    'A tela <b>Biblioteca do Scanner</b>, na seção Referência da barra lateral, explica método por método e mostra o código-fonte inteiro.'],
  ['detector do playground', 'detector do app'],
  ['O playground oferece', 'A biblioteca oferece'],
  ['<code>JSON.parse</code> do seu navegador', '<code>JSON.parse</code> do JavaScriptCore, o motor que roda o seu código'],
  ['O serviço de linguagem do TypeScript, que roda dentro do editor deste playground, analisa',
    'O serviço de linguagem do TypeScript, que roda dentro de editores como o VS Code, analisa'],
];
const html = WEB_WORDING.reduce((text, [web, native]) => {
  if (!text.includes(web)) throw new Error(`trecho não encontrado no original: ${web}`);
  return text.replace(web, native);
}, source);

function script(id) {
  const re = new RegExp(`<script[^>]*id="${id}"[^>]*>([\\s\\S]*?)</script>`);
  const m = re.exec(html);
  if (!m) throw new Error(`script #${id} não encontrado`);
  return m[1];
}

const out = join(root, 'Resources');
mkdirSync(join(out, 'js'), { recursive: true });
mkdirSync(join(out, 'pt'), { recursive: true });

for (const [id, file] of [
  ['src-runtime', 'runtime.js'],
  ['src-scanner', 'scanner.js'],
  ['src-harness', 'harness.js'],
  ['src-shared', 'shared.js'],
]) {
  writeJs(file, script(id).replace(/^\n/, ''));
}
// A biblioteca em TypeScript só é lida na tela Biblioteca; os comentários são traduzidos.
for (const [id, file] of [['src-scanner-ts', 'scanner.ts'], ['src-dts', 'scanner.d.ts']]) {
  writeFileSync(join(out, 'pt', file), script(id).replace(/^\n/, ''));
}
copyFileSync(join(root, 'tools/sources/sucrase.js'), join(out, 'js/sucrase.js'));

const ctx = { module: { exports: {} } };
vm.createContext(ctx);
vm.runInContext(script('src-exercises'), ctx);
vm.runInContext(script('src-shared'), ctx);
const { EXERCISES, MODULES, REF } = ctx.module.exports;
// O esperado já formatado pelo mesmo __fmt que formata o obtido: assim os dois saem com a
// mesma ordem de chaves e as mesmas quebras de linha.
const fmt = (v, pretty) => vm.runInContext('__fmt', ctx)(v, pretty);

// `marks` é uma função no artefato. Todas as que existem só leem um campo de números
// do resultado; guardamos o nome do campo.
const exercises = EXERCISES.map((ex) => {
  const copy = { ...ex };
  copy.tests = ex.tests.map((t) => ('out' in t ? { ...t, outShort: fmt(t.out, false), outPretty: fmt(t.out, true) } : t));
  if (typeof ex.marks === 'function') {
    const field = /v\.(\w+)/.exec(ex.marks.toString());
    if (!field) throw new Error(`marks de ${ex.id} não segue o formato v.campo`);
    copy.marksField = field[1];
    delete copy.marks;
  }
  for (const [k, v] of Object.entries(copy)) {
    if (typeof v === 'function') throw new Error(`${ex.id}.${k} é função e não vira JSON`);
  }
  return copy;
});

const json = JSON.stringify({ modules: MODULES, reference: REF, exercises }, null, 1);
// Confere que nada se perdeu na ida e volta (NaN, Infinity e undefined somem no JSON).
const back = JSON.parse(json);
for (const [i, ex] of exercises.entries()) {
  if (JSON.stringify(ex.tests.map((t) => t.out)) !== JSON.stringify(back.exercises[i].tests.map((t) => t.out))) {
    throw new Error(`testes de ${ex.id} mudam no JSON`);
  }
}
writeFileSync(join(out, 'pt/exercises.json'), json);

// As tabelas da aba Guia do artefato (a Biblioteca do Scanner no app) ficam no script
// principal, entre PICK e codeBlock; rodam sozinhas porque são só dados.
const guideStart = html.indexOf('const PICK = [');
const guideEnd = html.indexOf('const codeBlock', guideStart);
if (guideStart < 0 || guideEnd < 0) throw new Error('tabelas do guia da biblioteca não encontradas');
const lib = {};
vm.createContext(lib);
vm.runInContext(html.slice(guideStart, guideEnd) + '\n;this.out = { PICK, MISTAKES, SC, TSMAP };', lib);
const { PICK, MISTAKES, SC, TSMAP } = lib.out;
const library = {
  pick: PICK.map(([grammar, situation, code]) => ({ grammar, situation, code })),
  mistakes: MISTAKES.map(([title, code, why, fix]) => ({ title, code, why, fix })),
  methods: SC.map(([key, signature, kind, what, returns, use, example, care]) => ({ key, signature, kind, what, returns, use, example, care })),
  tokenStream: TSMAP.map(([scanner, scannerReturns, tokenStream, difference]) => ({ scanner, scannerReturns, tokenStream, difference })),
};
writeFileSync(join(out, 'pt/library.json'), JSON.stringify(library, null, 1));

const tests = exercises.reduce((n, ex) => n + ex.tests.length, 0);
console.log(`${exercises.length} exercícios, ${tests} testes, ${MODULES.length} módulos; biblioteca: ${SC.length} métodos, ${MISTAKES.length} erros comuns`);
