import Foundation
import Testing

@testable import SwiftLLVMCov

@Suite("Reading llvm-cov's export")
struct LLVMExportTests {
    @Test("Every line counts once, also inside of a closure")
    func lineCounts() throws {
        let file = try #require(try Fixtures.report().files.first)
        #expect(file.path == "Sources/Demo/Demo.swift")
        #expect(file.lineCounts.map(\.line) == Array(1...15))
        // What `llvm-cov export -format=lcov` prints for the same data.
        #expect(file.lineCounts.map(\.hits) == [1, 1, 1, 0, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1])
        #expect(file.lines == CoverageMetric(covered: 14, total: 15))
        #expect(file.uncoveredLines == [4])
    }

    @Test("Lines between two functions are not code")
    func linesWithoutCode() {
        let file = LLVMExport.File(
            filename: "a",
            segments: [
                .init(line: 1, count: 3, hasCount: true, isRegionEntry: true),
                .init(line: 2, count: 0, hasCount: false, isRegionEntry: false),
                .init(line: 6, count: 0, hasCount: true, isRegionEntry: true),
                .init(line: 6, count: 0, hasCount: false, isRegionEntry: false)
            ],
            summary: .init(functions: .init(count: 2, covered: 1), regions: .init(count: 2, covered: 1))
        )
        #expect(file.lineCounts == [.init(line: 1, hits: 3), .init(line: 2, hits: 3), .init(line: 6, hits: 0)])
    }

    @Test("Skipped code and gaps don't make a line run")
    func skippedAndGaps() {
        let file = LLVMExport.File(
            filename: "a",
            segments: [
                .init(line: 1, count: 1, hasCount: true, isRegionEntry: true),
                .init(line: 2, count: 0, hasCount: false, isRegionEntry: true),
                .init(line: 3, count: 0, hasCount: true, isRegionEntry: true),
                .init(line: 3, count: 9, hasCount: true, isRegionEntry: true, isGap: true),
                .init(line: 4, count: 0, hasCount: false, isRegionEntry: false)
            ],
            summary: .init(functions: .init(count: 1, covered: 1), regions: .init(count: 2, covered: 1))
        )
        #expect(file.lineCounts.map(\.line) == [1, 3, 4])
        #expect(file.lineCounts.first { $0.line == 3 }?.hits == 0)
    }

    @Test("Another JSON file is refused")
    func otherJSON() {
        #expect(throws: CoverageError.notAnLLVMExport(type: "x")) {
            try LLVMExport.decode(Data(#"{"type":"x","data":[]}"#.utf8))
        }
    }
}

@Suite("Choosing the source files")
struct SelectionTests {
    @Test("Tests, generated code and other packages don't count")
    func ownSources() throws {
        let report = try Fixtures.report()
        #expect(report.files.map(\.path) == ["Sources/Demo/Demo.swift", "Sources/Second/Second.swift"])
        #expect(report.lines == CoverageMetric(covered: 14, total: 16))
        #expect(report.functions == CoverageMetric(covered: 4, total: 5))
        #expect(report.regions == CoverageMetric(covered: 6, total: 8))
    }

    @Test("Files without data are named instead of missing silently")
    func unmeasured() throws {
        #expect(
            try Fixtures.report().unmeasuredFiles == ["Sources/Demo/Protocol.swift", "Sources/Tool/main.swift"]
        )
    }

    @Test("Only the chosen target counts")
    func target() throws {
        let report = try Fixtures.report(SourceSelection(targets: ["Second"]))
        #expect(report.files.map(\.path) == ["Sources/Second/Second.swift"])
        #expect(report.unmeasuredFiles.isEmpty)
    }

    @Test("An unknown target and a test target are errors", arguments: ["Nope", "DemoTests"])
    func unknownTarget(name: String) {
        #expect(throws: CoverageError.unknownTarget(name: name, available: ["Demo", "Second", "Tool"])) {
            try Fixtures.report(SourceSelection(targets: [name]))
        }
    }

    // swift-coverage-action wraps the pattern in slashes, so these find nothing there.
    @Test("Patterns with anchors and slashes match", arguments: [#"Second\.swift$"#, "^Sources/Second/", "Second/"])
    func ignoredPath(pattern: String) throws {
        let report = try Fixtures.report(SourceSelection(ignoredPaths: [pattern]))
        #expect(report.files.map(\.path) == ["Sources/Demo/Demo.swift"])
    }

    @Test("Ignoring everything is an error, not 100 percent")
    func nothingLeft() {
        #expect(throws: CoverageError.nothingMeasured) {
            try Fixtures.report(SourceSelection(ignoredPaths: ["."]))
        }
    }

    @Test("The export of another compiler counts all files below the folder")
    func foreignExport() throws {
        let report = try CoverageReport(
            llvmExport: Fixtures.export,
            name: "Other",
            directory: URL(fileURLWithPath: "/work/Demo", isDirectory: true),
            ignoredPaths: ["^Tests/", #"^\.build/"#]
        )
        #expect(report.files.map(\.path) == ["Sources/Demo/Demo.swift", "Sources/Second/Second.swift"])
    }
}

@Suite("Numbers")
struct NumberTests {
    @Test(
        "Percentages are rounded down",
        arguments: [
            (CoverageMetric(covered: 9_999, total: 10_000), "99.9"), (.init(covered: 3, total: 3), "100"),
            (.init(covered: 1_599, total: 1_798), "88.9"), (.init(covered: 0, total: 5), "0.0"), (.zero, "n/a")
        ]
    )
    func percent(metric: CoverageMetric, text: String) {
        #expect(metric.formattedPercent == text)
    }

    @Test("Limits compare the exact number")
    func thresholds() throws {
        let report = try Fixtures.report() // 87.5 %
        #expect(CoverageThresholds(lines: 87.5).violations(in: report).isEmpty)
        #expect(CoverageThresholds(lines: 87.51).violations(in: report).count == 1)
        #expect(CoverageThresholds(functions: 90, regions: 90).violations(in: report).count == 2)
        let files = CoverageThresholds(fileLines: 50).violations(in: report)
        #expect(files == ["line coverage of Sources/Second/Second.swift is 0.0 %, required are 50.0 %"])
    }

    @Test(
        "Changes keep their sign",
        arguments: [
            ((8, 10), (9, 10), "+10.0"), ((9, 10), (8, 10), "-10.0"), ((1, 2), (2, 4), "±0"),
            ((5_000, 10_000), (4_999, 10_000), "-<0.1"), ((0, 0), (1, 2), "n/a")
        ]
    )
    func change(before: (Int, Int), after: (Int, Int), text: String) {
        let change = CoverageComparison.change(
            from: CoverageMetric(covered: before.0, total: before.1),
            to: CoverageMetric(covered: after.0, total: after.1)
        )
        #expect(change == text)
    }

    @Test("Consecutive lines are joined")
    func ranges() {
        #expect(lineRanges([3, 4, 5, 9, 11, 12]) == "3-5, 9, 11-12")
        #expect(lineRanges([]).isEmpty)
    }
}
