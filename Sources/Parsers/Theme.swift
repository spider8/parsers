import SwiftUI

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
}

/// Cores e tipos tirados do protótipo "Parsers e SQL — apps nativos de macOS".
enum Theme {
    static let text = Color(hex: 0xECECEE)
    static let prose = Color(hex: 0xE4E4E6)
    static let secondary = Color(hex: 0x98989D)
    static let tertiary = Color(hex: 0x6E6E73)
    static let link = Color(hex: 0x6AA5FF)
    static let codeBackground = Color(hex: 0x2E2E30)
    static let panel = Color(hex: 0x232325)
    static let panelRaised = Color(hex: 0x2A2A2D)
    static let hairline = Color.white.opacity(0.08)
    static let pass = Color(hex: 0x5BC98A)
    /// O verde das marcas de lido e da barra de progresso do protótipo.
    static let readMark = Color(hex: 0x2F9E4C)
    static let fail = Color(hex: 0xF0716B)
    static let warn = Color(hex: 0xF2B15C)

    /// Cartões sobre o fundo da janela, no raio das Boas-vindas e do macOS 26.
    static let cardRadius: CGFloat = 14
    /// Blocos dentro do texto ou de um cartão: código, editor, avisos.
    static let insetRadius: CGFloat = 10

    static let serif = Font.system(size: 15, design: .serif)
    /// Título de página e de seção na fonte do sistema, como no app de referência; a serifa
    /// fica para o texto corrido.
    static let pageTitle = Font.system(size: 32, weight: .bold)
    static let sectionTitle = Font.system(size: 21, weight: .bold)

    /// Coluna de leitura e largura da página, onde cartões e figuras saem da coluna.
    static let measure: CGFloat = 620
    static let pageWidth: CGFloat = 800
    static let mono = Font.system(size: 12, design: .monospaced)

    /// Rótulo em caixa alta e monoespaçado ("TOKENS", "PASSO A PASSO").
    static func label(_ size: CGFloat = 10) -> Font {
        .system(size: size, weight: .semibold, design: .monospaced)
    }
}

extension View {
    /// O cartão das telas: painel, cantos de cartão e contorno fino.
    func card() -> some View {
        background(Theme.panel, in: .rect(cornerRadius: Theme.cardRadius))
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline))
    }
}

/// Cor de cada categoria de token, iguais às das fichas do protótipo.
enum TokenPalette {
    static let number = Color(hex: 0xF2B15C)
    static let op = Color(hex: 0xF681B4)
    static let identifier = Color(hex: 0x86AEFF)
    static let punctuation = Color(hex: 0xA9B2C4)
    static let nonterminal = Color(hex: 0x58D3C4)
    static let keyword = Color(hex: 0xBEA4FF)
    static let string = Color(hex: 0x8FD49A)
}

struct LabelText: View {
    let text: String
    var color: Color = Theme.secondary

    init(_ text: String, color: Color = Theme.secondary) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10.5, weight: .semibold))
            .tracking(0.9)
            .foregroundStyle(color)
            .lineLimit(1)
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
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.1)
            .foregroundStyle(color)
    }
}

/// O índice "Nesta página" do painel de leitura.
struct PageOutline: View {
    let title: String
    let entries: [(title: String, anchor: String)]
    let go: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            LabelText("Nesta página")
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
