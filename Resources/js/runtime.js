/* ===== Runtime do playground (roda dentro de um Web Worker) ===== */
const __URL = (typeof self !== 'undefined' && self.location && self.location.href) || '';
const __rt = {
  cur: null, curId: 0, fatal: null, calls: 0, depth: 0,
  maxCalls: 500000, maxDepth: 2500,
  stack: [], keys: [], active: new Set(),
  trace: false, events: [], maxEvents: 30000, maxLines: 6000, truncated: false,
  names: [], nameIdx: new Map(), logs: [],
  reset(trace) {
    this.cur = null; this.fatal = null; this.calls = 0; this.depth = 0;
    this.stack = []; this.keys = []; this.active = new Set();
    this.trace = !!trace; this.events = []; this.truncated = false; this.logs = [];
  },
};

class __Fatal extends Error {
  constructor(kind, message) { super(message); this.name = 'Fatal'; this.kind = kind; }
}

/* Ganchos usados pela biblioteca (Scanner/TokenStream/ParseError, em scanner.ts). */
function __track(c) { __rt.cur = c; return ++__rt.curId; }
function __cursorPos() { return __rt.cur ? __rt.cur.__a() : undefined; }

const __isPt = () => typeof __LANG !== 'undefined' && __LANG === 'pt';

const __noJSON = {
  stringify: JSON.stringify.bind(JSON),
  parse() {
    throw new Error(__isPt()
      ? 'JSON.parse está bloqueado neste exercício: a graça é escrever o parser.'
      : 'JSON.parse is blocked in this exercise: the whole point is writing the parser.');
  },
};

const __console = (() => {
  const out = (kindFn) => (...a) => {
    if (__rt.logs.length >= 300) return;
    const kind = typeof kindFn === 'function' ? kindFn() : kindFn;
    const s = a.map(x => (typeof x === 'string' ? x : __fmt(x, false))).join(' ');
    __rt.logs.push((kind ? kind + ': ' : '') + (s.length > 800 ? s.slice(0, 800) + '…' : s));
  };
  return {
    log: out(''), info: out(''), debug: out(''), dir: out(''), table: out(''),
    warn: out(() => __isPt() ? 'aviso' : 'warn'),
    error: out(() => __isPt() ? 'erro' : 'error'),
  };
})();

/* Texto curto de um valor para a árvore de chamadas: para de formatar ao estourar o orçamento. */
function __brief(v, max) {
  let out = '';
  const go = (x, d) => {
    if (out.length > max) return;
    const t = typeof x;
    if (x === null || t === 'number' || t === 'boolean' || t === 'undefined') out += Object.is(x, -0) ? '-0' : String(x);
    else if (t === 'string') out += JSON.stringify(x.length > max ? x.slice(0, max) : x);
    else if (t === 'bigint') out += String(x) + 'n';
    else if (t === 'function') out += 'ƒ ' + (x.name || (__isPt() ? 'anônima' : 'anonymous'));
    else if (t === 'symbol') out += x.toString();
    else if (x instanceof Scanner) out += 'Scanner';
    else if (x instanceof TokenStream) out += 'TokenStream';
    else if (d > 5) out += '…';
    else if (Array.isArray(x)) {
      out += '[';
      for (let i = 0; i < x.length && out.length <= max; i++) { if (i) out += ', '; go(x[i], d + 1); }
      out += ']';
    } else if (x instanceof Map || x instanceof Set) out += (x instanceof Map ? 'Map(' : 'Set(') + x.size + ')';
    else {
      let n = 0;
      out += '{';
      for (const k of Object.keys(x)) {
        if (out.length > max) break;
        out += (n++ ? ', ' : ' ') + k + ': ';
        go(x[k], d + 1);
      }
      out += n ? ' }' : '}';
    }
  };
  try { go(v, 0); } catch (e) { out += '?'; }
  return out.length > max ? out.slice(0, max) + '…' : out;
}
function __briefArgs(args) {
  let out = '';
  for (let i = 0; i < args.length; i++) {
    if (i) out += ', ';
    out += __brief(args[i], 18);
    if (out.length > 40) return out.slice(0, 40) + '…';
  }
  return out;
}
/* Linha do código do usuário de onde partiu a chamada atual (0 se não for do código dele). */
function __callLine() {
  const st = String(new Error().stack || '');
  let from = 0;
  for (;;) {
    const nl = st.indexOf('\n', from);
    const ln = nl < 0 ? st.slice(from) : st.slice(from, nl);
    if (!__URL || ln.includes(__URL)) {
      const m = /:(\d+):\d+\)?\s*$/.exec(ln);
      if (m) { const L = +m[1] - __OFFSET; if (L >= 1 && L <= __USERLINES) return L; }
    }
    if (nl < 0) return 0;
    from = nl + 1;
  }
}

