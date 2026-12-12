/*
 * Playground library: ParseError, Scanner, and TokenStream.
 *
 * Written in TypeScript and compiled to JavaScript; runs inside the sandbox
 * alongside your parser. The types here document the full API.
 *
 * The core idea fits in one sentence: a cursor is just an index (pos) over the
 * input, and all parsing comes down to PEEKING at what comes next without moving
 * the index (peek, check) or CONSUMING, advancing the index (next, match, expect).
 */

/** A token produced by your lexer. */
interface Token {
  /** Token category: 'num', 'ident', 'op', 'kw', 'str'... you choose the names. */
  type: string;
  /** The value: the parsed number, the name, the operator... */
  value: any;
  /** Index of the token's first character in the original text. */
  start: number;
  /** Index immediately after the token's last character. */
  end: number;
}

/** What check, match, and expect accept: a literal string or a RegExp. */
type Pattern = string | RegExp;

/** @internal Provided by the runtime: records the active cursor for the call tree. */
declare function __track(cursor: object): number;
/** @internal */
declare function __cursorPos(): number | undefined;

/**
 * Parse error. This is the ONLY error that counts as "rejecting the input" in tests;
 * any other error (TypeError, RangeError...) is reported as a bug in the parser.
 *
 * @example throw new ParseError('expected a digit', s.pos)
 */
class ParseError extends Error {
  /** Index in the text where the problem was found. */
  pos: number | undefined;

  /**
   * @param message what went wrong
   * @param pos where it went wrong; if omitted, uses the last created cursor's position
   */
  constructor(message: string, pos?: number) {
    super(message);
    this.name = 'ParseError';
    this.pos = pos !== undefined ? pos : __cursorPos();
  }
}

/**
 * Cursor over the characters of a text.
 *
 * @example
 * const s = new Scanner('12:30');
 * s.peek();         // '1'  (just peeks)
 * s.next();         // '1'  (consumes; pos becomes 1)
 * s.match(/[0-9]/); // '2'  (consumes if matched)
 * s.expect(':');    // ':'  (consumes or throws ParseError)
 */
class Scanner {
  /** The full text being parsed. */
  readonly src: string;

  /** Index of the next character to read. Can be read and also assigned to backtrack. */
  pos = 0;

  /** @internal Identifies this cursor in the call tree. */
  readonly __id: number;

  /** @param src the text to parse */
  constructor(src: string) {
    this.src = String(src);
    this.__id = __track(this); // the runtime tracks the cursor to render the trace
  }

  /** Reached the end of the text? */
  eof(): boolean {
    return this.pos >= this.src.length;
  }

  /**
   * Peeks at a character WITHOUT consuming.
   * Use to choose between alternatives by their first character (in a switch).
   * @param k how many characters ahead (0 = the next one)
   * @returns the character, or '' (empty string) past the end of input
   */
  peek(k = 0): string {
    return this.src[this.pos + k] ?? '';
  }

  /**
   * Consumes and returns the next character without checking what it is.
   * Use when an earlier check/peek has already guaranteed the character is valid.
   * @throws ParseError if already at the end of input
   */
  next(): string {
    if (this.eof()) this.error('unexpected end of input');
    return this.src[this.pos++];
  }

  /**
   * Tests whether `p` matches at the current position, WITHOUT consuming.
   * Use when ANOTHER function will consume: loop conditions `{ A }` and choices `A | B`.
   * If nobody consumes afterward, the cursor does not advance.
   * @returns the text that would match, or null
   * @example while (s.check(/[0-9]/)) s.next();
   */
  check(p: Pattern): string | null {
    return this.#matchAt(p);
  }

  /**
   * If `p` matches at the current position, consumes and returns the matched text.
   * Use for OPTIONAL parts you consume yourself: `[ "x" ]` and separators `{ "," A }`.
   * If it does not match, returns null and leaves everything unchanged.
   * @example if (s.match('-')) negative = true;
   */
  match(p: Pattern): string | null {
    const m = this.#matchAt(p);
    if (m !== null) this.pos += m.length;
    return m;
  }

  /**
   * Like `match`, but required: if `p` does not match, throws ParseError at the current position.
   * Use for every REQUIRED symbol in the grammar: the closing ")", the ":" in a time, the final ";".
   * @param what description for the error message, for example 'a digit'
   * @returns the consumed text
   * @example const n = Number(s.expect(/[0-9]+/, 'a number'));
   */
  expect(p: Pattern, what?: string): string {
    const m = this.match(p);
    if (m === null) this.error('expected ' + (what ?? formatPattern(p)) + ', got ' + describeChar(this.peek()));
    return m;
  }

  /** Skips spaces, tabs, and line breaks. */
  skipWs(): void {
    while (!this.eof() && ' \t\n\r'.includes(this.peek())) this.pos++;
  }

  /**
   * Requires that the text has ended.
   * @throws ParseError if any character remains
   */
  expectEnd(): void {
    if (!this.eof()) this.error('expected end of input, got ' + describeChar(this.peek()));
  }

  /**
   * Throws a ParseError. Never returns.
   * @param msg the error message
   * @param pos where it occurred (default: the current position)
   */
  error(msg: string, pos: number = this.pos): never {
    throw new ParseError(msg, pos);
  }

