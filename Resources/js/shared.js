/* Compartilhado entre a página e o worker: formatação, igualdade e montagem do código do worker. */
function __fmt(v, pretty, depth, seen) {
  depth = depth || 0;
  seen = seen || new Set();
  if (v === undefined) return 'undefined';
  if (v === null) return 'null';
  const t = typeof v;
  if (t === 'number') return Object.is(v, -0) ? '-0' : String(v);
  if (t === 'string') return JSON.stringify(v);
  if (t === 'boolean') return String(v);
  if (t === 'bigint') return String(v) + 'n';
  if (t === 'function') return (typeof __LANG !== 'undefined' && __LANG === 'pt' ? '[função ' + (v.name || 'anônima') : '[function ' + (v.name || 'anonymous')) + ']';
  if (t === 'symbol') return v.toString();
  if (seen.has(v)) return '[circular]';
  if (depth > 14) return '…';
  seen.add(v);
  let parts, open, close;
  if (Array.isArray(v)) {
    parts = v.map(x => __fmt(x, pretty, depth + 1, seen));
    open = '['; close = ']';
  } else if (v instanceof Map) {
    parts = [...v].map(([k, x]) => __fmt(k, false, depth + 1, seen) + ' => ' + __fmt(x, pretty, depth + 1, seen));
    open = 'Map {'; close = '}';
  } else {
    parts = Object.keys(v).map(k => (/^[A-Za-z_$][\w$]*$/.test(k) ? k : JSON.stringify(k)) + ': ' + __fmt(v[k], pretty, depth + 1, seen));
    open = '{'; close = '}';
  }
  seen.delete(v);
  if (!parts.length) return open + close;
  const pad = open.endsWith('{') ? ' ' : '';
  const one = open + pad + parts.join(', ') + pad + close;
  if (!pretty || (one.length <= 64 && !one.includes('\n'))) return one;
  const ind = '  '.repeat(depth + 1);
  return open + '\n' + parts.map(p => ind + p).join(',\n') + '\n' + '  '.repeat(depth) + close;
}

function __eq(a, b) {
  if (typeof a === 'number' && typeof b === 'number') {
    if (Number.isNaN(a) || Number.isNaN(b)) return Number.isNaN(a) && Number.isNaN(b);
    if (a === b) return true;
    return Math.abs(a - b) <= 1e-9 * Math.max(1, Math.abs(a), Math.abs(b));
  }
  if (a === b) return true;
  if (a === null || b === null || typeof a !== 'object' || typeof b !== 'object') return false;
  if (Array.isArray(a) !== Array.isArray(b)) return false;
  if (Array.isArray(a)) return a.length === b.length && a.every((x, i) => __eq(x, b[i]));
  const ka = Object.keys(a).filter(k => a[k] !== undefined);
  const kb = Object.keys(b).filter(k => b[k] !== undefined);
  if (ka.length !== kb.length) return false;
  return ka.every(k => Object.prototype.hasOwnProperty.call(b, k) && __eq(a[k], b[k]));
}

/* Funções declaradas no topo (coluna 0) viram regras rastreadas. */
function __wrapNames(code) {
  const re = /^(?:async\s+)?function\s*\*?\s*([\p{L}_$][\p{L}\p{N}_$]*)\s*\(/gmu;
  const set = new Set();
  let m;
  while ((m = re.exec(code))) set.add(m[1]);
  return [...set];
}

/* Monta o código-fonte do worker: runtime + prelúdio + fábrica com o código do usuário + harness.
   offset = quantas linhas vêm antes da linha 1 do usuário. */
function __buildWorkerSrc(code, parts, ex) {
  const userLines = code.split('\n').length;
  const head = parts.shared + '\n' + parts.runtime + '\n' + parts.scanner + '\n' + (ex.prelude || '') + '\n';
  const fhead = 'function __factory(){"use strict";const console=__console;' + (ex.fprelude || '') + '\n';
  const meta = 'const __USERLINES=' + userLines + ',__OFFSET=';
  const offset = ((head + meta + ';\n' + fhead).match(/\n/g) || []).length;
  const wraps = __wrapNames(code)
    .map(n => 'if(typeof ' + n + "==='function')" + n + '=__wrap(' + JSON.stringify(n) + ',' + n + ');')
    .join('');
  const src = head + meta + offset + ';\n' + fhead + code +
    '\n;' + wraps + '\nreturn{parse:typeof parse==="function"?parse:undefined};\n}\n' + parts.harness;
  return { src, offset, userLines };
}
