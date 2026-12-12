"use strict";
/*
 * Biblioteca do playground: ParseError, Scanner e TokenStream.
 *
 * Escrita em TypeScript e compilada para JavaScript; roda dentro do Web Worker,
 * junto com o seu parser. Os tipos daqui alimentam o autocompletar do editor.
 *
 * A ideia central cabe numa frase: um cursor é só um índice (pos) sobre a
 * entrada, e toda a análise se resume a OLHAR o que vem a seguir sem mexer
 * no índice (peek, check) ou CONSUMIR, avançando o índice (next, match, expect).
 */
/**
 * Erro de análise. É o ÚNICO erro que conta como "rejeitar a entrada" nos testes;
 * qualquer outro (TypeError, RangeError...) aparece como bug do parser.
 *
 * @example throw new ParseError('esperava um dígito', s.pos)
 */
class ParseError extends Error {
    /** Índice no texto onde o problema foi encontrado. */
    pos;
    /**
     * @param message o que deu errado
     * @param pos onde deu errado; se omitido, usa a posição do último cursor criado
     */
    constructor(message, pos) {
        super(message);
        this.name = 'ParseError';
        this.pos = pos !== undefined ? pos : __cursorPos();
    }
}
/**
 * Cursor sobre os caracteres de um texto.
 *
 * @example
 * const s = new Scanner('12:30');
 * s.peek();         // '1'  (só olha)
 * s.next();         // '1'  (consome; pos vira 1)
 * s.match(/[0-9]/); // '2'  (consome se casar)
 * s.expect(':');    // ':'  (consome ou lança ParseError)
 */
class Scanner {
    /** O texto completo sendo analisado. */
    src;
    /** Índice do próximo caractere a ler. Pode ser lido e também atribuído, para voltar atrás. */
    pos = 0;
    /** @internal Identifica este cursor na árvore de chamadas. */
    __id;
    /** @param src o texto a analisar */
    constructor(src) {
        this.src = String(src);
        this.__id = __track(this); // o playground anota o cursor para desenhar o trace
    }
    /** Chegou ao fim do texto? */
    eof() {
        return this.pos >= this.src.length;
    }
    /**
     * Espia um caractere SEM consumir.
     * Use para escolher entre alternativas pelo primeiro caractere (num switch).
     * @param k quantos caracteres à frente (0 = o próximo)
     * @returns o caractere, ou '' (string vazia) depois do fim do texto
     */
    peek(k = 0) {
        return this.src[this.pos + k] ?? '';
    }
    /**
     * Consome e devolve o próximo caractere, sem conferir qual é.
     * Use quando um check/peek anterior já garantiu que o caractere serve.
     * @throws ParseError se já estiver no fim do texto
     */
    next() {
        if (this.eof())
            this.error(__scPt() ? 'fim inesperado da entrada' : 'unexpected end of input');
        return this.src[this.pos++];
    }
    /**
     * Testa se `p` casa na posição atual, SEM consumir.
     * Use quando OUTRA função vai consumir: condição de laço `{ A }` e de alternativa `A | B`.
     * Se ninguém consumir depois, o cursor não anda.
     * @returns o texto que casaria, ou null
     * @example while (s.check(/[0-9]/)) s.next();
     */
    check(p) {
        return this.#casa(p);
    }
    /**
     * Se `p` casa na posição atual, consome e devolve o texto casado.
     * Use em partes OPCIONAIS que você mesmo consome: `[ "x" ]` e separadores `{ "," A }`.
     * Se não casa, devolve null e não mexe em nada. Ideal para partes opcionais.
     * @example if (s.match('-')) negativo = true;
     */
    match(p) {
        const m = this.#casa(p);
        if (m !== null)
            this.pos += m.length;
        return m;
    }
    /**
     * Como `match`, mas obrigatório: se `p` não casar, lança ParseError na posição atual.
     * Use em todo símbolo OBRIGATÓRIO da gramática: o ")" que fecha, o ":" da hora, o ";" final.
     * @param what descrição para a mensagem de erro, por exemplo 'um dígito'
     * @returns o texto consumido
     * @example const n = Number(s.expect(/[0-9]+/, 'um número'));
     */
    expect(p, what) {
        const m = this.match(p);
        if (m === null)
            this.error((__scPt() ? 'esperava ' : 'expected ') + (what ?? mostra(p)) + (__scPt() ? ', encontrou ' : ', got ') + descreve(this.peek()));
        return m;
    }
    /** Pula espaços, tabs e quebras de linha. */
    skipWs() {
        while (!this.eof() && ' \t\n\r'.includes(this.peek()))
            this.pos++;
    }
    /**
     * Exige que o texto tenha acabado.
     * @throws ParseError se ainda sobrar algum caractere
     */
    expectEnd() {
        if (!this.eof())
            this.error((__scPt() ? 'esperava fim da entrada, encontrou ' : 'expected end of input, got ') + descreve(this.peek()));
    }
    /**
     * Lança um ParseError. Nunca retorna.
     * @param msg a mensagem
     * @param pos onde (padrão: a posição atual)
     */
    error(msg, pos = this.pos) {
        throw new ParseError(msg, pos);
    }
    /** Casa `p` exatamente em `pos` e devolve o texto casado, ou null. */
    #casa(p) {
        if (typeof p === 'string') {
            return p !== '' && this.src.startsWith(p, this.pos) ? p : null;
        }
        if (!(p instanceof RegExp))
            throw new TypeError(__scPt() ? 'use uma string ou uma RegExp' : 'use a string or a RegExp');
        // A flag 'y' (sticky) faz a RegExp casar EXATAMENTE em lastIndex,
        // em vez de procurar mais adiante no texto como faria normalmente.
        const re = grudenta(p);
        re.lastIndex = this.pos;
        const m = re.exec(this.src);
        return m ? m[0] : null;
    }
    /** @internal Início do trecho atual, para a árvore de chamadas. */
    __a() { return this.pos; }
    /** @internal Fim do trecho consumido, para a árvore de chamadas. */
    __b() { return this.pos; }
}
/**
 * Cursor sobre uma lista de tokens (a saída do seu lexer). É a mesma ideia do
 * Scanner, só que compara por tipo e valor de token em vez de caracteres.
 *
 * @example
 * const ts = new TokenStream(lex(src), src);
 * ts.match('op', '+');   // o token, se for o operador +, ou null
 * ts.expect('ident');    // qualquer token do tipo 'ident', ou ParseError
 */