  /** Matches `p` starting at exactly `pos` and returns the matched text, or null. */
  #matchAt(p: Pattern): string | null {
    if (typeof p === 'string') {
      return p !== '' && this.src.startsWith(p, this.pos) ? p : null;
    }
    if (!(p instanceof RegExp)) throw new TypeError('use a string or a RegExp');
    // The 'y' (sticky) flag makes the RegExp match AT EXACTLY lastIndex,
    // instead of searching further ahead in the text as it normally would.
    const re = sticky(p);
    re.lastIndex = this.pos;
    const m = re.exec(this.src);
    return m ? m[0] : null;
  }

  /** @internal Start of the current span, for the call tree. */
  __a(): number { return this.pos; }
  /** @internal End of the consumed span, for the call tree. */
  __b(): number { return this.pos; }
}

/**
 * Cursor over a list of tokens (the output of your lexer). Same idea as
 * Scanner, except it matches by token type and value instead of characters.
 *
 * @example
 * const ts = new TokenStream(lex(src), src);
 * ts.match('op', '+');   // the token if it is the + operator, or null
 * ts.expect('ident');    // any token of type 'ident', or ParseError
 */
class TokenStream {
  /** All tokens. */
  readonly tokens: Token[];
  /** The original text (optional), used to point at the end in error messages. */
  readonly src: string | undefined;
  /** Index of the next token. Can be assigned to backtrack. */
  pos = 0;
  /** Position in the text representing the end of input. */
  readonly eofPos: number;

  /** @internal */
  readonly __id: number;

  /**
   * @param tokens the list produced by the lexer
   * @param src the original text, so end-of-input errors point at the right position
   */
  constructor(tokens: Token[], src?: string) {
    this.tokens = tokens || [];
    this.src = src;
    const last = this.tokens[this.tokens.length - 1];
    this.eofPos = src != null ? String(src).length : last ? last.end : 0;
    this.__id = __track(this);
  }

  /** Out of tokens? */
  eof(): boolean {
    return this.pos >= this.tokens.length;
  }

  /**
   * Peeks at a token WITHOUT consuming.
   * @param k how many tokens ahead (0 = the next one)
   * @returns the token, or an `{ type: 'eof' }` token past the end
   */
  peek(k = 0): Token {
    return this.tokens[this.pos + k] ?? { type: 'eof', value: null, start: this.eofPos, end: this.eofPos };
  }

  /**
   * Consumes and returns the next token.
   * @throws ParseError if there are no more tokens
   */
  next(): Token {
    if (this.eof()) this.error('unexpected end of input');
    return this.tokens[this.pos++];
  }

  /**
   * Is the next token of type `type` (and, if given, does it have value `value`)? Does not consume.
   * Use when another function will consume, as in `if (ts.check('kw', 'if')) return ifStmt();`.
   * @returns the token, or null
   */
  check(type: string, value?: any): Token | null {
    const t = this.peek();
    return t.type === type && (value === undefined || t.value === value) ? t : null;
  }

  /**
   * If the next token matches, consumes and returns it; otherwise returns null untouched.
   * Use for optional parts and separators.
   * @example while (ts.match('op', ',')) args.push(expr());
   */
  match(type: string, value?: any): Token | null {
    const t = this.check(type, value);
    if (t) this.pos++;
    return t;
  }

  /**
   * Like `match`, but required. Use for every required token in the grammar.
   * @throws ParseError at the start of the current token if it does not match
   */
  expect(type: string, value?: any): Token {
    const t = this.match(type, value);
    if (!t) this.error('expected ' + (value !== undefined ? JSON.stringify(value) : type) + ', got ' + describeToken(this.peek()));
    return t;
  }

  /**
   * Requires that all tokens have been consumed.
   * @throws ParseError if any token remains
   */
  expectEnd(): void {
    if (!this.eof()) this.error('expected end of input, got ' + describeToken(this.peek()));
  }

  /**
   * Throws a ParseError. Never returns.
   * @param msg the error message
   * @param at the token to point at (default: the current token) or a text position
   */
  error(msg: string, at: Token | number = this.peek()): never {
    const pos = typeof at === 'number' ? at : at && typeof at.start === 'number' ? at.start : this.__a();
    throw new ParseError(msg, pos);
  }

  /** @internal Start of the current span in the original text. */
  __a(): number {
    const t = this.tokens[this.pos];
    return t ? t.start : this.eofPos;
  }
  /** @internal End of the last consumed token in the original text. */
  __b(): number {
    const t = this.tokens[this.pos - 1];
    return this.pos > 0 && t ? t.end : 0;
  }
}

/* ---------- helpers for error messages ---------- */

/** @internal Sticky (flag y) copies of each RegExp, created once. */
const stickyCache = new WeakMap<RegExp, RegExp>();

/** @internal */
function sticky(p: RegExp): RegExp {
  let re = stickyCache.get(p);
  if (!re) {
    re = new RegExp(p.source, p.flags.replace(/[gy]/g, '') + 'y');
    stickyCache.set(p, re);
  }
  return re;
}

/** @internal How a pattern appears in error messages: "x" or /x/. */
function formatPattern(p: Pattern): string {
  return typeof p === 'string' ? JSON.stringify(p) : String(p);
}

/** @internal How a character appears in error messages. */
function describeChar(c: string): string {
  return c === '' ? 'end of input' : JSON.stringify(c);
}

/** @internal How a token appears in error messages. */
function describeToken(t: Token): string {
  return !t || t.type === 'eof' ? 'end of input' : t.type + ' ' + JSON.stringify(t.value);
}
