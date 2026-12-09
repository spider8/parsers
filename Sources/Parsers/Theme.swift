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
            .font(Theme.label())
            .tracking(1.2)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}
