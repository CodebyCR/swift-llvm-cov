public import ArgumentParser
import Foundation
public import SwiftLLVMCov

/// Which package to measure, and which of its files count.
struct PackageOptions: ParsableArguments {
    @Option(help: "The folder of the package.")
    var packagePath = "."

    @Option(help: "The build folder, if it is not .build.")
    var scratchPath: String?

    @Option(name: .shortAndLong, help: "The build configuration, debug or release.")
    var configuration: String?

    @Option(help: "Only this target; can be repeated. Default: all targets except the tests.")
    var target: [String] = []

    @Option(help: "Leave out files whose path in the package matches this regular expression; can be repeated.")
    var ignoreFilenameRegex: [String] = []

    @Argument(parsing: .postTerminator, help: "Arguments for 'swift test', after '--'.")
    var testArguments: [String] = []

    var directory: URL { URL(fileURLWithPath: packagePath, isDirectory: true) }

    var package: SwiftPackage {
        SwiftPackage(directory: directory, scratchPath: scratchPath, configuration: configuration)
    }

    func validate() throws {
        for pattern in ignoreFilenameRegex where (try? Regex(pattern)) == nil {
            throw ValidationError("'\(pattern)' is not a regular expression.")
        }
    }

    func report(dataFile: URL? = nil) throws -> CoverageReport {
        try package.report(
            selection: SourceSelection(targets: target, ignoredPaths: ignoreFilenameRegex),
            arguments: testArguments,
            dataFile: dataFile
        )
    }
}

extension CoverageBadge.Style: ExpressibleByArgument {}

extension LineCounting: ExpressibleByArgument {}

extension TargetPath: ExpressibleByArgument {
    public init?(argument: String) { self.init(argument) }
}

/// The limit of one target, `NAME=PERCENT`.
struct TargetLimit: ExpressibleByArgument {
    var name: String
    var percent: Double

    init?(argument: String) {
        guard let separator = argument.lastIndex(of: "="), separator > argument.startIndex,
            let percent = Double(argument[argument.index(after: separator)...])
        else { return nil }
        name = String(argument[..<separator])
        self.percent = percent
    }
}

extension PathPrefixMap: ExpressibleByArgument {
    public init?(argument: String) { self.init(argument) }
}

struct BadgeOptions: ParsableArguments {
    @Option(help: "What the badge looks like.")
    var badgeStyle = CoverageBadge.Style.pill

    @Option(help: "The text before the number.")
    var badgeLabel = "coverage"

    func svg(_ metric: CoverageMetric, minimum: Double?) -> String {
        CoverageBadge(metric, label: badgeLabel, style: badgeStyle, minimum: minimum).svg()
    }
}

/// What to do with the report. Several outputs can be written in one run.
struct OutputOptions: ParsableArguments {
    @Option(help: "Write LCOV to this file; '-' is standard output.")
    var lcov: String?

    @Option(help: "Write the numbers as JSON to this file; '-' is standard output.")
    var json: String?

    @Option(help: "Write Markdown to this file; '-' is standard output.")
    var markdown: String?

    @Option(help: "Write a web page with the sources to this file.")
    var html: String?

    @Option(help: "Write a badge as SVG to this file, if the tests pass.")
    var badge: String?

    @OptionGroup var badgeOptions: BadgeOptions

    @Option(help: "Compare with this JSON report of an earlier run.")
    var baseline: String?

    @Option(
        help: ArgumentHelp(
            "How lines are added up.",
            discussion: "'once' counts each line once; 'llvm' gives the number of 'llvm-cov report' and Xcode."
        )
    )
    var lineCounting = LineCounting.once

    @Flag(help: "List the lines that never ran.")
    var showMissingLines = false

    @Flag(help: "Add the report to the summary of the GitHub workflow and set its outputs.")
    var github = false

    @Option(help: "Fail if the line coverage is below this percentage; the badge marks it.")
    var failUnderLines: Double?

    @Option(help: "Fail if the function coverage is below this percentage.")
    var failUnderFunctions: Double?

    @Option(help: "Fail if the region coverage is below this percentage.")
    var failUnderRegions: Double?

    @Option(help: "Fail if the line coverage of any file is below this percentage.")
    var failUnderFileLines: Double?

    @Option(
        help: ArgumentHelp(
            "Fail if the line coverage of this target is below its percentage; can be repeated.",
            valueName: "target=percent"
        )
    )
    var failUnderTargetLines: [TargetLimit] = []

