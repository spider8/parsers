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
/**
 * Parse error. This is the ONLY error that counts as "rejecting the input" in tests;
 * any other error (TypeError, RangeError...) is reported as a bug in the parser.
 *
 * @example throw new ParseError('expected a digit', s.pos)
 */
declare class ParseError extends Error {
    /** Index in the text where the problem was found. */
    pos: number | undefined;
    /**
     * @param message what went wrong
     * @param pos where it went wrong; if omitted, uses the last created cursor's position
     */
    constructor(message: string, pos?: number);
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
declare class Scanner {
    #private;
    /** The full text being parsed. */
    readonly src: string;
    /** Index of the next character to read. Can be read and also assigned to backtrack. */
    pos: number;
    /** @param src the text to parse */
    constructor(src: string);
    /** Reached the end of the text? */
    eof(): boolean;
    /**
     * Peeks at a character WITHOUT consuming.
     * Use to choose between alternatives by their first character (in a switch).
     * @param k how many characters ahead (0 = the next one)
     * @returns the character, or '' (empty string) past the end of input
     */
    peek(k?: number): string;
    /**
     * Consumes and returns the next character without checking what it is.
     * Use when an earlier check/peek has already guaranteed the character is valid.
     * @throws ParseError if already at the end of input
     */
    next(): string;
    /**
     * Tests whether `p` matches at the current position, WITHOUT consuming.
     * Use when ANOTHER function will consume: loop conditions `{ A }` and choices `A | B`.
     * If nobody consumes afterward, the cursor does not advance.
     * @returns the text that would match, or null
     * @example while (s.check(/[0-9]/)) s.next();
     */
    check(p: Pattern): string | null;
    /**
     * If `p` matches at the current position, consumes and returns the matched text.
     * Use for OPTIONAL parts you consume yourself: `[ "x" ]` and separators `{ "," A }`.
     * If it does not match, returns null and leaves everything unchanged.
     * @example if (s.match('-')) negative = true;
     */
    match(p: Pattern): string | null;
    /**
     * Like `match`, but required: if `p` does not match, throws ParseError at the current position.
     * Use for every REQUIRED symbol in the grammar: the closing ")", the ":" in a time, the final ";".
     * @param what description for the error message, for example 'a digit'
     * @returns the consumed text
     * @example const n = Number(s.expect(/[0-9]+/, 'a number'));
     */
    expect(p: Pattern, what?: string): string;
    /** Skips spaces, tabs, and line breaks. */
    skipWs(): void;
    /**
     * Requires that the text has ended.
     * @throws ParseError if any character remains
     */
    expectEnd(): void;
    /**
     * Throws a ParseError. Never returns.
     * @param msg the error message
     * @param pos where it occurred (default: the current position)
     */
    error(msg: string, pos?: number): never;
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
declare class TokenStream {
    /** All tokens. */
    readonly tokens: Token[];
    /** The original text (optional), used to point at the end in error messages. */
    readonly src: string | undefined;
    /** Index of the next token. Can be assigned to backtrack. */
    pos: number;
    /** Position in the text representing the end of input. */
    readonly eofPos: number;
    /**
     * @param tokens the list produced by the lexer
     * @param src the original text, so end-of-input errors point at the right position
     */
    constructor(tokens: Token[], src?: string);
    /** Out of tokens? */
    eof(): boolean;
    /**
     * Peeks at a token WITHOUT consuming.
     * @param k how many tokens ahead (0 = the next one)
     * @returns the token, or an `{ type: 'eof' }` token past the end
     */
    peek(k?: number): Token;
    /**
     * Consumes and returns the next token.
     * @throws ParseError if there are no more tokens
     */
    next(): Token;
    /**
     * Is the next token of type `type` (and, if given, does it have value `value`)? Does not consume.
     * Use when another function will consume, as in `if (ts.check('kw', 'if')) return ifStmt();`.
     * @returns the token, or null
     */
    check(type: string, value?: any): Token | null;
    /**
     * If the next token matches, consumes and returns it; otherwise returns null untouched.
     * Use for optional parts and separators.
     * @example while (ts.match('op', ',')) args.push(expr());
     */
    match(type: string, value?: any): Token | null;
    /**
     * Like `match`, but required. Use for every required token in the grammar.
     * @throws ParseError at the start of the current token if it does not match
     */
    expect(type: string, value?: any): Token;
    /**
     * Requires that all tokens have been consumed.
     * @throws ParseError if any token remains
     */
    expectEnd(): void;
    /**
     * Throws a ParseError. Never returns.
     * @param msg the error message
     * @param at the token to point at (default: the current token) or a text position
     */
    error(msg: string, at?: Token | number): never;
}
