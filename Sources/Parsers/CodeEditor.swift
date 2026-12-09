import AppKit
import ParsersCore
import SwiftUI

@MainActor
enum CodePalette {
    static func color(_ kind: HighlightKind) -> NSColor {
        switch kind {
        case .keyword: NSColor(TokenPalette.keyword)
        case .type: NSColor(TokenPalette.nonterminal)
        case .function: NSColor(TokenPalette.identifier)
        case .string, .terminal: NSColor(TokenPalette.string)
        case .number: NSColor(TokenPalette.number)
        case .comment: NSColor(Theme.tertiary)
        case .regex, .op: NSColor(TokenPalette.op)
        case .punctuation: NSColor(TokenPalette.punctuation)
        case .ruleName: NSColor(TokenPalette.keyword)
        case .nonterminal: NSColor(TokenPalette.nonterminal)
        case .key: NSColor(TokenPalette.identifier)
        }
    }

    static let text = NSColor(Theme.text)
    static let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)

    /// Texto colorido para mostrar código fora do editor (soluções, valores).
    static func attributed(_ code: String, spans: [HighlightSpan], size: CGFloat = 12) -> AttributedString {
        let ns = NSMutableAttributedString(string: code, attributes: [
            .foregroundColor: text,
            .font: NSFont.monospacedSystemFont(ofSize: size, weight: .regular),
        ])
        for span in spans where NSMaxRange(span.range) <= ns.length {
            ns.addAttribute(.foregroundColor, value: color(span.kind), range: span.range)
        }
        return (try? AttributedString(ns, including: \.appKit)) ?? AttributedString(code)
    }
}

enum CodeLanguage {
    case typeScript, ebnf

    func spans(_ text: String) -> [HighlightSpan] {
        switch self {
        case .typeScript: Highlighter.typeScript(text)
        case .ebnf: Highlighter.ebnf(text)
        }
    }
}

/// Uma marca numa linha do editor: erro de compilação, linha que lançou a exceção.
struct LineMark: Equatable {
    let line: Int
    let message: String
}

struct CodeEditor: NSViewRepresentable {
    @Binding var text: String
    var language: CodeLanguage = .typeScript
    var marks: [LineMark] = []
    /// Linha a destacar, por exemplo a que fez a chamada selecionada no trace.
    var focusLine: Int?
    var editable = true
    /// Muda quando alguém pede para levar o cursor até uma linha.
    var revealLine: Int?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true

        let tv = scroll.documentView as! NSTextView
        let editor = EditorTextView(frame: tv.frame, textContainer: tv.textContainer)
        editor.autoresizingMask = tv.autoresizingMask
        editor.minSize = tv.minSize
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = true
        editor.textContainer?.widthTracksTextView = false
        editor.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.font = CodePalette.font
        editor.textColor = CodePalette.text
        editor.backgroundColor = .clear
        editor.drawsBackground = false
        editor.insertionPointColor = NSColor(Theme.link)
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.smartInsertDeleteEnabled = false
        editor.allowsUndo = true
        editor.usesFindBar = true
        editor.isIncrementalSearchingEnabled = true
        editor.textContainerInset = NSSize(width: 6, height: 10)
        editor.typingAttributes = [.font: CodePalette.font, .foregroundColor: CodePalette.text]
        editor.delegate = context.coordinator
        scroll.documentView = editor

