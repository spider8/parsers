import AppKit
import SwiftUI

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    /// Uma cor por aparência. Sem a versão de alto contraste, vale a comum.
    static func adaptive(dark: NSColor, light: NSColor, darkHC: NSColor? = nil, lightHC: NSColor? = nil) -> NSColor {
        NSColor(name: nil) { appearance in
            switch appearance.bestMatch(from: [.darkAqua, .aqua, .accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua]) {
            case .accessibilityHighContrastDarkAqua: darkHC ?? dark
            case .accessibilityHighContrastAqua: lightHC ?? light
            case .darkAqua: dark
            default: light
            }
        }
    }

    static func adaptive(dark: UInt32, light: UInt32, darkHC: UInt32? = nil, lightHC: UInt32? = nil) -> NSColor {
        adaptive(dark: NSColor(hex: dark), light: NSColor(hex: light),
                 darkHC: darkHC.map { NSColor(hex: $0) }, lightHC: lightHC.map { NSColor(hex: $0) })
    }

    /// Véu sobre o fundo: branco no escuro, preto no claro, mais forte com alto contraste.
    static func veil(_ alpha: CGFloat, highContrast: CGFloat) -> NSColor {
        adaptive(dark: NSColor(white: 1, alpha: alpha), light: NSColor(white: 0, alpha: alpha * 0.9),
                 darkHC: NSColor(white: 1, alpha: highContrast), lightHC: NSColor(white: 0, alpha: highContrast))
    }

    /// O contrário do véu: escurece nas duas aparências, para o que fica afundado num cartão.
    static func well(dark: CGFloat, light: CGFloat) -> NSColor {
        adaptive(dark: NSColor(white: 0, alpha: dark), light: NSColor(white: 0, alpha: light))
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    static func adaptive(dark: UInt32, light: UInt32, darkHC: UInt32? = nil, lightHC: UInt32? = nil) -> Color {
        Color(nsColor: .adaptive(dark: dark, light: light, darkHC: darkHC, lightHC: lightHC))
    }
}

