/* ===== Harness: executa parse() por teste, num escopo novo a cada vez ===== */
function __errInfo(e) {
  if (e instanceof __Fatal) return { kind: 'fatal', fatal: e.kind, message: e.message, rule: e.rule || null };
  if (e instanceof ParseError || (e && e.name === 'ParseError')) {
    return { kind: 'parse', message: String(e.message), pos: typeof e.pos === 'number' ? e.pos : null, line: __line(e) };
  }
  if (e instanceof RangeError && /call stack|too much recursion/i.test(e.message)) {
    return { kind: 'runtime', name: 'RangeError', message: __isPt() ? 'Estouro de pilha: recursão infinita?' : 'Stack overflow: infinite recursion?', line: __line(e) };
  }
  if (e instanceof Error) return { kind: 'runtime', name: e.name, message: String(e.message), line: __line(e) };
  return { kind: 'runtime', name: 'throw', message: (__isPt() ? 'lançou um valor que não é um Error: ' : 'threw a non-Error value: ') + __fmt(e, false) };
}

function __run(input, trace) {
  __rt.reset(trace);
  const t0 = performance.now();
  let value, err = null, ok = false;
  try {
    const inst = __factory();
    if (!inst || typeof inst.parse !== 'function') {
      throw new __Fatal('noparse', __isPt() ? 'Defina uma função parse(src) no topo do código.' : 'Define a parse(src) function at the top level.');
    }
    value = inst.parse(input);
    ok = true;
  } catch (e) { err = e; }
  if (__rt.fatal) { err = __rt.fatal; ok = false; }
  return { ok, value, err, ms: performance.now() - t0 };
}

function __test(t) {
  const r = __run(t.in, false);
  const out = { ms: r.ms, logs: __rt.logs };
  if (!r.ok) {
    const info = __errInfo(r.err);
    out.err = info;
    if (info.kind === 'parse') {
      if (t.reject) {
        if (t.pos != null && info.pos !== t.pos) { out.status = 'fail'; out.why = 'pos'; }
        else out.status = 'pass';
      } else { out.status = 'fail'; out.why = 'rejected'; }
    } else { out.status = 'fail'; out.why = info.kind; }
  } else {
    out.got = __fmt(r.value, true);
    out.gotShort = __fmt(r.value, false);
    if (t.reject) { out.status = 'fail'; out.why = 'accepted'; }
    else if ('out' in t) {
      const eq = __eq(r.value, t.out);
      out.status = eq ? 'pass' : 'fail';
      if (!eq) out.why = 'value';
    } else out.status = 'pass';
  }
  return out;
}

self.onmessage = (ev) => {
  const m = ev.data;
  if (m.type === 'suite') {
    for (let k = 0; k < m.tests.length; k++) {
      let res;
      try { res = __test(m.tests[k]); }
      catch (e) { res = { status: 'fail', why: 'runtime', err: { kind: 'runtime', name: __isPt() ? 'Erro interno' : 'Internal error', message: String(e && e.message || e) } }; }
      res.type = 'test';
      res.i = m.from + k;
      try { self.postMessage(res); }
      catch (e) { self.postMessage({ type: 'test', i: res.i, status: res.status, why: res.why, err: res.err, ms: res.ms, logs: [] }); }
    }
    self.postMessage({ type: 'done' });
  } else if (m.type === 'run') {
    const r = __run(m.input, true);
    const res = { type: 'run', ok: r.ok, ms: r.ms, logs: __rt.logs, names: __rt.names, events: __rt.events, truncated: __rt.truncated };
    if (r.ok) { res.got = __fmt(r.value, true); res.value = r.value; }
    else res.err = __errInfo(r.err);
    /* o valor bruto só vai junto se puder ser clonado (funções e afins não podem) */
    try { self.postMessage(res); }
    catch (e) { delete res.value; self.postMessage(res); }
  }
};
