// Extrai do artefato "Guia de Parsers" o texto de cada capítulo em blocos que o app desenha
// de forma nativa.
//   node tools/extract-guide.mjs
// Lê tools/sources/guia-de-parsers.html e grava Resources/pt/guide.json. O Resources/en/guide.json
// é a tradução desse arquivo, mantida à mão: o que mudar aqui muda lá também.
//
// Texto corrido continua como HTML simples (o app já lê esse subconjunto com RichText). Código
// vira segmentos com a classe de realce do original. As figuras estáticas em SVG saem quase
// prontas para o NSImage: classes viram atributos, as setas (marker-end, que o CoreSVG não
// desenha) viram triângulos, e cada cor sai como um nome entre chaves ("{ink}") que o app troca
// pela cor do tema na aparência atual (FigureColor, em ParsersCore/Guide.swift).
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { writeJs } from './write-js.mjs';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const source = readFileSync(join(root, 'tools/sources/guia-de-parsers.html'), 'utf8');

// O original é uma página web; no app não há navegador, página nem rolagem que avance etapas.
const WEB_WORDING = [
  ['Role para acompanhar', 'Avance pelas etapas para acompanhar'],
  ['são calculados no navegador', 'são calculados pelo app'],
  ['gerada no navegador', 'gerada pelo app'],
  ['Números medidos no navegador', 'Números medidos pelo app'],
  ['executadas nesta página', 'executadas no próprio app'],
];
const html = WEB_WORDING.reduce((text, [web, native]) => {
  if (!text.includes(web)) throw new Error(`trecho não encontrado no original: ${web}`);
  return text.replace(web, native);
}, source);

// ---------- árvore HTML mínima ----------

const VOID = new Set(['br', 'img', 'hr', 'input', 'meta', 'link', 'source', 'wbr']);

function parseHTML(src) {
  const rootNode = { tag: '#root', attrs: {}, children: [] };
  const stack = [rootNode];
  const re = /<!--[\s\S]*?-->|<\/([a-zA-Z0-9]+)\s*>|<([a-zA-Z][a-zA-Z0-9-]*)((?:\s+[^\s=>\/]+(?:\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+))?)*)\s*(\/?)>|([^<]+|<)/g;
  let m;
  while ((m = re.exec(src))) {
    const top = stack[stack.length - 1];
    if (m[0].startsWith('<!--')) continue;
    if (m[1]) {
      const tag = m[1].toLowerCase();
      const at = stack.map((n) => n.tag).lastIndexOf(tag);
      if (at > 0) stack.length = at;
    } else if (m[2]) {
      const tag = m[2].toLowerCase();
      const node = { tag, attrs: parseAttrs(m[3]), children: [] };
      top.children.push(node);
      if (!m[4] && !VOID.has(tag)) stack.push(node);
    } else {
      top.children.push({ tag: '#text', text: m[5] });
    }
  }
  return rootNode;
}

function parseAttrs(s) {
  const attrs = {};
  const re = /([^\s=]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+)))?/g;
  let m;
  while ((m = re.exec(s))) attrs[m[1]] = m[2] ?? m[3] ?? m[4] ?? '';
  return attrs;
}

const classes = (n) => (n.attrs?.class || '').split(/\s+/).filter(Boolean);
const hasClass = (n, c) => classes(n).includes(c);
const elements = (n) => n.children.filter((c) => c.tag !== '#text');

function find(n, pred) {
  for (const c of n.children || []) {
    if (c.tag === '#text') continue;
    if (pred(c)) return c;
    const r = find(c, pred);
    if (r) return r;
  }
  return null;
}

function findAll(n, pred, out = []) {
  for (const c of n.children || []) {
    if (c.tag === '#text') continue;
    if (pred(c)) out.push(c);
    findAll(c, pred, out);
  }
  return out;
}

