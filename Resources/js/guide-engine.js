/* Motor do guia: lexer, parsers e geradores de rastro usados pelos diagramas.
   Sem DOM aqui, para poder ser testado fora do navegador. */
const Engine = (() => {
  'use strict';

  class ParseError extends Error {
    constructor(message, tok) { super(message); this.tok = tok; }
  }

  /* ---------- lexer ---------- */
  const NUM_RE = /\d+(?:\.\d+)?/y;
  const ID_RE = /[A-Za-z_][A-Za-z0-9_]*/y;

  function lex(src) {
    const toks = [];
    const n = src.length;
    let i = 0;
    while (i < n) {
      const c = src[i];
      if (c === ' ' || c === '\t' || c === '\n' || c === '\r') { i++; continue; }
      let type, j = i + 1;
      NUM_RE.lastIndex = i; ID_RE.lastIndex = i;
      let m;
      if ((m = NUM_RE.exec(src))) { type = 'num'; j = i + m[0].length; }
      else if ((m = ID_RE.exec(src))) { type = 'id'; j = i + m[0].length; }
      else if ('+-*/^'.includes(c)) type = 'op';
      else if (c === '(') type = 'lparen';
      else if (c === ')') type = 'rparen';
      else type = 'bad';
      toks.push({ type, text: src.slice(i, j), start: i, end: j });
      i = j;
    }
    toks.push({ type: 'eof', text: '$', start: n, end: n });
    return toks;
  }

  /* nome do terminal que um token representa nas gramáticas dos diagramas */
  const term = (t) => (t.type === 'num' ? 'num' : t.type === 'eof' ? '$' : t.text);
  const show = (t) => (t.type === 'eof' ? 'o fim da entrada' : `"${t.text}"`);
  const leafKind = (t) => ({ num: 'num', id: 'id', op: 'op', lparen: 'punct', rparen: 'punct', bad: 'err', eof: 'eof' }[t.type]);

  /* ---------- Pratt ---------- */
  const DEFAULT_OPS = {
    '+': { lvl: 1, assoc: 'L' }, '-': { lvl: 1, assoc: 'L' },
    '*': { lvl: 2, assoc: 'L' }, '/': { lvl: 2, assoc: 'L' },
    '^': { lvl: 3, assoc: 'R' },
  };
  const PREFIX_BP = 25;
  const bpOf = (table, op) => {
    const e = table[op];
    if (!e) return null;
    return e.assoc === 'L' ? [e.lvl * 10, e.lvl * 10 + 1] : [e.lvl * 10 + 1, e.lvl * 10];
  };

  function pratt(tokens, table = DEFAULT_OPS, log = null) {
    let pos = 0;
    const peek = () => tokens[pos];
    const next = () => tokens[pos++];
    const say = (depth, text) => { if (log) log.push({ depth, text }); };

    function expr(minBp, depth) {
      say(depth, `expr(${minBp})`);
      const t = next();
      let lhs;
      if (t.type === 'num') lhs = { type: 'num', value: parseFloat(t.text), text: t.text };
      else if (t.type === 'id') lhs = { type: 'id', name: t.text };
      else if (t.type === 'lparen') {
        say(depth + 1, 'abre "(": começa de novo com força 0');
        lhs = expr(0, depth + 1);
        if (peek().type !== 'rparen') throw new ParseError(`esperava ")" e encontrei ${show(peek())}`, peek());
        next();
      } else if (t.type === 'op' && t.text === '-') {
        say(depth + 1, `"-" prefixo: o operando é expr(${PREFIX_BP})`);
        lhs = { type: 'neg', arg: expr(PREFIX_BP, depth + 1) };
      } else {
        throw new ParseError(`esperava um número, um nome ou "(" e encontrei ${show(t)}`, t);
      }
      if (lhs.type === 'num' || lhs.type === 'id') say(depth + 1, `operando ${lhs.text || lhs.name}`);

      for (;;) {
        const op = peek();
        if (op.type !== 'op') break;
        const bp = bpOf(table, op.text);
        if (!bp) throw new ParseError(`operador desconhecido ${show(op)}`, op);
        const [l, r] = bp;
        if (l < minBp) {
          say(depth + 1, `vê "${op.text}" (força ${l} < ${minBp}): devolve o que tem`);
          break;
        }
        next();
        say(depth + 1, `vê "${op.text}" (força ${l} ≥ ${minBp}): consome e chama expr(${r})`);
        const rhs = expr(r, depth + 1);
        lhs = { type: 'bin', op: op.text, left: lhs, right: rhs };
      }
      return lhs;
    }

    const ast = expr(0, 0);
    if (peek().type !== 'eof') throw new ParseError(`sobrou ${show(peek())} depois do fim da expressão`, peek());
    return ast;
  }

  function evalAst(a) {
    switch (a.type) {
      case 'num': return a.value;
      case 'id': return null;
      case 'neg': { const v = evalAst(a.arg); return v == null ? null : -v; }
      case 'bin': {
        const l = evalAst(a.left), r = evalAst(a.right);
        if (l == null || r == null) return null;
        return a.op === '+' ? l + r : a.op === '-' ? l - r : a.op === '*' ? l * r : a.op === '/' ? l / r : Math.pow(l, r);
      }
    }
    return null;
  }

  function parenthesize(a, top = true) {
    if (a.type === 'num') return a.text;
    if (a.type === 'id') return a.name;
    if (a.type === 'neg') return `-${parenthesize(a.arg, false)}`;
    const s = `${parenthesize(a.left, false)} ${a.op} ${parenthesize(a.right, false)}`;
    return top ? s : `(${s})`;
  }

  function astToTree(a) {
    if (a.type === 'num') return { label: a.text, kind: 'num' };
    if (a.type === 'id') return { label: a.name, kind: 'id' };
    if (a.type === 'neg') return { label: '-', tag: 'unário', kind: 'op', children: [astToTree(a.arg)] };
    return { label: a.op, kind: 'op', children: [astToTree(a.left), astToTree(a.right)] };
  }

  const countNodes = (n) => 1 + (n.children || []).reduce((s, c) => s + countNodes(c), 0);

  /* ---------- descida recursiva: rastro ---------- */
  function rdTrace(tokens) {
    const steps = [];
    const stack = [];
    let roots = [];
    let pos = 0;
    const snap = (type, msg, fresh = null) =>
      steps.push({ type, msg, pos, stack: stack.slice(), roots: roots.slice(), fresh });
    const peek = () => tokens[pos];
    const isOp = (ops) => peek().type === 'op' && ops.includes(peek().text);
    const enter = (name, why) => { stack.push(name); snap('enter', `${why} chama <code>${name}()</code>`); };
    const exit = (name, what) => { snap('exit', `<code>${name}()</code> retorna ${what}`); stack.pop(); };
    const desc = (n) => (n.children ? `o nó <code>${n.label}</code>` : `<code>${n.label}</code>`);
    function build(opTok, left, right) {
      const node = { label: opTok.text, kind: 'op', children: [left, right] };
      roots = roots.filter((r) => r !== left && r !== right);
      roots.push(node);
      snap('build', `Com os dois lados prontos, <code>${stack[stack.length - 1]}()</code> monta o nó <code>${opTok.text}</code>.`, node);
      return node;
    }
    function binary(name, ops, sub) {
      let left = sub(`<code>${name}()</code>`);
      while (isOp(ops)) {
        const op = tokens[pos++];
        snap('consume', `<code>${name}()</code> vê <code>${op.text}</code> no laço e consome.`);
        const right = sub(`<code>${name}()</code>`);
        left = build(op, left, right);
      }
      exit(name, desc(left));
      return left;
    }
    function expr(who) { enter('expr', who); return binary('expr', '+-', term_); }
    function term_(who) { enter('term', who); return binary('term', '*/', factor); }
    function factor(who) {
      enter('factor', who);
      const t = peek();
      if (t.type === 'num') {
        pos++;
        const node = { label: t.text, kind: 'num' };
        roots.push(node);
        snap('consume', `<code>factor()</code> consome o número <code>${t.text}</code> e cria uma folha.`, node);
        exit('factor', desc(node));
        return node;
      }
      if (t.type === 'lparen') {
        pos++;
        snap('consume', '<code>factor()</code> consome <code>(</code> e vai analisar a expressão de dentro.');
        const inner = expr('<code>factor()</code>');
        if (peek().type !== 'rparen') throw new ParseError(`<code>factor()</code> esperava <code>)</code> e encontrou ${show(peek())}.`, peek());
        pos++;
        snap('consume', '<code>factor()</code> consome <code>)</code>. O parêntese não vira nó: a forma da árvore já guarda o agrupamento.');
        exit('factor', desc(inner));
        return inner;
      }
      throw new ParseError(`<code>factor()</code> esperava um número ou <code>(</code> e encontrou ${show(t)}.`, t);
    }

    snap('start', 'A análise começa pelo símbolo inicial da gramática. Nenhum token foi consumido.');
    let ok = false;
    try {
      const ast = expr('O programa');
      if (peek().type !== 'eof') throw new ParseError(`A expressão terminou, mas sobrou ${show(peek())} na entrada.`, peek());
      snap('accept', 'Todos os tokens foram consumidos e sobrou uma única árvore: a entrada é válida.', ast);
      ok = true;
    } catch (e) {
      if (!(e instanceof ParseError)) throw e;
      snap('error', `Erro de sintaxe: ${e.message}`);
    }
    return { steps, ok };
  }

  /* CST da gramática em EBNF (expr / term / factor), para comparar com a AST */
  function cst(tokens) {
    let pos = 0;
    const peek = () => tokens[pos];
    const leaf = () => { const t = tokens[pos++]; return { label: t.text, kind: leafKind(t) }; };
    const isOp = (ops) => peek().type === 'op' && ops.includes(peek().text);
    function rep(name, ops, sub) {
      const kids = [sub()];
      while (isOp(ops)) { kids.push(leaf()); kids.push(sub()); }
      return { label: name, kind: 'nt', children: kids };
    }
    const expr = () => rep('expr', '+-', term_);
    const term_ = () => rep('term', '*/', factor);
    function factor() {
      const t = peek();
      if (t.type === 'num') return { label: 'factor', kind: 'nt', children: [leaf()] };
      if (t.type === 'lparen') {
        const kids = [leaf(), expr()];
        if (peek().type !== 'rparen') throw new ParseError(`esperava ")" e encontrei ${show(peek())}`, peek());
        kids.push(leaf());
        return { label: 'factor', kind: 'nt', children: kids };
      }
      throw new ParseError(`esperava um número ou "(" e encontrei ${show(t)}`, t);
    }
    const tree = expr();
    if (peek().type !== 'eof') throw new ParseError(`sobrou ${show(peek())}`, peek());
    return tree;
  }

  /* ---------- análise de gramática: FIRST / FOLLOW ---------- */
  function analyze(rules, start) {
    const nts = [];
    for (const [A] of rules) if (!nts.includes(A)) nts.push(A);
    const isNT = (s) => nts.includes(s);
    const first = {}, follow = {}, nullable = {};
    for (const A of nts) { first[A] = new Set(); follow[A] = new Set(); nullable[A] = false; }
    follow[start].add('$');
    const addAll = (set, items) => { let c = false; for (const x of items) if (!set.has(x)) { set.add(x); c = true; } return c; };
    function firstOfSeq(seq) {
      const set = new Set();
      for (const s of seq) {
        if (!isNT(s)) { set.add(s); return { set, nullable: false }; }
        for (const x of first[s]) set.add(x);
        if (!nullable[s]) return { set, nullable: false };
      }
      return { set, nullable: true };
    }
    let changed = true;
    while (changed) {
      changed = false;
      for (const [A, rhs] of rules) {
        const f = firstOfSeq(rhs);
        if (addAll(first[A], f.set)) changed = true;
        if (f.nullable && !nullable[A]) { nullable[A] = true; changed = true; }
        rhs.forEach((B, i) => {
          if (!isNT(B)) return;
          const rest = firstOfSeq(rhs.slice(i + 1));
          if (addAll(follow[B], rest.set)) changed = true;
          if (rest.nullable && addAll(follow[B], follow[A])) changed = true;
        });
      }
    }
    return { nts, isNT, first, follow, nullable, firstOfSeq };
  }

  /* ---------- LL(1) ---------- */
  const LL_RULES = [
    ['E', ['T', "E'"]],
    ["E'", ['+', 'T', "E'"]],
    ["E'", []],
    ['T', ['F', "T'"]],
    ["T'", ['*', 'F', "T'"]],
    ["T'", []],
    ['F', ['(', 'E', ')']],
    ['F', ['num']],
  ];
  const LL_TERMS = ['num', '+', '*', '(', ')', '$'];

  function buildLL1(rules = LL_RULES, start = 'E') {
    const g = analyze(rules, start);
    const table = {};
    const conflicts = [];
    for (const A of g.nts) table[A] = {};
    rules.forEach(([A, rhs], idx) => {
      const f = g.firstOfSeq(rhs);
      const cols = new Set(f.set);
      if (f.nullable) for (const t of g.follow[A]) cols.add(t);
      for (const t of cols) {
        if (table[A][t] !== undefined) conflicts.push([A, t]);
        table[A][t] = idx;
      }
    });
    return { rules, start, table, conflicts, ...g };
  }

  const ruleText = ([A, rhs]) => `${A} → ${rhs.length ? rhs.join(' ') : 'ε'}`;

  function ll1Trace(tokens, ll) {
    const steps = [];
    const stack = ['$', ll.start];
    const out = [];
    let pos = 0;
    for (let guard = 0; guard < 500; guard++) {
      const top = stack[stack.length - 1];
      const a = term(tokens[pos]);
      const base = { stack: stack.slice(), pos, out: out.slice() };
      if (top === '$' && a === '$') {
        steps.push({ ...base, type: 'accept', msg: 'A pilha e a entrada chegaram ao fim juntas: a entrada é aceita.' });
        return { steps, ok: true };
      }
      if (!ll.isNT(top)) {
        if (top === a) {
          steps.push({ ...base, type: 'match', msg: `O topo é o terminal <code>${top}</code> e o próximo token também: casa, desempilha e avança.` });
          stack.pop(); pos++;
        } else {
          steps.push({ ...base, type: 'error', msg: `Erro de sintaxe: a pilha esperava <code>${top}</code> e a entrada tem ${show(tokens[pos])}.` });
          return { steps, ok: false };
        }
        continue;
      }
      const r = ll.table[top][a];
      if (r === undefined) {
        const exp = Object.keys(ll.table[top]).map((t) => `<code>${t}</code>`).join(', ');
        steps.push({ ...base, type: 'error', cell: [top, a], msg: `Erro de sintaxe: a célula [${top}, ${a}] está vazia. Para ${top}, a tabela só aceita ${exp}.` });
        return { steps, ok: false };
      }
      const rhs = ll.rules[r][1];
      steps.push({
        ...base, type: 'predict', cell: [top, a], rule: r,
        msg: `Topo <code>${top}</code>, próximo token <code>${a}</code>: a tabela manda usar <code>${ruleText(ll.rules[r])}</code>. ` +
          (rhs.length ? 'Desempilha e empilha o lado direito de trás para frente.' : 'Lado direito vazio: só desempilha.'),
      });
      stack.pop();
      for (let i = rhs.length - 1; i >= 0; i--) stack.push(rhs[i]);
      out.push(r);
    }
    return { steps, ok: false };
  }

  /* ---------- SLR(1) ---------- */
  const LR_RULES = [
    ["S'", ['E']],
    ['E', ['E', '+', 'T']],
    ['E', ['T']],
    ['T', ['T', '*', 'F']],
    ['T', ['F']],
    ['F', ['(', 'E', ')']],
    ['F', ['num']],
  ];
  const LR_TERMS = ['num', '+', '*', '(', ')', '$'];
  const LR_NTS = ['E', 'T', 'F'];

  function buildSLR(rules = LR_RULES) {
    const g = analyze(rules, rules[0][0]);
    const has = (items, r, d) => items.some((it) => it[0] === r && it[1] === d);
    const keyOf = (items) => items.map((it) => it[0] * 100 + it[1]).sort((a, b) => a - b).join(',');
    function closure(kernel) {
      const items = kernel.map((it) => it.slice());
      for (let i = 0; i < items.length; i++) {
        const [r, d] = items[i];
        const sym = rules[r][1][d];
        if (sym === undefined || !g.isNT(sym)) continue;
        rules.forEach(([A], q) => { if (A === sym && !has(items, q, 0)) items.push([q, 0]); });
      }
      return items;
    }
    const goTo = (items, X) => closure(items.filter(([r, d]) => rules[r][1][d] === X).map(([r, d]) => [r, d + 1]));

    const states = [closure([[0, 0]])];
    const index = new Map([[keyOf(states[0]), 0]]);
    const trans = [{}];
    for (let s = 0; s < states.length; s++) {
      const syms = [];
      for (const [r, d] of states[s]) {
        const X = rules[r][1][d];
        if (X !== undefined && !syms.includes(X)) syms.push(X);
      }
      for (const X of syms) {
        const target = goTo(states[s], X);
        const k = keyOf(target);
        if (!index.has(k)) { index.set(k, states.length); states.push(target); trans.push({}); }
        trans[s][X] = index.get(k);
      }
    }

    const action = states.map(() => ({}));
    const goto_ = states.map(() => ({}));
    const conflicts = [];
    const put = (s, t, act) => {
      if (action[s][t]) conflicts.push({ state: s, term: t, a: action[s][t], b: act });
      else action[s][t] = act;
    };
    states.forEach((items, s) => {
      for (const [X, to] of Object.entries(trans[s])) {
        if (g.isNT(X)) goto_[s][X] = to; else put(s, X, { type: 'shift', to });
      }
      for (const [r, d] of items) {
        if (d !== rules[r][1].length) continue;
        if (r === 0) put(s, '$', { type: 'accept' });
        else for (const t of g.follow[rules[r][0]]) put(s, t, { type: 'reduce', rule: r });
      }
    });
    return { rules, states, action, goto: goto_, conflicts, follow: g.follow };
  }

  function lrTrace(tokens, lr) {
    const steps = [];
    const stack = [{ state: 0, sym: null, node: null }];
    let pos = 0;
    let fresh = null;
    for (let guard = 0; guard < 500; guard++) {
      const s = stack[stack.length - 1].state;
      const tok = tokens[pos];
      const a = term(tok);
      const act = lr.action[s][a];
      const base = {
        stack: stack.map((e) => ({ state: e.state, sym: e.sym })),
        roots: stack.filter((e) => e.node).map((e) => e.node),
        pos, state: s, cell: [s, a], fresh,
      };
      if (!act) {
        const exp = Object.keys(lr.action[s]).map((t) => `<code>${t}</code>`).join(', ');
        steps.push({ ...base, type: 'error', msg: `Erro de sintaxe: no estado ${s} não há ação para ${show(tok)}. Aqui só cabem ${exp}.` });
        return { steps, ok: false };
      }
      if (act.type === 'shift') {
        steps.push({ ...base, type: 'shift', act, msg: `Estado ${s}, próximo token <code>${a}</code>: <strong>shift</strong>. Empilha o token e vai para o estado ${act.to}.` });
        fresh = { label: tok.text, kind: leafKind(tok) };
        stack.push({ state: act.to, sym: a, node: fresh });
        pos++;
      } else if (act.type === 'reduce') {
        const [A, rhs] = lr.rules[act.rule];
        const under = stack[stack.length - 1 - rhs.length].state;
        const to = lr.goto[under][A];
        steps.push({
          ...base, type: 'reduce', act, gotoCell: [under, A],
          msg: `Estado ${s}, próximo token <code>${a}</code>: <strong>reduce</strong> por <code>${ruleText(lr.rules[act.rule])}</code>. ` +
            `Desempilha ${rhs.length} ${rhs.length === 1 ? 'símbolo' : 'símbolos'}, volta ao estado ${under} e GOTO[${under}, ${A}] leva ao estado ${to}.`,
        });
        const kids = stack.splice(stack.length - rhs.length, rhs.length).map((e) => e.node);
        fresh = { label: A, kind: 'nt', children: kids };
        stack.push({ state: to, sym: A, node: fresh });
      } else {
        steps.push({ ...base, type: 'accept', act, msg: 'Estado 1 com a entrada no fim: <strong>accept</strong>. A pilha guarda a árvore completa.' });
        return { steps, ok: true, tree: stack[stack.length - 1].node };
      }
    }
    return { steps, ok: false };
  }

  /* derivação mais à esquerda / mais à direita, a partir da árvore */
  function derivation(tree, mode) {
    let form = [tree];
    const lines = [];
    for (;;) {
      const idxs = [];
      form.forEach((n, i) => { if (n.children) idxs.push(i); });
      const pick = idxs.length ? (mode === 'left' ? idxs[0] : idxs[idxs.length - 1]) : -1;
      lines.push(form.map((n, i) => ({ label: n.label, kind: n.kind, target: i === pick })));
      if (pick < 0) break;
      form = [...form.slice(0, pick), ...form[pick].children, ...form.slice(pick + 1)];
    }
    return lines;
  }

  /* ---------- Earley ---------- */
  const EARLEY_RULES = [
    ['S', ['S', '+', 'S']],
    ['S', ['n']],
  ];

  function earley(words, rules = EARLEY_RULES, start = 'S') {
    const isNT = (s) => rules.some(([A]) => A === s);
    const n = words.length;
    const sets = Array.from({ length: n + 1 }, () => []);
    const add = (k, item) => {
      const seen = sets[k].find((it) => it.r === item.r && it.dot === item.dot && it.origin === item.origin);
      if (seen) seen.ways++; else sets[k].push({ ...item, ways: 1 });
    };
    rules.forEach(([A], r) => { if (A === start) add(0, { r, dot: 0, origin: 0, why: 'início' }); });
    for (let k = 0; k <= n; k++) {
      for (let i = 0; i < sets[k].length; i++) {
        const item = sets[k][i];
        const [lhs, rhs] = rules[item.r];
        const nextSym = rhs[item.dot];
        if (nextSym === undefined) {
          for (const p of sets[item.origin].slice()) {
            if (rules[p.r][1][p.dot] === lhs) add(k, { r: p.r, dot: p.dot + 1, origin: p.origin, why: 'completa' });
          }
        } else if (isNT(nextSym)) {
          rules.forEach(([A], r) => { if (A === nextSym) add(k, { r, dot: 0, origin: k, why: 'prevê' }); });
        } else if (k < n && words[k] === nextSym) {
          add(k + 1, { r: item.r, dot: item.dot + 1, origin: item.origin, why: 'lê' });
        }
      }
    }
    const accepted = sets[n].some((it) => rules[it.r][0] === start && it.dot === rules[it.r][1].length && it.origin === 0);
    return { sets, accepted, rules };
  }

  /* ---------- PEG: custo com e sem memoização ---------- */
  function pegCalls(depth, useMemo) {
    const src = '('.repeat(depth) + '1' + ')'.repeat(depth);
    let calls = 0;
    const memo = new Map();
    const apply = (name, body, pos) => {
      if (!useMemo) { calls++; return body(pos); }
      const key = name + pos;
      if (memo.has(key)) return memo.get(key);
      calls++;
      const r = body(pos);
      memo.set(key, r);
      return r;
    };
    const expr = (pos) => apply('e', exprBody, pos);
    const term_ = (pos) => apply('t', termBody, pos);
    // expr ← term "+" expr / term "-" expr / term
    function exprBody(pos) {
      let t = term_(pos);
      if (t >= 0 && src[t] === '+') { const e = expr(t + 1); if (e >= 0) return e; }
      t = term_(pos);
      if (t >= 0 && src[t] === '-') { const e = expr(t + 1); if (e >= 0) return e; }
      return term_(pos);
    }
    // term ← "(" expr ")" / NUM
    function termBody(pos) {
      if (src[pos] === '(') {
        const e = expr(pos + 1);
        return e >= 0 && src[e] === ')' ? e + 1 : -1;
      }
      return src[pos] === '1' ? pos + 1 : -1;
    }
    const ok = expr(0) === src.length;
    return { calls, ok, src };
  }

  /* ---------- layout de árvore ---------- */
  function layoutForest(roots, o = {}) {
    const charW = o.charW || 7.9, padX = 11, gapX = o.gapX || 12, gapY = o.gapY || 22, rootGap = o.rootGap || 22;
    let anyTag = false;
    (function scan(n) { if (n.tag) anyTag = true; (n.children || []).forEach(scan); })({ children: roots });
    const h = anyTag ? 42 : 28;
    const widthOf = (n) => Math.max(30, Math.max(String(n.label).length * charW, n.tag ? n.tag.length * 6.3 : 0) + 2 * padX);
    const info = new Map();
    const nodes = [], edges = [];
    let maxDepth = 0;
    function measure(n) {
      const w = widthOf(n);
      const kids = n.children || [];
      let cw = 0;
      kids.forEach((c, i) => { cw += measure(c) + (i ? gapX : 0); });
      const span = Math.max(w, cw);
      info.set(n, { w, cw, span });
      return span;
    }
    function place(n, left, depth) {
      const inf = info.get(n);
      const kids = n.children || [];
      let cx;
      if (!kids.length) cx = left + inf.span / 2;
      else {
        let x = left + (inf.span - inf.cw) / 2;
        const centers = [];
        for (const c of kids) { centers.push(place(c, x, depth + 1)); x += info.get(c).span + gapX; }
        cx = (centers[0] + centers[centers.length - 1]) / 2;
        cx = Math.min(Math.max(cx, left + inf.w / 2), left + inf.span - inf.w / 2);
      }
      const y = depth * (h + gapY);
      inf.cx = cx; inf.y = y;
      nodes.push({ node: n, x: cx, y, w: inf.w, h });
      maxDepth = Math.max(maxDepth, depth);
      for (const c of kids) edges.push({ parent: n, child: c, x1: cx, y1: y + h, x2: info.get(c).cx, y2: info.get(c).y });
      return cx;
    }
    let left = 0;
    for (const r of roots) { measure(r); place(r, left, 0); left += info.get(r).span + rootGap; }
    return { nodes, edges, width: Math.max(0, left - rootGap), height: (maxDepth + 1) * h + maxDepth * gapY, nodeH: h };
  }

  return {
    ParseError, lex, term, show, leafKind,
    DEFAULT_OPS, PREFIX_BP, bpOf, pratt, evalAst, parenthesize, astToTree, countNodes,
    rdTrace, cst,
    analyze, LL_RULES, LL_TERMS, buildLL1, ll1Trace, ruleText,
    LR_RULES, LR_TERMS, LR_NTS, buildSLR, lrTrace, derivation,
    EARLEY_RULES, earley, pegCalls, layoutForest,
  };
})();

if (typeof module !== 'undefined') module.exports = Engine;

