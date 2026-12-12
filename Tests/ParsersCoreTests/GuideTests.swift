import AppKit
import Foundation
import Testing
@testable import ParsersCore

private func loadGuide(_ language: AppLanguage) -> Guide {
    try! Guide.load(from: ResourceLocator.directory(for: language))
}

@Test(arguments: AppLanguage.allCases)
func guideHasEveryChapter(_ language: AppLanguage) {
    let guide = loadGuide(language)
    let ids = guide.chapters.map(\.id)
    #expect(ids == [
        "conceito", "gramaticas", "familias", "descida-recursiva", "ll1", "pratt", "lr", "peg",
        "combinadores", "generalizados", "producao", "comparativo", "mundo-real", "glossario", "fontes",
    ])
    for chapter in guide.chapters {
        #expect(!chapter.title.isEmpty, "\(language):\(chapter.id)")
        #expect(!chapter.blocks.isEmpty, "\(language):\(chapter.id)")
    }
}

@Test(arguments: AppLanguage.allCases)
func guideProseUsesOnlyKnownMarkup(_ language: AppLanguage) {
    let guide = loadGuide(language)
    let tag = try! NSRegularExpression(pattern: "</?[a-z]+[ >]")
    for chapter in guide.chapters {
        for case .prose(let html, _) in chapter.blocks {
            let plain = RichText.plain(html)
            #expect(tag.firstMatch(in: plain, range: NSRange(plain.startIndex..., in: plain)) == nil, "\(language):\(chapter.id): \(plain.prefix(80))")
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func guideCodeKeepsItsHighlighting(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let rd = try #require(guide.chapter(id: "descida-recursiva"))
    let code = try #require(rd.blocks.compactMap { if case .code(let c) = $0 { c } else { nil } }.first)
    #expect(code.text.hasPrefix(language.pick("// Parser state", "// O estado do parser")))
    #expect(code.spans.first?.kind == .comment)
    #expect(code.spans.contains { $0.kind == .keyword })
    #expect(Set(guide.rdCode.keys) == ["expr", "term", "factor"])
}

@Test(arguments: AppLanguage.allCases)
func guideChapterFactsAndHeadings(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let pratt = try #require(guide.chapter(id: "pratt"))
    #expect(pratt.facts.map(\.term).contains(language.pick("Direction", "Direção")))
    let conceito = try #require(guide.chapter(id: "conceito"))
    #expect(conceito.headings.map(\.text).contains(language.pick("CST and AST", "CST e AST")))
}

@Test(arguments: AppLanguage.allCases)
func guideLinksBetweenChaptersStayInsideTheApp(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let familias = try #require(guide.chapter(id: "familias"))
    let links = familias.blocks.flatMap { block -> [String] in
        if case .columns(let cols) = block { return cols.flatMap { $0.links.map { $0[1] } } }
        return []
    }
    #expect(!links.isEmpty)
    #expect(links.allSatisfy { $0.hasPrefix("parsers://chapter/") })
}

@Test(arguments: AppLanguage.allCases)
func guideFiguresRenderAsImages(_ language: AppLanguage) {
    let guide = loadGuide(language)
    var count = 0
    for chapter in guide.chapters {
        for block in chapter.blocks {
            let svg: String? = switch block {
            case .figure(let f): f.svg
            case .demo(let d): d.svg
            default: nil
            }
            guard let svg else { continue }
            count += 1
            #expect(!svg.contains("marker-end"), "\(language):\(chapter.id)")
            #expect(!svg.contains("class="), "\(language):\(chapter.id)")
            #expect(!svg.contains("#"), "\(language):\(chapter.id)")
            let resolved = FigureColor.resolve(svg) { _ in "#808080" }
            #expect(!resolved.contains("{"), "\(language):\(chapter.id)")
            let image = NSImage(data: Data(resolved.utf8))
            #expect(image != nil && image!.size.width > 100, "\(language):\(chapter.id)")
        }
    }
    #expect(count == 5)
}

@Test(arguments: AppLanguage.allCases)
func guidePickChipsCarryTheTableTheyFilter(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let comparativo = try #require(guide.chapter(id: "comparativo"))
    let demo = try #require(comparativo.blocks.compactMap { if case .demo(let d) = $0, d.id == "pick-chips" { d } else { nil } }.first)
    let table = try #require(demo.table)
    #expect(table.id == "cmp")
    #expect(table.rows.compactMap(\.key) == ["rd", "ll", "pratt", "lr", "peg", "comb", "earley", "glr"])
    #expect(demo.options?.map { $0[0] } == ["lang", "dsl", "expr", "spec", "editor", "amb"])
    #expect(!comparativo.blocks.contains { if case .table = $0 { true } else { false } })
}