class TokenStream {
    /** Todos os tokens. */
    tokens;
    /** O texto original (opcional), usado para apontar o fim nas mensagens. */
    src;
    /** Índice do próximo token. Pode ser atribuído, para voltar atrás. */
    pos = 0;
    /** Posição no texto que representa o fim da entrada. */
    eofPos;
    /** @internal */
    __id;
    /**
     * @param tokens a lista produzida pelo lexer
     * @param src o texto original, para o erro de fim apontar a posição certa
     */
    constructor(tokens, src) {
        this.tokens = tokens || [];
        this.src = src;
        const last = this.tokens[this.tokens.length - 1];
        this.eofPos = src != null ? String(src).length : last ? last.end : 0;
        this.__id = __track(this);
    }
    /** Acabaram os tokens? */
    eof() {
        return this.pos >= this.tokens.length;
    }
    /**
     * Espia um token SEM consumir.
     * @param k quantos tokens à frente (0 = o próximo)
     * @returns o token, ou um token `{ type: 'eof' }` depois do fim
     */
    peek(k = 0) {
        return this.tokens[this.pos + k] ?? { type: 'eof', value: null, start: this.eofPos, end: this.eofPos };
    }
    /**
     * Consome e devolve o próximo token.
     * @throws ParseError se não houver mais tokens
     */
    next() {
        if (this.eof())
            this.error(__scPt() ? 'fim inesperado da entrada' : 'unexpected end of input');
        return this.tokens[this.pos++];
    }
    /**
     * O próximo token é do tipo `type` (e, se informado, tem o valor `value`)? Não consome.
     * Use quando outra função vai consumir, como em `if (ts.check('kw', 'if')) return se();`.
     * @returns o token, ou null
     */
    check(type, value) {
        const t = this.peek();
        return t.type === type && (value === undefined || t.value === value) ? t : null;
    }
    /**
     * Se o próximo token combina, consome e devolve; senão devolve null sem mexer em nada.
     * Use em partes opcionais e separadores.
     * @example while (ts.match('op', ',')) args.push(expr());
     */
    match(type, value) {
        const t = this.check(type, value);
        if (t)
            this.pos++;
        return t;
    }
    /**
     * Como `match`, mas obrigatório. Use em todo token obrigatório da gramática.
     * @throws ParseError no início do token atual se não combinar
     */
    expect(type, value) {
        const t = this.match(type, value);
        if (!t)
            this.error((__scPt() ? 'esperava ' : 'expected ') + (value !== undefined ? JSON.stringify(value) : type) + (__scPt() ? ', encontrou ' : ', got ') + descreveToken(this.peek()));
        return t;
    }
    /**
     * Exige que os tokens tenham acabado.
     * @throws ParseError se ainda sobrar algum token
     */
    expectEnd() {
        if (!this.eof())
            this.error((__scPt() ? 'esperava fim da entrada, encontrou ' : 'expected end of input, got ') + descreveToken(this.peek()));
    }
    /**
     * Lança um ParseError. Nunca retorna.
     * @param msg a mensagem
     * @param at o token a apontar (padrão: o atual) ou uma posição no texto
     */
    error(msg, at = this.peek()) {
        const pos = typeof at === 'number' ? at : at && typeof at.start === 'number' ? at.start : this.__a();
        throw new ParseError(msg, pos);
    }
    /** @internal Início do trecho atual, no texto original. */
    __a() {
        const t = this.tokens[this.pos];
        return t ? t.start : this.eofPos;
    }
    /** @internal Fim do último token consumido, no texto original. */
    __b() {
        const t = this.tokens[this.pos - 1];
        return this.pos > 0 && t ? t.end : 0;
    }
}
/* ---------- auxiliares para as mensagens de erro ---------- */
/** @internal Cópias "grudentas" (flag y) de cada RegExp, criadas uma vez só. */
const cacheGrudentas = new WeakMap();
/** @internal */
function grudenta(p) {
    let re = cacheGrudentas.get(p);
    if (!re) {
        re = new RegExp(p.source, p.flags.replace(/[gy]/g, '') + 'y');
        cacheGrudentas.set(p, re);
    }
    return re;
}
/** @internal Como um padrão aparece na mensagem: "x" ou /x/. */
function mostra(p) {
    return typeof p === 'string' ? JSON.stringify(p) : String(p);
}
function __scPt() {
    return typeof __LANG !== 'undefined' && __LANG === 'pt';
}
/** @internal Como um caractere aparece na mensagem. */
function descreve(c) {
    return c === '' ? (__scPt() ? 'fim da entrada' : 'end of input') : JSON.stringify(c);
}
/** @internal Como um token aparece na mensagem. */
function descreveToken(t) {
    return !t || t.type === 'eof' ? (__scPt() ? 'fim da entrada' : 'end of input') : t.type + ' ' + JSON.stringify(t.value);
}