        // A margem fica ao lado da rolagem, e não como NSRulerView: no macOS 26 a régua vertical
        // ganha uma borda rígida que o sistema estica até o topo da janela, um fio por cima de tudo.
        let gutter = LineNumberGutter(textView: editor)
        let container = NSView()
        for view in [gutter, scroll] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(view)
        }
        NSLayoutConstraint.activate([
            gutter.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            gutter.topAnchor.constraint(equalTo: container.topAnchor),
            gutter.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            gutter.widthAnchor.constraint(equalToConstant: LineNumberGutter.width),
            scroll.leadingAnchor.constraint(equalTo: gutter.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: container.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        scroll.contentView.postsBoundsChangedNotifications = true
        gutter.observe(scroll.contentView)

        context.coordinator.textView = editor
        context.coordinator.ruler = gutter
        editor.string = text
        context.coordinator.rehighlight()
        return container
    }

    func updateNSView(_ container: NSView, context: Context) {
        let c = context.coordinator
        c.parent = self
        guard let tv = c.textView else { return }
        tv.isEditable = editable
        if tv.string != text {
            // Como uma edição, e não `tv.string = …`: assim "Recomeçar" e "Carregar no editor"
            // entram no desfazer e ⌘Z devolve o código de antes.
            let caret = tv.selectedRange().location
            let all = NSRange(location: 0, length: (tv.string as NSString).length)
            if tv.shouldChangeText(in: all, replacementString: text) {
                tv.replaceCharacters(in: all, with: text)
                tv.didChangeText()
            } else {
                tv.string = text
                c.rehighlight()
            }
            tv.setSelectedRange(NSRange(location: min(caret, (text as NSString).length), length: 0))
        }
        if c.appliedMarks != marks || c.appliedFocus != focusLine {
            c.appliedMarks = marks
            c.appliedFocus = focusLine
            c.paintLines()
        }
        if let line = revealLine, c.revealed != line {
            c.revealed = line
            c.reveal(line: line)
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditor
        weak var textView: EditorTextView?
        weak var ruler: LineNumberGutter?
        var appliedMarks: [LineMark] = []
        var appliedFocus: Int?
        var revealed: Int?

        init(_ parent: CodeEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let tv = textView else { return }
            parent.text = tv.string
            rehighlight()
        }

        func rehighlight() {
            guard let tv = textView, let storage = tv.textStorage else { return }
            let full = NSRange(location: 0, length: storage.length)
            storage.beginEditing()
            storage.setAttributes([.font: CodePalette.font, .foregroundColor: CodePalette.text], range: full)
            for span in parent.language.spans(tv.string) where NSMaxRange(span.range) <= storage.length {
                storage.addAttribute(.foregroundColor, value: CodePalette.color(span.kind), range: span.range)
                if span.kind == .comment {
                    storage.addAttribute(.font, value: NSFontManager.shared.convert(CodePalette.font, toHaveTrait: .italicFontMask), range: span.range)
                }
            }
            storage.endEditing()
            paintLines()
            ruler?.needsDisplay = true
        }

        /// Fundo nas linhas marcadas, como atributo temporário: não entra no desfazer.
        func paintLines() {
            guard let tv = textView, let lm = tv.layoutManager else { return }
            let ns = tv.string as NSString
            lm.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: ns.length))
            for mark in parent.marks {
                if let r = ns.rangeOfLine(mark.line) {
                    lm.addTemporaryAttribute(.backgroundColor, value: NSColor(Theme.failWash), forCharacterRange: r)
                }
            }
            if let line = parent.focusLine, let r = ns.rangeOfLine(line) {
                lm.addTemporaryAttribute(.backgroundColor, value: NSColor(Theme.linkWash), forCharacterRange: r)
            }
            ruler?.marks = Dictionary(parent.marks.map { ($0.line, $0.message) }, uniquingKeysWith: { a, _ in a })
            ruler?.focusLine = parent.focusLine
            ruler?.needsDisplay = true
        }

        func reveal(line: Int) {
            guard let tv = textView, let r = (tv.string as NSString).rangeOfLine(line) else { return }
            tv.window?.makeFirstResponder(tv)
            tv.setSelectedRange(NSRange(location: r.location, length: 0))
            tv.scrollRangeToVisible(r)
            tv.showFindIndicator(for: r)
        }
    }
}

extension NSString {
    /// Faixa da linha `line` (contando de 1), sem a quebra de linha.
    func rangeOfLine(_ line: Int) -> NSRange? {
        guard line >= 1 else { return nil }
        var current = 1
        var location = 0
        while current < line {
            let r = range(of: "\n", options: [], range: NSRange(location: location, length: length - location))
            if r.location == NSNotFound { return nil }
            location = r.location + 1
            current += 1
        }
        let end = range(of: "\n", options: [], range: NSRange(location: location, length: length - location))
        let stop = end.location == NSNotFound ? length : end.location
        return NSRange(location: location, length: stop - location)
    }
}

/// NSTextView com a edição de código que se espera: Tab vira dois espaços, Enter mantém a
/// indentação e "}" volta um nível.
final class EditorTextView: NSTextView {
    private let indent = "  "

    override func insertTab(_ sender: Any?) {
        if selectedRange().length > 0 { shiftLines(by: 1) } else { insertText(indent, replacementRange: selectedRange()) }
    }

    override func insertBacktab(_ sender: Any?) { shiftLines(by: -1) }

    override func insertNewline(_ sender: Any?) {
        let ns = string as NSString
        let caret = selectedRange().location
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let before = ns.substring(with: NSRange(location: lineRange.location, length: caret - lineRange.location))
        var leading = String(before.prefix { $0 == " " || $0 == "\t" })
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        if trimmed.hasSuffix("{") || trimmed.hasSuffix("(") || trimmed.hasSuffix("[") {
            leading += indent
            let after = caret < ns.length ? ns.substring(with: NSRange(location: caret, length: 1)) : ""
            if ["}", ")", "]"].contains(after) {
                let closing = String(leading.dropLast(indent.count))
                insertText("\n" + leading + "\n" + closing, replacementRange: selectedRange())
                setSelectedRange(NSRange(location: caret + 1 + (leading as NSString).length, length: 0))
                return
            }
        }
        insertText("\n" + leading, replacementRange: selectedRange())
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        if let s = insertString as? String, ["}", ")", "]"].contains(s) {
            let ns = string as NSString
            let caret = selectedRange().location
            let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
            let before = ns.substring(with: NSRange(location: lineRange.location, length: caret - lineRange.location))
            if !before.isEmpty, before.allSatisfy({ $0 == " " }), before.count >= indent.count {
                let r = NSRange(location: caret - indent.count, length: indent.count)
                super.insertText(s, replacementRange: NSRange(location: r.location, length: r.length + selectedRange().length))
                return
            }
        }
        super.insertText(insertString, replacementRange: replacementRange)
    }

