import ArgumentParser
import Foundation
import SwiftLLVMCov
import Testing

@testable import swift_llvm_cov

/// Runs the commands as the terminal does, on an export of `llvm-cov` for a project of another language.
@Suite("Commands")
final class CommandTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "commands \(UUID().uuidString)")

    init() throws {
        try write("fn a() {\n}\nfn b() {\n}\n", to: "src/lib.rs")
        try write("fn main() {}\n", to: "src/main.rs")
        // Lines 1 and 2 of lib.rs ran, 3 and 4 and the one of main.rs did not.
        try write(
            """
            {"type":"llvm.coverage.json.export","version":"3.0.1","data":[{"files":[
            {"filename":"\(path("src/lib.rs"))","segments":[[1,1,1,true,true,false],[2,2,0,false,false,false],
            [3,1,0,true,true,false],[4,2,0,false,false,false]],"summary":{
            "functions":{"count":2,"covered":1},"regions":{"count":2,"covered":1}}},
            {"filename":"\(path("src/main.rs"))","segments":[[1,1,0,true,true,false],[1,13,0,false,false,false]],
            "summary":{"functions":{"count":1,"covered":0},"regions":{"count":1,"covered":0}}}
            ],"functions":[],"totals":{}}]}
            """,
            to: "export.json"
        )
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    @Test("One run writes every format, also into new folders")
    func allFormats() throws {
        try runReport(
            "--lcov",
            path("out/a.lcov"),
            "--json",
            path("out/a.json"),
            "--markdown",
            path("out/a.md"),
            "--html",
            path("out/a.html"),
            "--badge",
            path("out/a.svg"),
            "--badge-style",
            "flat",
            "--badge-label",
            "tests",
            "--show-missing-lines"
        )
        #expect(try read("out/a.lcov").contains("SF:src/lib.rs\nFNF:2\nFNH:1\nDA:1,1\n"))
        #expect(try read("out/a.md").contains("| Lines | 40.0 % | 2/5 |"))
        #expect(try read("out/a.html").contains("<code>src/main.rs</code>"))
        let badge = try read("out/a.svg")
        #expect(badge.contains("tests: 40.0%"))
        #expect(badge.contains(#"height="20""#))

        // The badge command draws the same from the JSON.
        try run("badge", path("out/a.json"), "-o", path("b.svg"), "--badge-style", "flat", "--badge-label", "tests")
        #expect(try read("b.svg") == badge)
    }

    @Test("The baseline may be the file that is written")
    func baseline() throws {
        try runReport("--json", path("a.json"), "--ignore-filename-regex", "main.rs$")
        try runReport("--json", path("a.json"), "--baseline", path("a.json"), "--markdown", path("a.md"))
        #expect(try read("a.md").contains("| Lines | 40.0 % | 2/5 | -10.0 |"))
        #expect(try read("a.json").contains("src/main.rs"))
    }

    @Test("A missed limit fails, but the reports are written")
    func limit() throws {
        try runReport("--fail-under-lines", "40", "--fail-under-file-lines", "0")
        #expect(throws: ExitCode.failure) {
            try runReport("--fail-under-lines", "40.1", "--json", path("a.json"))
        }
        #expect(try read("a.json").contains("formatVersion"))
    }

    @Test("Each target has its own limit")
    func targetLimits() throws {
        try runReport("--target-path", "All=src", "--fail-under-target-lines", "All=40")
        #expect(throws: ExitCode.failure) {
            try runReport("--target-path", "All=src", "--fail-under-target-lines", "All=41")
        }
        #expect(throws: ExitCode.failure) { try runReport("--fail-under-target-lines", "All=0") }
    }

    @Test("Data without LLVM's line numbers counts each line once in both ways")
    func lineCounting() throws {
        try runReport("--json", path("a.json"), "--line-counting", "llvm")
        let summary = try CoverageSummary(json: Data(contentsOf: file("a.json")))
        #expect(summary.lineCounting == .llvm)
        #expect(summary.lines == CoverageMetric(covered: 2, total: 5))
        // Another way of counting in the baseline is only a warning.
        try runReport("--baseline", path("a.json"), "--markdown", path("a.md"))
        #expect(try read("a.md").contains("| Lines | 40.0 % | 2/5 | ±0 |"))
    }

    @Test("Data measured on Windows is found with a path map")
    func windowsPaths() throws {
        let windows = try read("export.json").replacing(path("src/"), with: #"D:\\a\\repo\\repo\\src\\"#)
        try write(windows, to: "export.json")
        #expect(throws: CoverageError.self) { try runReport("--json", path("a.json")) }
        try runReport("--json", path("a.json"), "--path-prefix-map", #"D:\a\repo\repo=."#)
        let summary = try CoverageSummary(json: Data(contentsOf: file("a.json")))
        #expect(summary.files.map(\.path) == ["src/lib.rs", "src/main.rs"])
    }

    @Test("The files of a GitHub workflow keep what is in them")
    func workflowFiles() throws {
        try write("before\n", to: "summary.md")
        let report = try CoverageReport(llvmExport: Data(contentsOf: file("export.json")), name: "a", directory: folder)
        try OutputOptions.parse([]).writeWorkflowFiles(
            report,
            comparison: nil,
            environment: ["GITHUB_STEP_SUMMARY": path("summary.md"), "GITHUB_OUTPUT": path("output")]
        )
        #expect(try read("summary.md").hasPrefix("before\n### Code coverage: 40.0 %"))
        #expect(try read("output") == "line-coverage=40.0\nfunction-coverage=33.3\nregion-coverage=33.3\n")
    }

    @Test(
        "Wrong options are refused before the tests run",
        arguments: [
            ["--lcov", "-", "--json", "-"], ["--fail-under-lines", "101"], ["--ignore-filename-regex", "("],
            ["report", "--input", "a", "--target", "b"], ["--badge-style", "round"], ["--line-counting", "twice"],
            ["--fail-under-target-lines", "A"], ["--fail-under-target-lines", "A=101"],
            ["--fail-under-target-lines", "A=1", "--fail-under-target-lines", "A=2"],
            ["report", "--target-path", "A=a"],
            ["report", "--path-prefix-map", "/a=."], ["report", "--input", "a", "--path-prefix-map", "/a"],
            ["badge", "a.json", "--minimum", "101"]
        ]
    )
    func wrongOptions(arguments: [String]) {
        #expect(throws: (any Error).self) { try SwiftLLVMCovCommand.parseAsRoot(arguments) }
    }

    @Test("A failed test run writes the reports, but keeps the badge")
    func failedTests() throws {
        let options = try OutputOptions.parse(["--json", path("a.json"), "--badge", path("a.svg")])
        let report = CoverageReport(name: "A", files: [], unmeasuredFiles: [])
        try options.write(report, sourcesIn: folder, testsPassed: false)
        #expect(try read("a.json").contains("formatVersion"))
        #expect(!FileManager.default.fileExists(atPath: path("a.svg")))
        try options.write(report, sourcesIn: folder)
        #expect(FileManager.default.fileExists(atPath: path("a.svg")))
    }

    @Test("Without a subcommand it tests, and passes on what follows '--'")
    func defaultCommand() throws {
        let command = try SwiftLLVMCovCommand.parseAsRoot(["-c", "release", "--", "--filter", "A"])
        let test = try #require(command as? TestCommand)
        #expect(test.package.testArguments == ["--filter", "A"])
        #expect(test.package.package.configuration == "release")
    }

    private func runReport(_ arguments: String...) throws {
        try run(
            ["report", "--input", path("export.json"), "--package-path", folder.path(percentEncoded: false)] + arguments
        )
    }

    private func run(_ arguments: String...) throws { try run(arguments) }

    private func run(_ arguments: [String]) throws {
        var command = try SwiftLLVMCovCommand.parseAsRoot(arguments)
        try command.run()
    }

    private func file(_ name: String) -> URL { folder.appending(path: name) }

    private func path(_ name: String) -> String { file(name).path(percentEncoded: false) }

    private func read(_ name: String) throws -> String { try String(contentsOf: file(name), encoding: .utf8) }

    private func write(_ text: String, to name: String) throws {
        try writeOutput(Data(text.utf8), to: path(name))
    }
}