/// Cores e tipos do Parsers. Cada cor tem versão clara, escura e de alto contraste; os textos
/// passam de 4,5:1 sobre o fundo da janela e sobre os cartões nas duas aparências.
enum Theme {
    static let text = Color.adaptive(dark: 0xECECEE, light: 0x1D1D1F, darkHC: 0xFFFFFF, lightHC: 0x000000)
    static let prose = Color.adaptive(dark: 0xE4E4E6, light: 0x2C2C2E, darkHC: 0xFFFFFF, lightHC: 0x000000)
    static let secondary = Color.adaptive(dark: 0xB0B0B5, light: 0x636366, darkHC: 0xD1D1D6, lightHC: 0x3A3A3C)
    /// Para o que acompanha um texto principal: separadores, números de linha, marcas vazias.
    /// Não passa de 4,5:1 sobre cartões: texto que informa algo vai em `secondary`.
    static let tertiary = Color.adaptive(dark: 0x98989D, light: 0x7A7A80, darkHC: 0xB0B0B5, lightHC: 0x545458)
    static let link = Color.adaptive(dark: 0x7DB2FF, light: 0x0058C7, darkHC: 0xA8CBFF, lightHC: 0x003F99)
    /// O azul do calc.gram no topo da barra lateral e do ícone do app.
    static let brand = Color(hex: 0x4A8CF7)
    /// Fundo opaco do editor de código e da margem de números.
    static let panel = Color.adaptive(dark: 0x1A1A1C, light: 0xFFFFFF)
    /// Fundos que podem cair no painel translúcido: um véu, e não uma cor opaca.
    static let fill = Color(nsColor: .veil(0.05, highContrast: 0.1))
    static let fillHover = Color(nsColor: .veil(0.09, highContrast: 0.18))
    static let hairline = Color(nsColor: .veil(0.08, highContrast: 0.35))
    static let inlineCode = Color(nsColor: .veil(0.09, highContrast: 0.16))
    /// Traço de diagramas: arestas de árvore, grades de tabela, contorno de ficha apagada.
    static let edge = Color.adaptive(dark: 0x445068, light: 0xA3ABBB, darkHC: 0x8590A8, lightHC: 0x5B6478)
    /// Linhas e setas das figuras do guia.
    static let figureLine = Color.adaptive(dark: 0xC3CAD8, light: 0x3C4350, darkHC: 0xFFFFFF, lightHC: 0x000000)
    /// Fundo opaco dos nós de árvore e das caixas de diagrama, por baixo do tom da categoria.
    static let node = Color.adaptive(dark: 0x141A26, light: 0xFFFFFF)
    /// Texto sobre um preenchimento na cor de `link`.
    static let onLink = Color.adaptive(dark: 0x0A0E16, light: 0xFFFFFF)
    /// Painel afundado dentro de um cartão: campo de entrada, bloco de código, subpainel.
    static let inset = Color(nsColor: .well(dark: 0.22, light: 0.04))
    static let pass = Color.adaptive(dark: 0x5BC98A, light: 0x1A7A43, darkHC: 0x7DDCA4, lightHC: 0x0F5C30)
    /// O selo de lido e a barra de progresso: verde cheio com a marca branca por cima.
    static let readMark = Color.adaptive(dark: 0x2F9E4C, light: 0x248A3D)
    static let fail = Color.adaptive(dark: 0xFF847D, light: 0xC4302B, darkHC: 0xFFA19B, lightHC: 0x9E1F1A)
    static let warn = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800, darkHC: 0xFFC97F, lightHC: 0x7A4500)
    /// Fundo das linhas marcadas no editor: a do erro e a da chamada escolhida no rastro.
    static let failWash = Color(nsColor: .adaptive(dark: NSColor(hex: 0xFF847D, alpha: 0.18), light: NSColor(hex: 0xC4302B, alpha: 0.12)))
    static let linkWash = Color(nsColor: .adaptive(dark: NSColor(hex: 0x7DB2FF, alpha: 0.2), light: NSColor(hex: 0x0058C7, alpha: 0.12)))

    /// Cartões sobre o fundo da janela, no raio das Boas-vindas e do macOS 26.
    static let cardRadius: CGFloat = 14
    /// Blocos dentro do texto ou de um cartão: código, editor, avisos, subpainéis.
    static let insetRadius: CGFloat = 10
    /// Fichas pequenas: tokens, nós de árvore, células de pilha.
    static let chipRadius: CGFloat = 5

    /// O menor corpo de texto do app: 10 pt é o mínimo do macOS.
    static let minimumSize: CGFloat = 10

    /// Corpo do texto corrido dos capítulos, em serifa.
    static let bodySize: CGFloat = 17
    /// Entrelinha extra e espaço entre parágrafos, em frações do corpo: a 17 pt dão linhas a
    /// cada 28 pt e parágrafos separados por pouco menos de uma linha.
    static let leading: CGFloat = 0.4
    static let paragraphGap: CGFloat = 1.1
    /// Título de página e de seção na fonte do sistema, como no app de referência; a serifa
    /// fica para o texto corrido.
    static let pageTitle = Font.system(size: 32, weight: .bold)
    static let sectionTitle = Font.system(size: 21, weight: .bold)
    /// Título das telas de trabalho (exercício, gramática).
    static let screenTitle = Font.system(size: 22, weight: .bold)
    /// Título de um cartão.
    static let cardTitle = Font.system(size: 13, weight: .semibold)

    /// Coluna de leitura (cerca de 70 caracteres por linha no corpo de 17 pt) e largura da
    /// página, onde cartões e figuras saem da coluna.
    static let measure: CGFloat = 600
    static let pageWidth: CGFloat = 800
    static let mono = Font.system(size: 12, design: .monospaced)

    /// Rótulo em caixa alta e monoespaçado ("TOKENS", "PASSO A PASSO").
    static func label(_ size: CGFloat = 10) -> Font {
        .system(size: max(size, minimumSize), weight: .semibold, design: .monospaced)
    }
}