    /// ⌘/ comenta ou descomenta as linhas selecionadas.
    @objc func toggleComment(_ sender: Any?) {
        let ns = string as NSString
        let lines = ns.lineRange(for: selectedRange())
        let block = ns.substring(with: lines)
        var parts = block.components(separatedBy: "\n")
        let hasTrailingNewline = parts.last == ""
        if hasTrailingNewline { parts.removeLast() }
        let allCommented = parts.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
        let changed = parts.map { line -> String in
            if line.trimmingCharacters(in: .whitespaces).isEmpty { return line }
            if allCommented {
                guard let r = line.range(of: "// ") ?? line.range(of: "//") else { return line }
                return line.replacingCharacters(in: r, with: "")
            }
            let lead = line.prefix { $0 == " " }
            return lead + "// " + line.dropFirst(lead.count)
        }
        let result = changed.joined(separator: "\n") + (hasTrailingNewline ? "\n" : "")
        if shouldChangeText(in: lines, replacementString: result) {
            replaceCharacters(in: lines, with: result)
            didChangeText()
            setSelectedRange(NSRange(location: lines.location, length: (result as NSString).length - (hasTrailingNewline ? 1 : 0)))
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, event.charactersIgnoringModifiers == "/" {
            toggleComment(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    private func shiftLines(by delta: Int) {
        let ns = string as NSString
        let lines = ns.lineRange(for: selectedRange())
        let block = ns.substring(with: lines)
        var parts = block.components(separatedBy: "\n")
        let hasTrailingNewline = parts.last == ""
        if hasTrailingNewline { parts.removeLast() }
        let changed = parts.map { line -> String in
            if delta > 0 { return line.isEmpty ? line : indent + line }
            let remove = min(indent.count, line.prefix { $0 == " " }.count)
            return String(line.dropFirst(remove))
        }
        let result = changed.joined(separator: "\n") + (hasTrailingNewline ? "\n" : "")
        if shouldChangeText(in: lines, replacementString: result) {
            replaceCharacters(in: lines, with: result)
            didChangeText()
            setSelectedRange(NSRange(location: lines.location, length: (result as NSString).length))
        }
    }
}

/// Números de linha na margem, com as linhas de erro em vermelho.
final class LineNumberGutter: NSView {
    static let width: CGFloat = 40

    weak var textView: NSTextView?
    var marks: [Int: String] = [:]
    var focusLine: Int?

    init(textView: NSTextView) {
        self.textView = textView
        super.init(frame: .zero)
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSText.didChangeNotification, object: textView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    /// Redesenha quando o texto rola.
    func observe(_ clip: NSClipView) {
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.boundsDidChangeNotification, object: clip)
    }

    @objc private func redraw() { needsDisplay = true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    // Mesma orientação do NSTextView, para as posições das linhas valerem direto.
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        let ns = tv.string as NSString
        let visible = tv.visibleRect
        let glyphs = lm.glyphRange(forBoundingRect: visible, in: tc)
        let chars = lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)

        // Número da primeira linha visível.
        var line = 1
        if chars.location > 0 {
            let prefix = ns.substring(to: chars.location)
            line = prefix.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        let (normal, marked, focused) = (NSColor(Theme.tertiary), NSColor(Theme.fail), NSColor(Theme.link))
        var index = chars.location
        let y0 = convert(NSPoint.zero, from: tv).y + tv.textContainerInset.height

        func draw(_ n: Int, at rectY: CGFloat, height: CGFloat) {
            let color = marks[n] != nil ? marked : n == focusLine ? focused : normal
            let label = NSAttributedString(string: "\(n)", attributes: [.font: font, .foregroundColor: color])
            let size = label.size()
            label.draw(at: NSPoint(x: bounds.width - size.width - 8, y: y0 + rectY + (height - size.height) / 2))
            if marks[n] != nil {
                marked.setFill()
                NSBezierPath(ovalIn: NSRect(x: 4, y: y0 + rectY + height / 2 - 3, width: 6, height: 6)).fill()
            }
        }

        while index < NSMaxRange(chars) {
            let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
            let glyph = lm.glyphIndexForCharacter(at: lineRange.location)
            let frag = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            draw(line, at: frag.minY, height: frag.height)
            index = NSMaxRange(lineRange)
            line += 1
        }
        // Linha vazia no fim do texto.
        if ns.length == 0 || ns.hasSuffix("\n") {
            let frag = lm.extraLineFragmentRect
            if frag.height > 0 { draw(line, at: frag.minY, height: frag.height) }
        }
    }
}
