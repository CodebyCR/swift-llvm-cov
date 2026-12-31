import ArgumentParser
import Foundation
import SwiftLLVMCov

@main
struct SwiftLLVMCovCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "swift llvm-cov",
        abstract: "Measures the code coverage of a Swift package and reports it.",
        discussion: "Without a subcommand it runs the tests: 'swift llvm-cov' is 'swift llvm-cov test'.",
        subcommands: [TestCommand.self, ReportCommand.self, BadgeCommand.self],
        defaultSubcommand: TestCommand.self
    )
}

struct TestCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test",
        abstract: "Runs the tests and reports their coverage."
    )

    @Flag(help: "Measure test processes that crash or are killed as well, such as exit tests.")
    var continuousMode = false

    @OptionGroup var package: PackageOptions
    @OptionGroup var output: OutputOptions

    func run() throws {
        let dataFile: URL
        do {
            dataFile = try package.package.test(arguments: package.testArguments, continuousMode: continuousMode)
        } catch {
            // What the tests covered helps to find the reason, but the command still fails.
            guard let report = try? package.report() else { throw error }
            FileHandle.standardError.write(
                Data("warning: tests failed, so parts of the coverage may be missing\n".utf8)
            )
            try output.write(report, sourcesIn: package.directory, testsPassed: false)
            throw error
        }
        try output.write(package.report(dataFile: dataFile), sourcesIn: package.directory)
    }
}

struct ReportCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "report",
        abstract: "Reports the coverage of the last test run, without running the tests again.",
        discussion: "With --input it reads the JSON of any 'llvm-cov export', for example of a Rust or C++ project."
    )

    @Option(help: "The JSON of 'llvm-cov export' to read instead of the one of the package; can be repeated.")
    var input: [String] = []

    @Option(
        help: ArgumentHelp(
            "Names a folder in the --input as a target, such as App=Sources/App; can be repeated.",
            discussion: "Files in no such folder are left out.",
            valueName: "name=folder"
        )
    )
    var targetPath: [TargetPath] = []

    @Option(
        help: ArgumentHelp(
            "Where a folder in the --input is here, for data of another computer; can be repeated.",
            discussion: "NEW is relative to the package path: 'D:\\a\\repo\\repo=.'.",
            valueName: "old=new"
        )
    )
    var pathPrefixMap: [PathPrefixMap] = []

    @OptionGroup var package: PackageOptions
    @OptionGroup var output: OutputOptions

    func validate() throws {
        if !input.isEmpty, !package.target.isEmpty {
            throw ValidationError("--target needs a Swift package; use --target-path with --input.")
        }
        if input.isEmpty, !pathPrefixMap.isEmpty || !targetPath.isEmpty {
            throw ValidationError("--path-prefix-map and --target-path only work with --input.")
        }
    }

    func run() throws {
        let report =
            if !input.isEmpty {
                try CoverageReport(
                    llvmExports: input.map { try Data(contentsOf: URL(fileURLWithPath: $0)) },
                    name: package.directory.standardizedFileURL.lastPathComponent,
                    directory: package.directory,
                    ignoredPaths: package.ignoreFilenameRegex,
                    pathPrefixMaps: pathPrefixMap,
                    targetPaths: targetPath
                )
            } else {
                try package.report()
            }
        try output.write(report, sourcesIn: package.directory)
    }
}

struct BadgeCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "badge",
        abstract: "Draws a badge from a JSON report, without a package."
    )

    @Argument(help: "A report written with --json.")
    var report: String

    @Option(name: .shortAndLong, help: "The SVG file to write; '-' is standard output.")
    var output = "-"

    @Option(help: "Mark this percentage as the required minimum.")
    var minimum: Double?

    @OptionGroup var badge: BadgeOptions

    func validate() throws {
        if let minimum, !(0...100).contains(minimum) {
            throw ValidationError("The minimum is a percentage from 0 to 100, not \(minimum).")
        }
    }

    func run() throws {
        let summary = try CoverageSummary(json: Data(contentsOf: URL(fileURLWithPath: report)))
        try writeOutput(Data(badge.svg(summary.lines, minimum: minimum).utf8), to: output)
    }
}
