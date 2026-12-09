/** Um token produzido pelo seu lexer. */
interface Token {
    /** Categoria do token: 'num', 'ident', 'op', 'kw', 'str'... quem escolhe é você. */
    type: string;
    /** O valor: o número já convertido, o nome, o operador... */
    value: any;
    /** Índice do primeiro caractere do token no texto original. */
    start: number;
    /** Índice logo depois do último caractere do token. */
    end: number;
}
/** O que check, match e expect aceitam: um texto literal ou uma RegExp. */
type Pattern = string | RegExp;
/**
 * Erro de análise. É o ÚNICO erro que conta como "rejeitar a entrada" nos testes;
 * qualquer outro (TypeError, RangeError...) aparece como bug do parser.
 *
 * @example throw new ParseError('esperava um dígito', s.pos)
 */
declare class ParseError extends Error {
    /** Índice no texto onde o problema foi encontrado. */
    pos: number | undefined;
    /**
     * @param message o que deu errado
     * @param pos onde deu errado; se omitido, usa a posição do último cursor criado
     */
    constructor(message: string, pos?: number);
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
declare class Scanner {
    #private;
    /** O texto completo sendo analisado. */
    readonly src: string;
    /** Índice do próximo caractere a ler. Pode ser lido e também atribuído, para voltar atrás. */
    pos: number;
    /** @param src o texto a analisar */
    constructor(src: string);
    /** Chegou ao fim do texto? */
    eof(): boolean;
    /**
     * Espia um caractere SEM consumir.
     * Use para escolher entre alternativas pelo primeiro caractere (num switch).
     * @param k quantos caracteres à frente (0 = o próximo)
     * @returns o caractere, ou '' (string vazia) depois do fim do texto
     */
    peek(k?: number): string;
    /**
     * Consome e devolve o próximo caractere, sem conferir qual é.
     * Use quando um check/peek anterior já garantiu que o caractere serve.
     * @throws ParseError se já estiver no fim do texto
     */
    next(): string;
    /**
     * Testa se `p` casa na posição atual, SEM consumir.
     * Use quando OUTRA função vai consumir: condição de laço `{ A }` e de alternativa `A | B`.
     * Se ninguém consumir depois, o cursor não anda.
     * @returns o texto que casaria, ou null
     * @example while (s.check(/[0-9]/)) s.next();
     */
    check(p: Pattern): string | null;
    /**
     * Se `p` casa na posição atual, consome e devolve o texto casado.
     * Use em partes OPCIONAIS que você mesmo consome: `[ "x" ]` e separadores `{ "," A }`.
     * Se não casa, devolve null e não mexe em nada. Ideal para partes opcionais.
     * @example if (s.match('-')) negativo = true;
     */
    match(p: Pattern): string | null;
    /**
     * Como `match`, mas obrigatório: se `p` não casar, lança ParseError na posição atual.
     * Use em todo símbolo OBRIGATÓRIO da gramática: o ")" que fecha, o ":" da hora, o ";" final.
     * @param what descrição para a mensagem de erro, por exemplo 'um dígito'
     * @returns o texto consumido
     * @example const n = Number(s.expect(/[0-9]+/, 'um número'));
     */
    expect(p: Pattern, what?: string): string;
    /** Pula espaços, tabs e quebras de linha. */
    skipWs(): void;
    /**
     * Exige que o texto tenha acabado.
     * @throws ParseError se ainda sobrar algum caractere
     */
    expectEnd(): void;
    /**
     * Lança um ParseError. Nunca retorna.
     * @param msg a mensagem
     * @param pos onde (padrão: a posição atual)
     */
    error(msg: string, pos?: number): never;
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
declare class TokenStream {
    /** Todos os tokens. */
    readonly tokens: Token[];
    /** O texto original (opcional), usado para apontar o fim nas mensagens. */
    readonly src: string | undefined;
    /** Índice do próximo token. Pode ser atribuído, para voltar atrás. */
    pos: number;
    /** Posição no texto que representa o fim da entrada. */
    readonly eofPos: number;
    /**
     * @param tokens a lista produzida pelo lexer
     * @param src o texto original, para o erro de fim apontar a posição certa
     */
    constructor(tokens: Token[], src?: string);
    /** Acabaram os tokens? */
    eof(): boolean;
    /**
     * Espia um token SEM consumir.
     * @param k quantos tokens à frente (0 = o próximo)
     * @returns o token, ou um token `{ type: 'eof' }` depois do fim
     */
    peek(k?: number): Token;
    /**
     * Consome e devolve o próximo token.
     * @throws ParseError se não houver mais tokens
     */
    next(): Token;
    /**
     * O próximo token é do tipo `type` (e, se informado, tem o valor `value`)? Não consome.
     * Use quando outra função vai consumir, como em `if (ts.check('kw', 'if')) return se();`.
     * @returns o token, ou null
     */
    check(type: string, value?: any): Token | null;
    /**
     * Se o próximo token combina, consome e devolve; senão devolve null sem mexer em nada.
     * Use em partes opcionais e separadores.
     * @example while (ts.match('op', ',')) args.push(expr());
     */
    match(type: string, value?: any): Token | null;
    /**
     * Como `match`, mas obrigatório. Use em todo token obrigatório da gramática.
     * @throws ParseError no início do token atual se não combinar
     */
    expect(type: string, value?: any): Token;
    /**
     * Exige que os tokens tenham acabado.
     * @throws ParseError se ainda sobrar algum token
     */
    expectEnd(): void;
    /**
     * Lança um ParseError. Nunca retorna.
     * @param msg a mensagem
     * @param at o token a apontar (padrão: o atual) ou uma posição no texto
     */
    error(msg: string, at?: Token | number): never;
}
