import ParsersCore
import SwiftUI

/// Mostra os blocos de RichText com a tipografia do painel de leitura: serifa para o texto,
/// monoespaçada para código.
struct RichTextView: View {
    let blocks: [RichBlock]
    var size: CGFloat = 15
    var color: Color = Theme.prose
    /// Serifa no texto corrido; a fonte do sistema em legendas e notas de interface.
    var design: Font.Design = .serif

    init(html: String, size: CGFloat = 15, color: Color = Theme.prose, design: Font.Design = .serif) {
        blocks = RichText.parse(html)
        self.size = size
        self.color = color
        self.design = design
    }

    init(blocks: [RichBlock], size: CGFloat = 15, color: Color = Theme.prose, design: Font.Design = .serif) {
        self.blocks = blocks
        self.size = size
        self.color = color
        self.design = design
    }

    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .paragraph(let runs):
                    Text(Self.attributed(runs, size: size, design: design))
                        .foregroundStyle(color)
                        .lineSpacing(size * 0.3)
                        .fixedSize(horizontal: false, vertical: true)
                case .heading(let runs, _):
                    Text(Self.attributed(runs, size: size + 2, design: design))
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.text)
                        .padding(.top, 6)
                case .list(let items):
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•").foregroundStyle(Theme.secondary)
                                Text(Self.attributed(item, size: size, design: design))
                                    .foregroundStyle(color)
                                    .lineSpacing(size * 0.3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                case .code(let code):
                    CodeBlock(code: code)
                }
            }
        }
        .textSelection(.enabled)
    }

    static func attributed(_ runs: [RichInline], size: CGFloat, design: Font.Design = .serif) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            switch run {
            case .text(let s, let bold, let italic):
                var a = AttributedString(s)
                var font = Font.system(size: size, design: design)
                if bold { font = font.weight(.semibold) }
                if italic { font = font.italic() }
                a.font = font
                out += a
            case .code(let s):
                var a = AttributedString(s.replacingOccurrences(of: " ", with: "\u{00A0}"))
                a.font = .system(size: size * 0.84, design: .monospaced)
                // Translúcido para servir tanto no fundo escuro do conteúdo quanto no vidro do painel.
                a.backgroundColor = Color.white.opacity(0.1)
                a.foregroundColor = Theme.text
                out += a
            case .link(let s, let url):
                var a = AttributedString(s)
                a.font = .system(size: size, design: design)
                a.link = URL(string: url)
                a.foregroundColor = Theme.link
                a.underlineStyle = .single
                out += a
            }
        }
        return out
    }
}

/// Código só para leitura, com realce.
struct CodeBlock: View {
    let code: String
    let spans: [HighlightSpan]
    var size: CGFloat = 12

    init(code: String, language: CodeLanguage = .typeScript, size: CGFloat = 12) {
        self.code = code
        spans = language.spans(code)
        self.size = size
    }

    init(snippet: CodeSnippet, size: CGFloat = 12) {
        code = snippet.text
        spans = snippet.spans
        self.size = size
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(CodePalette.attributed(code, spans: spans, size: size))
                .textSelection(.enabled)
                .fixedSize()
                .padding(12)
        }
        .background(Theme.codeBackground.opacity(0.6), in: .rect(cornerRadius: Theme.insetRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
    }
}