function __argKey(args) {
  let k = '';
  for (const a of args) {
    const t = typeof a;
    if (a === null || t === 'number' || t === 'boolean' || t === 'undefined') k += t[0] + String(a) + ',';
    else if (t === 'string') k += 's' + JSON.stringify(a) + ',';
    else if (a instanceof Scanner || a instanceof TokenStream) k += 'c' + a.__id + ',';
    else return null;
  }
  return k;
}

/* Envolve uma regra: detecta recursão à esquerda, limita profundidade e grava o trace. */
function __wrap(name, fn) {
  if (typeof fn !== 'function' || fn.__w) return fn;
  let id = __rt.nameIdx.get(name);
  if (id === undefined) { id = __rt.names.length; __rt.names.push(name); __rt.nameIdx.set(name, id); }
  const w = function (...args) {
    const R = __rt;
    if (R.fatal) throw R.fatal;
    if (++R.calls > R.maxCalls) {
      throw (R.fatal = new __Fatal('calls', __isPt()
        ? 'Mais de ' + R.maxCalls.toLocaleString('pt-BR') + ' chamadas de função: algum laço ou recursão não está avançando na entrada.'
        : 'More than ' + R.maxCalls.toLocaleString('en-US') + ' function calls: a loop or recursion is not advancing through the input.'));
    }
    if (R.depth >= R.maxDepth) {
      throw (R.fatal = new __Fatal('depth', __isPt()
        ? 'Recursão com mais de ' + R.maxDepth + ' níveis (' + R.stack.slice(-4).join(' → ') + ' → …). Provavelmente infinita.'
        : 'Recursion deeper than ' + R.maxDepth + ' levels (' + R.stack.slice(-4).join(' → ') + ' → …). Probably infinite.'));
    }
    const cur = R.cur;
    let key = null;
    if (cur) {
      const ak = __argKey(args);
      if (ak !== null) {
        key = id + '|' + cur.__id + '|' + cur.pos + '|' + ak;
        if (R.active.has(key)) {
          const at = R.keys.lastIndexOf(key);
          const path = R.stack.slice(at).concat(name).map(n => n + '()').join(' → ');
          R.fatal = new __Fatal('leftrec', __isPt()
            ? 'Recursão à esquerda: ' + path + ' na posição ' + cur.__a() +
              ' sem consumir nada. Essa chamada nunca termina; a regra precisa consumir algo antes de chamar a si mesma (troque a recursão por um laço).'
            : 'Left recursion: ' + path + ' at position ' + cur.__a() +
              ' without consuming anything. This call never terminates; the rule must consume something before calling itself (replace recursion with a loop).');
          R.fatal.rule = R.stack[at] || name;
          throw R.fatal;
        }
      }
    }
    R.depth++; R.stack.push(name); R.keys.push(key);
    if (key !== null) R.active.add(key);
    const rawPos = cur ? cur.pos : -1;
    let rec = false, start = 0;
    if (R.trace && !R.truncated) {
      if (R.events.length < R.maxEvents) {
        start = cur ? cur.__a() : 0;
        R.events.push([1, id, start, args.length ? __briefArgs(args) : '', R.events.length < R.maxLines ? __callLine() : 0]);
        rec = true;
      } else R.truncated = true;
    }
    const endPos = () => {
      const c = R.cur;
      if (!c) return start;
      if (c === cur && c.pos === rawPos) return start;
      const b = c.__b();
      return b < start ? start : b;
    };
    try {
      const r = fn.apply(this, args);
      if (rec) R.events.push(r === undefined ? [0, endPos()] : [0, endPos(), __brief(r, 120)]);
      return r;
    } catch (e) {
      if (rec) R.events.push([2, endPos(), e && e.name === 'ParseError' ? String(e.message).slice(0, 160) : e && e.kind ? '' : String((e && e.name) || (__isPt() ? 'erro' : 'error'))]);
      throw e;
    } finally {
      R.depth--; R.stack.pop(); R.keys.pop();
      if (key !== null) R.active.delete(key);
    }
  };
  w.__w = true;
  return w;
}

/* Linha do código do usuário a partir da pilha de um erro. */
function __line(e) {
  const st = e && e.stack ? String(e.stack) : '';
  for (const raw of st.split('\n')) {
    const ln = raw.trim();
    if (__URL && !ln.includes(__URL)) continue;
    const m = ln.match(/:(\d+):(\d+)\)?$/);
    if (!m) continue;
    const L = +m[1] - __OFFSET;
    if (L >= 1 && L <= __USERLINES) return L;
  }
  return null;
}