    func validate() throws {
        if [lcov, json, markdown, html, badge].count(where: { $0 == "-" }) > 1 {
            throw ValidationError("Only one format can go to standard output.")
        }
        let limits = [failUnderLines, failUnderFunctions, failUnderRegions, failUnderFileLines]
        for limit in limits + failUnderTargetLines.map(\.percent) {
            if let limit, !(0...100).contains(limit) {
                throw ValidationError("A limit is a percentage from 0 to 100, not \(limit).")
            }
        }
        if Set(failUnderTargetLines.map(\.name)).count < failUnderTargetLines.count {
            throw ValidationError("A target can only have one limit.")
        }
        if github, ProcessInfo.processInfo.environment["GITHUB_STEP_SUMMARY"] == nil {
            throw ValidationError("--github only works in a GitHub workflow.")
        }
    }

    /// Writes everything that was asked for, then checks the limits: a failed check still leaves the reports.
    ///
    /// The badge is for readers of the README, so a failed test run doesn't replace it.
    func write(_ report: CoverageReport, sourcesIn directory: URL, testsPassed: Bool = true) throws {
        let report = report.counting(lineCounting)
        // Read first: the new report may replace the file.
        let comparison = try baseline.map { path in
            let summary = try CoverageSummary(json: Data(contentsOf: URL(fileURLWithPath: path)))
            if summary.lineCounting ?? .once != lineCounting {
                let text =
                    "warning: the baseline counts lines differently, so the changes say little until it is renewed"
                FileHandle.standardError.write(Data("\(text)\n".utf8))
            }
            return CoverageComparison(report, with: summary)
        }
        if let lcov { try writeOutput(Data(report.lcov().utf8), to: lcov) }
        if let json { try writeOutput(CoverageSummary(report).json(), to: json) }
        if let markdown { try writeOutput(Data(report.markdown(comparison: comparison).utf8), to: markdown) }
        if let html { try writeOutput(Data(report.html(sourcesIn: directory).utf8), to: html) }
        if let badge, testsPassed {
            try writeOutput(Data(badgeOptions.svg(report.lines, minimum: failUnderLines).utf8), to: badge)
        }
        if github { try writeWorkflowFiles(report, comparison: comparison) }

        if ![lcov, json, markdown, html, badge].contains("-") {
            let text = report.text(
                color: isatty(STDOUT_FILENO) == 1 && ProcessInfo.processInfo.environment["NO_COLOR"] == nil,
                showsMissingLines: showMissingLines,
                comparison: comparison
            )
            try writeOutput(Data(text.utf8), to: "-")
        }

        let limits = CoverageThresholds(
            lines: failUnderLines,
            functions: failUnderFunctions,
            regions: failUnderRegions,
            fileLines: failUnderFileLines,
            targetLines: Dictionary(failUnderTargetLines.map { ($0.name, $0.percent) }) { first, _ in first }
        )
        let violations = limits.violations(in: report)
        for violation in violations { FileHandle.standardError.write(Data("error: \(violation)\n".utf8)) }
        if !violations.isEmpty { throw ExitCode.failure }
    }

    func writeWorkflowFiles(
        _ report: CoverageReport,
        comparison: CoverageComparison?,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) throws {
        if let path = environment["GITHUB_STEP_SUMMARY"] {
            try append(report.markdown(comparison: comparison), to: path)
        }
        if let path = environment["GITHUB_OUTPUT"] {
            let values = """
                line-coverage=\(report.lines.formattedPercent)
                function-coverage=\(report.functions.formattedPercent)
                region-coverage=\(report.regions.formattedPercent)

                """
            try append(values, to: path)
        }
    }
}

/// Writes a file and the folders above it, or to standard output for `-`.
func writeOutput(_ data: Data, to path: String) throws {
    if path == "-" {
        try FileHandle.standardOutput.write(contentsOf: data)
        return
    }
    let file = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: file, options: .atomic)
}

/// Adds to a file that earlier steps of the workflow may have written to.
private func append(_ text: String, to path: String) throws {
    if !FileManager.default.fileExists(atPath: path) { try Data().write(to: URL(fileURLWithPath: path)) }
    let file = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
    defer { try? file.close() }
    try file.seekToEnd()
    try file.write(contentsOf: Data(text.utf8))
}
