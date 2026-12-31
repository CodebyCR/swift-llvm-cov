import Foundation
import Testing

@testable import SwiftLLVMCov

#if canImport(FoundationXML)
import FoundationXML
#endif

@Suite("Output formats")
struct FormatTests {
    @Test func lcov() throws {
        let lcov = try Fixtures.report(SourceSelection(targets: ["Second"])).lcov()
        #expect(
            lcov == """
                SF:Sources/Second/Second.swift
                FNF:1
                FNH:0
                DA:2,0
                LF:1
                LH:0
                end_of_record

                """
        )
    }

    @Test("A summary survives writing and reading")
    func json() throws {
        let summary = CoverageSummary(try Fixtures.report())
        #expect(try CoverageSummary(json: summary.json()) == summary)
        #expect(summary.files.first?.uncoveredLines == [4])
        #expect(summary.files.map(\.target) == ["Demo", "Second"])
        #expect(summary.targets?.map(\.name) == ["Demo", "Second", "Tool"])
    }

    @Test("A summary of 0.2.0 has no targets, but is still a baseline")
    func earlierSummary() throws {
        let metric = #"{"covered":1,"total":2}"#
        let numbers = #""lines":\#(metric),"functions":\#(metric),"regions":\#(metric)"#
        let json = #"""
            {"formatVersion":1,"name":"Demo",\#(numbers),"unmeasuredFiles":[],
            "files":[{"path":"Sources/Demo/Demo.swift",\#(numbers),"uncoveredLines":[2]}]}
            """#
        let summary = try CoverageSummary(json: Data(json.utf8))
        #expect(summary.targets == nil)
        #expect(CoverageComparison(try Fixtures.report(), with: summary).changedFiles.count == 2)
    }

    @Test("Several targets have a line each, a single one has none")
    func targets() throws {
        let report = try Fixtures.report()
        #expect(report.text().contains("\nSecond                       ░░░░░░░░░░░░░░    0.0 %  0/1\n"))
        #expect(report.text().contains("\nTool                         ░░░░░░░░░░░░░░      n/a  0/0\n"))
        #expect(
            report.markdown().contains(
                "| Target | Lines | Functions | Regions |\n|---|--:|--:|--:|\n| `Demo` | 93.3 % |"
            )
        )
        #expect(report.markdown().contains("| `Tool` | n/a | n/a | n/a |"))
        let single = try Fixtures.report(SourceSelection(targets: ["Demo"]))
        #expect(!single.text().contains("\nDemo "))
        #expect(!single.markdown().contains("| Target |"))
    }

    @Test("A summary of a later format is refused")
    func laterFormat() {
        #expect(throws: CoverageError.unsupportedSummary(version: 2)) {
            try CoverageSummary(json: Data(#"{"formatVersion":2}"#.utf8))
        }
    }

    @Test func markdownWithComparison() throws {
        let baseline = CoverageSummary(try Fixtures.report(SourceSelection(targets: ["Demo"])))
        let report = try Fixtures.report()
        let comparison = CoverageComparison(report, with: baseline)
        #expect(comparison.changedFiles.map(\.path) == ["Sources/Second/Second.swift"])
        let markdown = report.markdown(comparison: comparison)
        #expect(markdown.contains("### Code coverage: 87.5 %"))
        #expect(markdown.contains("| Lines | 87.5 % | 14/16 | -5.8 |"))
        #expect(markdown.contains("| `Sources/Second/Second.swift` | new | 0.0 % |"))
        #expect(markdown.contains("- `Sources/Tool/main.swift`"))
    }

    @Test func markdownWithoutComparison() throws {
        #expect(!(try Fixtures.report().markdown().contains("Change")))
    }

    @Test func text() throws {
        let report = try Fixtures.report()
        let text = report.text(showsMissingLines: true)
        #expect(text.contains("Sources/Demo/Demo.swift      █████████████░   93.3 %  14/15"))
        #expect(text.contains("  missing: 4\n"))
        #expect(text.contains("  Sources/Tool/main.swift\n"))
        #expect(!text.contains("\u{1B}"))
        #expect(report.text(color: true).contains("\u{1B}[32m"))
        let baseline = CoverageSummary(report)
        let compared = report.text(comparison: CoverageComparison(report, with: baseline))
        #expect(compared.contains("since the baseline: ±0 points, 0 files changed"))
    }

    @Test func html() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("if a < b {\n}\n".utf8).write(to: folder.appending(path: "A.swift"))
        let file = FileCoverage(
            path: "A.swift",
            lineCounts: [.init(line: 1, hits: 2), .init(line: 2, hits: 0)],
            functions: .zero,
            regions: .zero
        )
        let html = try CoverageReport(name: "A & B", files: [file], unmeasuredFiles: ["C.swift"])
            .html(sourcesIn: folder)
        #expect(html.contains("<h1>A &amp; B</h1>"))
        #expect(html.contains(#"<tr class="hit"><td>1</td><td>2</td><td>if a &lt; b {</td></tr>"#))
        #expect(html.contains(#"<tr class="miss"><td>2</td><td>0</td><td>}</td></tr>"#))
        #expect(!html.contains("<td>3</td>"))
        #expect(html.contains("<code>C.swift</code>"))
    }
}

@Suite("Badge")
struct BadgeTests {
    @Test("Is valid XML for every number and style", arguments: CoverageBadge.Style.allCases, 0...6)
    func validXML(style: CoverageBadge.Style, covered: Int) {
        let metric = CoverageMetric(covered: covered, total: 6)
        let svg = CoverageBadge(metric, label: #"<a> & "b""#, style: style).svg()
        #expect(XMLParser(data: Data(svg.utf8)).parse())
        #expect(svg.contains("\(metric.formattedPercent)%"))
        #expect(svg.contains("class=\"fill\"") == (covered > 0), "an empty badge has no filled part")
    }

    @Test("More coverage has more particles, and only full coverage has stars")
    func particles() {
        let badges = [0, 50, 80, 99, 100].map { CoverageBadge(CoverageMetric(covered: $0, total: 100)).svg() }
        let counts = badges.map { $0.ranges(of: "class=\"p\"").count + $0.ranges(of: "class=\"s\"").count }
        #expect(counts == counts.sorted())
        #expect(counts[0] > 0)
        #expect(badges.map { $0.contains("class=\"s\"") } == [false, false, false, false, true])
    }

    @Test("Nothing is loaded or run, which GitHub would block", arguments: CoverageBadge.Style.allCases)
    func selfContained(style: CoverageBadge.Style) {
        let svg = CoverageBadge(CoverageMetric(covered: 1, total: 1), style: style, minimum: 80).svg()
        #expect(!svg.contains("<script"))
        #expect(!svg.contains("href=\"http"))
        #expect(!svg.contains("@import"))
        #expect(svg.contains("prefers-reduced-motion"))
        #expect(XMLParser(data: Data(svg.utf8)).parse())
    }

    @Test func minimum() {
        let metric = CoverageMetric(covered: 1, total: 2)
        #expect(CoverageBadge(metric, minimum: 75).svg().contains("stroke-dashoffset=\"-74.6\""))
        #expect(!CoverageBadge(metric).svg().contains("class=\"minimum\""))
    }

    @Test("Without any code it shows no number")
    func empty() {
        let svg = CoverageBadge(.zero).svg()
        #expect(svg.contains("coverage: n/a"))
        #expect(!svg.contains("%<"))
    }

    @Test("Red without coverage, green at the limit, purple at 100 %", arguments: [nil, 0, 50, 80, 100])
    func colors(minimum: Double?) {
        func color(_ percent: Double) -> String { BadgeColors(percent: percent, minimum: minimum).main.hex }
        let limit = minimum ?? BadgeColors.defaultLimit
        #expect(color(100) == "#a371f7")
        if limit < 100 { #expect(color(limit) == "#3fb950") }
        if limit > 0 { #expect(color(0) == "#f85149") }
    }

    @Test("The color changes without steps, also at the limit", arguments: [nil, 50, 90])
    func smoothColors(minimum: Double?) {
        let colors = stride(from: 0.0, through: 100, by: 0.1).map { BadgeColors(percent: $0, minimum: minimum).main }
        for (color, next) in zip(colors, colors.dropFirst()) {
            #expect(abs(color.red - next.red) < 3)
            #expect(abs(color.green - next.green) < 3)
            #expect(abs(color.blue - next.blue) < 3)
        }
    }

    @Test("Border, particles, ground and number have the color of the coverage")
    func oneColor() {
        let colors = BadgeColors(percent: 90, minimum: 80)
        let svg = CoverageBadge(CoverageMetric(covered: 9, total: 10), minimum: 80).svg()
        let used = Set(svg.matches(of: /#[0-9a-f]{6}/).map { String($0.output) })
        #expect(used == [colors.main.hex, colors.text.hex, "#0d1117", "#e6edf3"])
    }

    @Test func levels() {
        let levels = [0, 39, 40, 60, 75, 90, 100].map { CoverageLevel(CoverageMetric(covered: $0, total: 100)) }
        #expect(levels == [.poor, .poor, .low, .fair, .good, .excellent, .excellent])
        #expect(CoverageLevel(.zero) == .none)
    }
}
