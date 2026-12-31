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

    @Test("On request, lines count like in llvm-cov report and Xcode")
    func countingLikeLLVM() throws {
        let once = try Fixtures.report()
        let report = once.counting(.llvm)
        // The three lines of the closure count again.
        #expect(report.files.first?.lines == CoverageMetric(covered: 17, total: 18))
        #expect(report.lines == CoverageMetric(covered: 17, total: 19))
        #expect(report.targets.first?.lines == CoverageMetric(covered: 17, total: 18))
        #expect(report.files.first?.uncoveredLines == [4])
        #expect(report.counting(.once) == once)
        #expect(report.lcov() == once.lcov(), "LCOV lists single lines")
        #expect(report.text().contains("like in llvm-cov report and Xcode"))
        #expect(report.markdown().contains("| Lines | 89.4 % | 17/19 |"))
        #expect(CoverageSummary(report).lineCounting == .llvm)
        #expect(CoverageSummary(once).lineCounting == nil)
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

    @Test("Each target has its own numbers, also one without any data")
    func targets() throws {
        let report = try Fixtures.report()
        #expect(report.targets.map(\.name) == ["Demo", "Second", "Tool"])
        #expect(report.targets.map(\.lines.formattedPercent) == ["93.3", "0.0", "n/a"])
        #expect(report.targets.map(\.functions) == [.init(covered: 4, total: 4), .init(covered: 0, total: 1), .zero])
        #expect(report.files.map(\.target) == ["Demo", "Second"])
        // The whole is the sum of its parts.
        #expect(report.targets.reduce(.zero) { $0 + $1.lines } == report.lines)
        #expect(report.targets.reduce(.zero) { $0 + $1.regions } == report.regions)
    }

    @Test("A target that is left out completely isn't listed")
    func ignoredTarget() throws {
        let report = try Fixtures.report(SourceSelection(ignoredPaths: ["^Sources/Tool/"]))
        #expect(report.targetNames == ["Demo", "Second"])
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
        #expect(report.targets.isEmpty)
    }

    @Test("Named folders are targets, and files outside of them don't count")
    func targetPaths() throws {
        let paths = ["All=Sources", "Second=./Sources/Second/", "Gone=Sources/Gone"].compactMap { TargetPath($0) }
        let report = try CoverageReport(
            llvmExports: [Fixtures.export],
            name: "Other",
            directory: URL(fileURLWithPath: "/work/Demo", isDirectory: true),
            targetPaths: paths
        )
        #expect(report.files.map(\.target) == ["All", "Second"], "the innermost folder decides")
        #expect(report.targets.map(\.lines.formattedPercent) == ["93.3", "n/a", "0.0"])
        #expect(TargetPath.target(of: "Sources2/a", in: paths) == nil)
    }

    @Test("Several exports are one report, but a file may only be in one of them")
    func severalExports() throws {
        func report(_ first: String, _ second: String) throws -> CoverageReport {
            let exports = [first, second].map { path in
                Data(
                    #"""
                    {"type":"llvm.coverage.json.export","data":[{"files":[{"filename":"/work/Demo/\#(path)",
                    "segments":[[1,1,1,true,true,false],[1,9,0,false,false,false]],
                    "summary":{"functions":{"count":1,"covered":1},"regions":{"count":1,"covered":1}}}]}]}
                    """#
                    .utf8
                )
            }
            return try CoverageReport(llvmExports: exports, name: "A", directory: URL(fileURLWithPath: "/work/Demo"))
        }
        #expect(try report("App/a.swift", "Tool/b.swift").lines == CoverageMetric(covered: 2, total: 2))
        #expect(throws: CoverageError.measuredTwice(path: "a.swift")) { try report("a.swift", "a.swift") }
    }

    @Test("A named folder needs both parts", arguments: ["", "App", "=App", "App="])
    func invalidTargetPath(option: String) {
        #expect(TargetPath(option) == nil)
    }

    @Test("Data of another folder says where its files are")
    func otherFolder() {
        #expect(
            throws: CoverageError.nothingBelow(directory: "/work/Else/", example: "/work/Demo/Sources/Demo/Demo.swift")
        ) {
            try CoverageReport(
                llvmExport: Fixtures.export,
                name: "Other",
                directory: URL(fileURLWithPath: "/work/Else", isDirectory: true)
            )
        }
    }
}

@Suite("Paths of another computer")
struct PathPrefixMapTests {
    private let folder = URL(fileURLWithPath: "/work/Demo", isDirectory: true)

    @Test(
        "The old folder is replaced",
        arguments: [
            (#"D:\a\repo\repo=."#, #"D:\a\repo\repo\src\a.cpp"#, "/work/Demo/src/a.cpp"),
            (#"D:\a\repo\repo\="#, #"D:\a\repo\repo\src\a.cpp"#, "/work/Demo/src/a.cpp"),
            ("D:/a/repo=.", #"D:\a\repo\a b.cpp"#, "/work/Demo/a b.cpp"),
            ("/build=lib", "/build/a.c", "/work/Demo/lib/a.c"), ("/build=/other", "/build/a.c", "/other/a.c"),
            ("/build=.", #"/build/a\b.c"#, #"/work/Demo/a\b.c"#)
        ]
    )
    func replaced(option: String, path: String, expected: String) throws {
        let result = try #require(PathPrefixMap(option)?.apply(to: path, in: folder))
        #expect(URL(fileURLWithPath: result).standardizedFileURL.path(percentEncoded: false) == expected)
    }

    @Test("Other files stay as they are", arguments: ["/build2/a.c", "/other/build/a.c", "/build"])
    func notReplaced(path: String) throws {
        #expect(try #require(PathPrefixMap("/build=.")).apply(to: path, in: folder) == nil)
    }

    @Test("Without an old folder it is no map", arguments: ["", "=", "=a", "a"])
    func invalid(option: String) {
        #expect(PathPrefixMap(option) == nil)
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

    @Test("Each target can have its own limit, and one without data misses it")
    func targetThresholds() throws {
        let report = try Fixtures.report()
        #expect(CoverageThresholds(targetLines: ["Demo": 93.3, "Second": 0]).violations(in: report).isEmpty)
        let violations = CoverageThresholds(targetLines: ["Demo": 95, "Tool": 0, "Typo": 50]).violations(in: report)
        #expect(
            violations == [
                "line coverage of target Demo is 93.3 %, required are 95.0 %",
                "target Tool isn't in the measurement, required are 0.0 %",
                "there is no target 'Typo' to check; the report has: Demo, Second, Tool"
            ]
        )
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
