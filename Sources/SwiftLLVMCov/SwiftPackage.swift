public import Foundation

/// A Swift package on disk whose tests are measured.
///
/// It asks SwiftPM which files belong to the package and where the coverage data is, because the layout of the
/// build folder differs between versions and platforms.
///
/// - Since: 0.1.0
public struct SwiftPackage: Sendable {
    /// The folder with the `Package.swift`.
    ///
    /// - Since: 0.1.0
    public var directory: URL
    /// The build folder, if it is not `.build`.
    ///
    /// - Since: 0.1.0
    public var scratchPath: String?
    /// The build configuration, `debug` or `release`; `nil` leaves it to SwiftPM.
    ///
    /// - Since: 0.1.0
    public var configuration: String?

    /// Refers to a package; nothing is read yet.
    ///
    /// - Since: 0.1.0
    public init(directory: URL, scratchPath: String? = nil, configuration: String? = nil) {
        self.directory = directory
        self.scratchPath = scratchPath
        self.configuration = configuration
    }

    /// Runs `swift test --enable-code-coverage`. Its output goes to standard error, so standard output
    /// stays free for the report.
    ///
    /// - Parameters:
    ///   - arguments: More arguments for `swift test`, such as `--filter`.
    ///   - continuousMode: Measures test processes that crash or are killed as well, such as exit tests. The tests
    ///     are linked with a small extra object file for that, and on Linux compiled with another option.
    /// - Returns: The file with the coverage data. Pass it to ``report(selection:arguments:dataFile:)`` to save asking
    ///   SwiftPM for it again.
    /// - Throws: ``CoverageError/commandFailed(command:status:)`` if the build or a test fails. If tests ran,
    ///   ``report(selection:arguments:dataFile:)`` still tells what they covered.
    /// - Since: 0.1.0
    @discardableResult
    public func test(arguments: [String] = [], continuousMode: Bool = false) throws -> URL {
        let file = try exportFile(arguments)
        try RawCoverage(folder: file.deletingLastPathComponent()).clear()
        let continuous = continuousMode ? try ContinuousMode.prepare(in: scratchDirectory) : []
        try Toolchain.run(["test", "--enable-code-coverage"] + buildOptions + continuous + arguments)
        return file
    }

    /// Makes a report from the coverage data of the last test run, even if tests failed in it.
    ///
    /// - Parameters:
    ///   - selection: Which source files count.
    ///   - arguments: The arguments the tests ran with, if they change the build folder.
    ///   - dataFile: What ``test(arguments:continuousMode:)`` returned; without it, SwiftPM is asked.
    /// - Since: 0.1.0
    public func report(
        selection: SourceSelection = SourceSelection(),
        arguments: [String] = [],
        dataFile: URL? = nil
    ) throws
        -> CoverageReport
    {
        let description = try describe()
        let file = try dataFile ?? exportFile(arguments)
        let path = file.path(percentEncoded: false)
        let data =
            if FileManager.default.fileExists(atPath: path) {
                try Data(contentsOf: file)
            } else {
                try RawCoverage(folder: file.deletingLastPathComponent()).export(package: description)
            }
        guard let data else { throw CoverageError.noCoverageData(path: path) }
        return try CoverageReport(export: LLVMExport.decode(data), package: description, selection: selection)
    }

    /// Where SwiftPM writes the coverage data if all tests pass.
    private func exportFile(_ arguments: [String]) throws -> URL {
        let output = try Toolchain.output(["test", "--show-codecov-path"] + buildOptions + arguments)
        let path = (String(bytes: output, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(fileURLWithPath: path)
    }

    private var scratchDirectory: URL {
        scratchPath.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? directory.appending(path: ".build")
    }

    private var buildOptions: [String] {
        locationOptions + (configuration.map { ["--configuration", $0] } ?? [])
    }

    private var locationOptions: [String] {
        ["--package-path", directory.path(percentEncoded: false)] + (scratchPath.map { ["--scratch-path", $0] } ?? [])
    }

    private func describe() throws -> PackageDescription {
        let json = try Toolchain.output(["package"] + locationOptions + ["describe", "--type", "json"])
        return try JSONDecoder().decode(PackageDescription.self, from: json)
    }
}

/// The output of `swift package describe --type json`, as far as needed.
struct PackageDescription: Decodable {
    struct Target: Decodable {
        var name: String
        var type: String
        var path: String
        var sources: [String]

        /// Tests are not measured, and plugins and snippets run outside of them.
        var isMeasured: Bool { !["test", "plugin", "snippet", "system-target", "binary"].contains(type) }
    }

    var name: String
    var path: String
    var targets: [Target]
}