function decode(s) {
  return s
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#39;/g, "'")
    .replace(/&nbsp;/g, ' ').replace(/&rarr;/g, '→').replace(/&middot;/g, '·')
    .replace(/&#x([0-9a-f]+);/gi, (_, h) => String.fromCodePoint(parseInt(h, 16)))
    .replace(/&#(\d+);/g, (_, d) => String.fromCodePoint(+d))
    .replace(/&amp;/g, '&');
}

// Um <br> vale um espaço: sem isso "elimina a<br>recursão" saía "elimina arecursão".
const textOf = (n) => {
  if (n.tag === '#text') return decode(n.text);
  if (n.tag === 'br') return ' ';
  return n.children.map(textOf).join('');
};
const clean = (s) => s.replace(/\s+/g, ' ').trim();

function serialize(n) {
  if (n.tag === '#text') return n.text;
  const attrs = Object.entries(n.attrs).map(([k, v]) => ` ${k}="${v}"`).join('');
  if (VOID.has(n.tag)) return `<${n.tag}${attrs}>`;
  return `<${n.tag}${attrs}>${n.children.map(serialize).join('')}</${n.tag}>`;
}

const inner = (n) => n.children.map(serialize).join('');

// ---------- capítulos ----------

const sectionIds = [...html.matchAll(/<section id="([^"]+)"/g)].map((m) => m[1]);

// Âncoras para outros capítulos viram links que o app abre na própria janela.
function prose(htmlText) {
  return htmlText
    .replace(/href="#([^"]+)"/g, (all, id) => (sectionIds.includes(id) ? `href="parsers://chapter/${id}"` : all))
    .replace(/\s+/g, ' ')
    .trim();
}

const slug = (s) =>
  s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

const CODE_KIND = {
  'c-kw': 'keyword', 'c-fn': 'function', 'c-str': 'string', 'c-num': 'number', 'c-com': 'comment',
  'g-nt': 'nonterminal', 'g-meta': 'punctuation', 'g-op': 'terminal', 'g-num': 'number', 'g-punct': 'terminal',
};

function codeSegments(pre) {
  const segs = [];
  const walk = (n, kind) => {
    if (n.tag === '#text') {
      const text = decode(n.text);
      const last = segs[segs.length - 1];
      if (last && last[1] === kind) last[0] += text;
      else segs.push([text, kind]);
      return;
    }
    const k = classes(n).map((c) => CODE_KIND[c]).find(Boolean) ?? kind;
    n.children.forEach((c) => walk(c, k));
  };
  pre.children.forEach((c) => walk(c, null));
  // O primeiro e o último \n do <pre> não aparecem no navegador.
  if (segs.length && segs[0][0].startsWith('\n')) segs[0][0] = segs[0][0].slice(1);
  const last = segs[segs.length - 1];
  if (last) last[0] = last[0].replace(/\n+$/, '');
  return segs.filter((s) => s[0].length);
}

function codeBlock(pre) {
  return { type: 'code', grammar: hasClass(pre, 'grammar'), segments: codeSegments(pre) };
}

function figure(fig, chapter) {
  const title = find(fig, (n) => hasClass(n, 'fig-title'));
  const cap = find(fig, (n) => n.tag === 'figcaption');
  const base = {
    title: title ? clean(textOf(title)) : null,
    caption: cap ? prose(inner(cap)) : null,
  };
  const svg = find(fig, (n) => n.tag === 'svg');
  if (fig.attrs.id || !svg || svg.attrs.id) {
    const id = fig.attrs.id || svg?.attrs.id;
    if (!id) throw new Error(`figura sem id nem svg em ${chapter}`);
    const block = { type: 'demo', id, ...base };
    if (!fig.attrs.id) block.svg = staticSVG(svg);
    return block;
  }
  return { type: 'figure', svg: staticSVG(svg), label: svg.attrs['aria-label'] ?? null, ...base };
}

function table(wrap) {
  const t = find(wrap, (n) => n.tag === 'table');
  const head = findAll(t, (n) => n.tag === 'th' && find(t, (x) => x.tag === 'thead')?.children && isInside(t, 'thead', n))
    .map((th) => prose(inner(th)));
  const rows = findAll(t, (n) => n.tag === 'tr' && !isInside(t, 'thead', n)).map((tr) => ({
    key: tr.attrs['data-k'] ?? null,
    cells: elements(tr).map((cell) => {
      const tone = find(cell, (n) => ['y', 'n', 'm'].some((c) => hasClass(n, c)));
      return {
        html: prose(inner(cell)),
        header: cell.tag === 'th',
        tone: tone ? { y: 'good', n: 'bad', m: 'fair' }[classes(tone).find((c) => 'ynm'.includes(c))] : null,
      };
    }),
  }));
  return { type: 'table', id: t.attrs.id ?? null, head, rows };
}

function isInside(rootNode, tag, target) {
  const container = find(rootNode, (n) => n.tag === tag);
  return !!container && (container === target || !!find(container, (n) => n === target));
}

function chapter(section) {
  const id = section.attrs.id;
  const out = { id, eyebrow: '', title: '', blocks: [] };
  const push = (b) => out.blocks.push(b);
  for (const el of elements(section)) {
    const cls = classes(el);
    if (el.tag === 'p' && cls.includes('eyebrow')) out.eyebrow = clean(textOf(el));
    else if (el.tag === 'h2') out.title = clean(textOf(el));
    else if (el.tag === 'h3' || el.tag === 'h4') {
      const text = clean(textOf(el));
      push({ type: 'heading', level: +el.tag[1], text, anchor: slug(text) });
    } else if (el.tag === 'p' && cls.includes('uses')) {
      const label = find(el, (n) => n.tag === 'b');
      const rest = { ...el, children: el.children.filter((c) => c !== label) };
      push({ type: 'uses', label: label ? clean(textOf(label)) : 'Onde aparece', html: prose(inner(rest)) });
    } else if (el.tag === 'p' && cls.includes('pick-note')) {
      continue;
    } else if (el.tag === 'p' || el.tag === 'footer') {
      push({ type: 'prose', html: prose(`<p>${inner(el)}</p>`), note: el.tag === 'footer' || cls.includes('muted') });
    } else if (el.tag === 'ul' && cls.includes('refs')) {
      push({
        type: 'refs',
        items: elements(el).map((li) => {
          const a = find(li, (n) => n.tag === 'a');
          const small = find(li, (n) => n.tag === 'small');
          return { title: clean(textOf(a)), url: a.attrs.href, note: small ? clean(textOf(small)) : '' };
        }),
      });
    } else if (el.tag === 'ul' || el.tag === 'ol') {
      push({ type: 'prose', html: prose(serialize(el)), note: false });
    } else if (el.tag === 'pre') {
      push(codeBlock(el));
    } else if (el.tag === 'dl') {
      const pairs = elements(el).map((d) => {
        const dt = find(d, (n) => n.tag === 'dt');
        const dd = find(d, (n) => n.tag === 'dd');
        return [clean(textOf(dt)), prose(inner(dd))];
      });
      push(cls.includes('ficha') ? { type: 'facts', items: pairs } : { type: 'glossary', items: pairs });
    } else if (el.tag === 'div' && cls.includes('pc')) {
      const items = (side) => findAll(find(el, (n) => hasClass(n, side)), (n) => n.tag === 'li').map((li) => prose(inner(li)));
      push({ type: 'proscons', pros: items('pro'), cons: items('con') });
    } else if (el.tag === 'div' && cls.includes('gram-duo')) {
      const sides = elements(el).filter((n) => n.tag === 'div').map((d) => ({
        caption: clean(textOf(find(d, (n) => hasClass(n, 'gram-cap')))),
        code: codeBlock(find(d, (n) => n.tag === 'pre')),
      }));
      push({ type: 'grammarPair', before: sides[0], after: sides[1], arrow: clean(textOf(find(el, (n) => hasClass(n, 'to')))) });
    } else if (el.tag === 'div' && cls.includes('map3')) {
      push({
        type: 'columns',
        items: elements(el).map((col) => ({
          title: clean(textOf(find(col, (n) => n.tag === 'h4'))),
          html: prose(inner(find(col, (n) => n.tag === 'p'))),
          links: findAll(col, (n) => n.tag === 'a').map((a) => [clean(textOf(a)), prose(`href="${a.attrs.href}"`).slice(6, -1)]),
        })),
      });
    } else if (el.tag === 'div' && cls.includes('tbl-wrap')) {
      // A tabela logo depois dos chips é a que eles filtram: vai dentro do diagrama.
      const last = out.blocks[out.blocks.length - 1];
      const { type, ...t } = table(el);
      if (last?.type === 'demo' && last.options && !last.table) last.table = t;
      else push({ type, ...t });
    } else if (el.tag === 'div' && cls.includes('chips')) {
      push({
        type: 'demo', id: el.attrs.id, title: null, caption: null,
        options: findAll(el, (n) => n.tag === 'button').map((b) => [b.attrs['data-pick'], clean(textOf(b))]),
      });
    } else if (el.tag === 'div' && cls.includes('scrolly')) {
      const fig = find(el, (n) => n.tag === 'figure');
      const steps = findAll(el, (n) => hasClass(n, 'scrolly-step')).map((s) => prose(inner(s)));
      push({ type: 'demo', id: el.attrs.id, title: clean(textOf(find(fig, (n) => hasClass(n, 'fig-title')))), caption: null, steps });
    } else if (el.tag === 'figure') {
      push(figure(el, id));
    } else {
      throw new Error(`não sei extrair <${el.tag} class="${cls.join(' ')}"> em ${id}`);
    }
  }
  return out;
}

// ---------- SVG estático ----------

// Os nomes de cor que o app conhece. accentFill, errFill e ntEdge são as misturas que o CSS do
// guia fazia com color-mix sobre a superfície.
const C = Object.fromEntries(
  ['surface', 'ink', 'ink2', 'muted', 'rule', 'ruleStrong', 'accent', 'accentInk', 'accentFill', 'err', 'errFill', 'nt', 'ntEdge']
    .map((name) => [name, `{${name}}`]),
);

const MONO = { 'font-family': 'Menlo' };
const STYLE = {
  'd-box': { fill: C.surface, stroke: C.ruleStrong, 'stroke-width': 1.4 },
  'd-box-hot': { fill: C.accentFill, stroke: C.accent, 'stroke-width': 1.8 },
  'd-box-err': { fill: C.errFill, stroke: C.err, 'stroke-width': 1.4 },
  'd-txt': { ...MONO, 'font-size': 13, 'font-weight': 500, fill: C.ink },
  'd-txt-b': { ...MONO, 'font-size': 13, 'font-weight': 700, fill: C.ink },
  'd-small': { ...MONO, 'font-size': 11, fill: C.muted },
  'd-small-ink': { ...MONO, 'font-size': 11, 'font-weight': 500, fill: C.ink2 },
  'd-err': { ...MONO, 'font-size': 11, 'font-weight': 500, fill: C.err },
  'd-acc': { ...MONO, 'font-size': 11, 'font-weight': 600, fill: C.accent },
  'd-line': { stroke: C.ink2, 'stroke-width': 1.4, fill: 'none' },
  'd-line-soft': { stroke: C.ruleStrong, 'stroke-width': 1.2, fill: 'none' },
  'd-line-acc': { stroke: C.accent, 'stroke-width': 1.8, fill: 'none' },
  'd-line-err': { stroke: C.err, 'stroke-width': 1.4, fill: 'none' },
  'd-dash': { 'stroke-dasharray': '5 4' },
  'd-arrow': { fill: C.ink2 },
  'd-arrow-acc': { fill: C.accent },
  'd-set': { fill: C.nt, 'fill-opacity': 0.07, stroke: C.ntEdge, 'stroke-width': 1.2 },
  'd-set-ll': { fill: C.accent, 'fill-opacity': 0.16, stroke: C.accent, 'stroke-width': 1.6, 'stroke-dasharray': '6 4' },
  'd-dot': { fill: C.surface, stroke: C.ink2, 'stroke-width': 1.6 },
  'd-dot-acc': { fill: C.accent, stroke: C.accent },
  'd-axis': { stroke: C.ink2, 'stroke-width': 1.4 },
};
const VARS = { '--accent-ink': C.accentInk, '--err': C.err, '--accent': C.accent, '--ink': C.ink, '--ink-2': C.ink2, '--muted': C.muted, '--nt': C.nt, '--rule': C.rule, '--rule-strong': C.ruleStrong, '--surface': C.surface };
const resolveVars = (v) => String(v).replace(/var\((--[a-z0-9-]+)\)/g, (_, name) => VARS[name] ?? (() => { throw new Error(`variável ${name}`); })());

function staticSVG(svg) {
  const markers = {};
  for (const mk of findAll(svg, (n) => n.tag === 'marker')) {
    const path = find(mk, (n) => n.tag === 'path');
    const fill = path.attrs.fill ? resolveVars(path.attrs.fill) : STYLE[classes(path)[0]]?.fill;
    markers[mk.attrs.id] = fill;
  }

  const styled = (n, inherited) => {
    if (n.tag === '#text') return n;
    const attrs = {};
    for (const c of classes(n)) {
      if (STYLE[c]) Object.assign(attrs, STYLE[c]);
      else if (!['svg-wide', 'w520', 'w900', 'is-sel'].includes(c)) throw new Error(`classe de SVG sem estilo: ${c}`);
    }
    for (const [k, v] of Object.entries(n.attrs)) {
      if (['class', 'role', 'aria-label', 'pointer-events', 'data-cls', 'id'].includes(k)) continue;
      if (k === 'style') {
        for (const decl of v.split(';').filter((d) => d.trim())) {
          const [prop, val] = decl.split(':').map((x) => x.trim());
          attrs[prop] = resolveVars(val).replace(/px$/, '');
        }
      } else attrs[k] = resolveVars(v);
    }
    const node = { tag: n.tag, attrs, children: [] };
    const style = { ...inherited, ...attrs };
    for (const c of n.children) {
      if (c.tag === 'defs') continue;
      node.children.push(styled(c, style));
      if (c.tag !== '#text' && c.attrs['marker-end']) node.children.push(arrowhead(c, style, markers));
    }
    delete node.attrs['marker-end'];
    return node;
  };

  const out = styled(svg, {});
  const [, , w, h] = svg.attrs.viewBox.split(/\s+/).map(Number);
  out.attrs = { xmlns: 'http://www.w3.org/2000/svg', viewBox: svg.attrs.viewBox, width: w, height: h, ...out.attrs };
  return serialize(out).replace(/>\s+</g, '><');
}

// O fim de uma linha ou de um caminho reto (M, L, H, V e as minúsculas) e a direção da
// última perna: é onde o marker-end desenharia a ponta.
function ending(n) {
  if (n.tag === 'line') {
    const [x1, y1, x2, y2] = ['x1', 'y1', 'x2', 'y2'].map((k) => +n.attrs[k]);
    return { x: x2, y: y2, angle: Math.atan2(y2 - y1, x2 - x1) };
  }
  if (n.tag === 'path') {
    const tokens = n.attrs.d.match(/[MLHVmlhv]|-?\d*\.?\d+/g);
    let x = 0, y = 0, px = 0, py = 0, cmd = 'M', i = 0;
    while (i < tokens.length) {
      if (/[A-Za-z]/.test(tokens[i])) cmd = tokens[i++];
      const num = () => +tokens[i++];
      px = x; py = y;
      switch (cmd) {
        case 'M': case 'L': x = num(); y = num(); break;
        case 'm': case 'l': x += num(); y += num(); break;
        case 'H': x = num(); break;
        case 'h': x += num(); break;
        case 'V': y = num(); break;
        case 'v': y += num(); break;
      }
    }
    return { x, y, angle: Math.atan2(y - py, x - px) };
  }
  throw new Error(`marker-end em <${n.tag}>`);
}

function arrowhead(n, style, markers) {
  const id = /url\(#([^)]+)\)/.exec(n.attrs['marker-end'])[1];
  const { x, y, angle } = ending(n);
  // markerWidth 7 num viewBox de 10, em unidades de stroke-width; a ponta (refX 9, refY 5).
  const s = 0.7 * Number(style['stroke-width'] ?? 1);
  const cos = Math.cos(angle), sin = Math.sin(angle);
  const pt = ([px, py]) => {
    const dx = (px - 9) * s, dy = (py - 5) * s;
    return `${(x + dx * cos - dy * sin).toFixed(2)} ${(y + dx * sin + dy * cos).toFixed(2)}`;
  };
  return { tag: 'path', attrs: { d: `M${pt([0, 0])}L${pt([10, 5])}L${pt([0, 10])}Z`, fill: markers[id] }, children: [] };
}

// ---------- saída ----------

const doc = parseHTML(html);
const chapters = findAll(doc, (n) => n.tag === 'section' && n.attrs.id).map(chapter);

// Diagramas que vêm do protótipo do app, e não do guia: entram depois do bloco indicado.
const EXTRA_DEMOS = [
  {
    chapter: 'pratt',
    after: (b) => b.type === 'code',
    block: {
      type: 'demo', id: 'pratt-loop', title: 'Siga o laço, um token por vez',
      caption: 'Este parser de ensino usa <code>+</code> com forças 10·11 e <code>*</code> com 20·21. Avance e veja quando o laço continua na mesma chamada e quando desce para uma nova.',
    },
  },
];
for (const extra of EXTRA_DEMOS) {
  const blocks = chapters.find((c) => c.id === extra.chapter).blocks;
  const at = blocks.findIndex(extra.after);
  if (at < 0) throw new Error(`não achei onde pôr ${extra.block.id}`);
  blocks.splice(at + 1, 0, extra.block);
}
const template = find(doc, (n) => n.tag === 'template' && n.attrs.id === 'tpl-rd-code');
const rdCode = Object.fromEntries(findAll(template, (n) => n.tag === 'pre').map((pre) => [pre.attrs['data-fn'], codeSegments(find(pre, (n) => n.tag === 'code'))]));

writeFileSync(join(root, 'Resources/pt/guide.json'), JSON.stringify({ chapters, rdCode }, null, 1));

// O motor dos diagramas (lexer, parsers e rastros) não toca no DOM: roda como está no
// JavaScriptCore.
const engine = /<script>\s*(\/\* Motor do guia[\s\S]*?)<\/script>/.exec(html);
if (!engine) throw new Error('script do motor não encontrado');
writeJs('guide-engine.js', engine[1]);

const kinds = {};
for (const ch of chapters) for (const b of ch.blocks) kinds[b.type] = (kinds[b.type] ?? 0) + 1;
console.log(`${chapters.length} capítulos:`, Object.entries(kinds).map(([k, v]) => `${k} ${v}`).join(', '));
console.log('demos:', chapters.flatMap((c) => c.blocks.filter((b) => b.type === 'demo').map((b) => `${c.id}/${b.id}`)).join(' '));