extension View {
    /// Cartão do conteúdo: véu e fio de borda, sem vidro (o vidro fica para a camada de controles).
    func card(radius: CGFloat = Theme.cardRadius, fill: Color = Theme.fill) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill, in: shape).overlay(shape.strokeBorder(Theme.hairline))
    }

    /// Bloco afundado dentro de um cartão ou do texto.
    func inset(radius: CGFloat = Theme.insetRadius) -> some View {
        background(Theme.inset, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Aviso tingido (erro, dica, destaque): preenchimento leve na cor, no raio dos blocos.
    func tinted(_ color: Color, radius: CGFloat = Theme.insetRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(color.opacity(0.1), in: shape).overlay(shape.strokeBorder(color.opacity(0.35)))
    }
}

/// Cor de cada categoria de token: as do protótipo no escuro, e uma versão para o fundo claro.
enum TokenPalette {
    static let number = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800)
    static let op = Color.adaptive(dark: 0xF681B4, light: 0xB0336B)
    static let identifier = Color.adaptive(dark: 0x86AEFF, light: 0x1F5FBF)
    static let punctuation = Color.adaptive(dark: 0xA9B2C4, light: 0x5B6478)
    static let nonterminal = Color.adaptive(dark: 0x58D3C4, light: 0x0B7A6E)
    static let keyword = Color.adaptive(dark: 0xBEA4FF, light: 0x7B3FC4)
    static let string = Color.adaptive(dark: 0x8FD49A, light: 0x2E7D32)
}

struct LabelText: View {
    let text: String
    var color: Color = Theme.secondary
    var lines = 1

    init(_ text: String, color: Color = Theme.secondary, lines: Int = 1) {
        self.text = text
        self.color = color
        self.lines = lines
    }

    var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label())
            .tracking(1)
            .foregroundStyle(color)
            .lineLimit(lines)
    }
}

/// A linha pequena acima do título da página, na cor da seção.
struct Eyebrow: View {
    let text: String
    var color: Color = Theme.link

    init(_ text: String, color: Color = Theme.link) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label(11))
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

/// Pílula de estado ("● PRONTO", "● RESOLVIDO"). Fica no conteúdo, então leva um preenchimento
/// tingido, e não vidro.
struct StatusPill: View {
    let text: String
    var color: Color = Theme.secondary

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
                .textCase(.uppercase)
                .font(Theme.label())
                .tracking(1)
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .frame(height: 22)
        .background(color.opacity(0.14), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

/// Estado vazio no padrão do sistema: símbolo, título, uma frase curta.
struct EmptyState: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 22))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 2)
                .accessibilityHidden(true)
            Text(title).font(Theme.cardTitle).foregroundStyle(Theme.text)
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: 340)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The "On this page" outline in the reading panel.
struct PageOutline: View {
    @Environment(AppModel.self) private var app
    let title: String
    let entries: [(title: String, anchor: String)]
    let go: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            LabelText(app.l("On this page", "Nesta página"))
            entry(title, anchor: "top").fontWeight(.semibold).foregroundStyle(Theme.text)
            ForEach(entries, id: \.anchor) { entry($0.title, anchor: $0.anchor) }
        }
    }

    private func entry(_ text: String, anchor: String) -> some View {
        Button { go(anchor) } label: {
            Text(text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .font(.system(size: 13))
        .foregroundStyle(Theme.prose)
    }
}

/// O vidro do painel de leitura: deixa a área de trabalho aparecer por trás da janela, como as
/// barras laterais do sistema.
struct BehindWindowMaterial: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        view.material = material
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}
