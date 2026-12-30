public import Foundation

/// Which source files count in a report. By default all of the package's own targets, without its tests,
/// its dependencies and generated code.
///
/// - Since: 0.1.0
public struct SourceSelection: Sendable {
    /// Only these targets; empty means all.
    ///
    /// - Since: 0.1.0
    public var targets: [String]
    /// Regular expressions; a file is left out if one of them matches somewhere in its path relative to the package.
    ///
    /// - Since: 0.1.0
    public var ignoredPaths: [String]

    /// Creates a selection.
    ///
    /// - Since: 0.1.0
    public init(targets: [String] = [], ignoredPaths: [String] = []) {
        self.targets = targets
        self.ignoredPaths = ignoredPaths
    }

    /// Decides by path. Throws if a pattern is no regular expression.
    func filter() throws -> (String) -> Bool {
        let patterns = try ignoredPaths.map { try Regex($0) }
        return { path in !patterns.contains { path.firstMatch(of: $0) != nil } }
    }
}

extension CoverageReport {
    /// Makes a report from the JSON of `llvm-cov export`, whichever compiler the program was built with:
    /// Clang and Rust write the same format as Swift. All files below the folder count.
    ///
    /// - Parameters:
    ///   - json: The output of `llvm-cov export -format=text`.
    ///   - name: The name for the report.
    ///   - directory: The folder the sources are in; other files, such as system headers, are left out.
    ///   - ignoredPaths: See ``SourceSelection/ignoredPaths``.
    /// - Since: 0.1.0
    public init(llvmExport json: Data, name: String, directory: URL, ignoredPaths: [String] = []) throws {
        let isIncluded = try SourceSelection(ignoredPaths: ignoredPaths).filter()
        let root = Root(directory.path(percentEncoded: false))
        let files = try LLVMExport.decode(json).data.flatMap(\.files).compactMap { file -> FileCoverage? in
            guard let path = root.relativePath(of: file.filename), isIncluded(path) else { return nil }
            return FileCoverage(file, path: path)
        }
        guard !files.isEmpty else { throw CoverageError.nothingMeasured }
        self.init(name: name, files: files)
    }

    init(export: LLVMExport, package: PackageDescription, selection: SourceSelection) throws {
        let measured = package.targets.filter(\.isMeasured)
        for name in selection.targets where !measured.contains(where: { $0.name == name }) {
            throw CoverageError.unknownTarget(name: name, available: measured.map(\.name).sorted())
        }
        let chosen = measured.filter { selection.targets.isEmpty || selection.targets.contains($0.name) }
        let root = Root(package.path)
        let isIncluded = try selection.filter()
        // By the list of sources, not by folder: a target may sit in the package's main folder, above its tests.
        let sources = Set(
            chosen.flatMap { target in
                target.sources.compactMap { root.relativePath(of: "\(package.path)/\(target.path)/\($0)") }
            }
            .filter(isIncluded)
        )
        let files = export.data.flatMap(\.files).compactMap { file -> FileCoverage? in
            guard let path = root.relativePath(of: file.filename), sources.contains(path) else { return nil }
            return FileCoverage(file, path: path)
        }
        guard !files.isEmpty else { throw CoverageError.nothingMeasured }
        self.init(
            name: package.name,
            files: files,
            unmeasuredFiles: Array(sources.subtracting(files.map(\.path)))
        )
    }
}

extension FileCoverage {
    init(_ file: LLVMExport.File, path: String) {
        self.init(
            path: path,
            lineCounts: file.lineCounts,
            functions: file.summary.functions.metric,
            regions: file.summary.regions.metric
        )
    }
}

/// Makes paths relative to a folder. Links are resolved on both sides: `/tmp` and `/private/tmp` are the same.
private struct Root {
    private let prefix: String

    init(_ path: String) {
        let resolved = Self.resolve(path)
        prefix = resolved.hasSuffix("/") ? resolved : resolved + "/"
    }

    func relativePath(of path: String) -> String? {
        let resolved = Self.resolve(path)
        return resolved.hasPrefix(prefix) ? String(resolved.dropFirst(prefix.count)) : nil
    }

    private static func resolve(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
    }
}
