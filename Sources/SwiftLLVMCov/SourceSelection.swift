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
    ///   - pathPrefixMaps: Where the folders of another computer are here. The first one that fits a file is used.
    /// - Throws: ``CoverageError/nothingBelow(directory:example:)`` if all files are somewhere else.
    /// - Since: 0.1.0
    public init(
        llvmExport json: Data,
        name: String,
        directory: URL,
        ignoredPaths: [String] = [],
        pathPrefixMaps: [PathPrefixMap] = []
    ) throws {
        try self.init(
            llvmExports: [json],
            name: name,
            directory: directory,
            ignoredPaths: ignoredPaths,
            pathPrefixMaps: pathPrefixMaps
        )
    }

    /// Makes one report from the data of several test runs, for example of an app and of a command line tool next to it.
    ///
    /// - Parameters:
    ///   - exports: The outputs of `llvm-cov export -format=text`. Each file may only be in one of them.
    ///   - name: The name for the report.
    ///   - directory: The folder the sources are in; other files, such as system headers, are left out.
    ///   - ignoredPaths: See ``SourceSelection/ignoredPaths``.
    ///   - pathPrefixMaps: Where the folders of another computer are here. The first one that fits a file is used.
    ///   - targetPaths: The parts of the project. If there are any, files outside of them are left out.
    /// - Throws: ``CoverageError/measuredTwice(path:)`` if a file is in several exports.
    /// - Since: 0.3.0
    public init(
        llvmExports exports: [Data],
        name: String,
        directory: URL,
        ignoredPaths: [String] = [],
        pathPrefixMaps: [PathPrefixMap] = [],
        targetPaths: [TargetPath] = []
    ) throws {
        let isIncluded = try SourceSelection(ignoredPaths: ignoredPaths).filter()
        let root = Root(directory.path(percentEncoded: false))
        var files: [String: FileCoverage] = [:]
        for json in exports {
            let exported = try LLVMExport.decode(json).data.flatMap(\.files)
            let ownFiles = exported.compactMap { file -> (path: String, file: LLVMExport.File)? in
                let filename = pathPrefixMaps.lazy.compactMap { $0.apply(to: file.filename, in: directory) }.first
                return root.relativePath(of: filename ?? file.filename).map { ($0, file) }
            }
            if ownFiles.isEmpty, let example = exported.first?.filename {
                throw CoverageError.nothingBelow(directory: directory.path(percentEncoded: false), example: example)
            }
            for (path, file) in ownFiles where isIncluded(path) {
                let target = TargetPath.target(of: path, in: targetPaths)
                guard targetPaths.isEmpty || target != nil else { continue }
                // The regions of two runs can't be added up from the numbers alone.
                guard files[path] == nil else { throw CoverageError.measuredTwice(path: path) }
                files[path] = FileCoverage(file, path: path, target: target)
            }
        }
        guard !files.isEmpty else { throw CoverageError.nothingMeasured }
        self.init(name: name, files: Array(files.values), targetNames: Array(Set(targetPaths.map(\.name))))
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
        let sources = Dictionary(
            chosen.flatMap { target in
                target.sources.compactMap { root.relativePath(of: "\(package.path)/\(target.path)/\($0)") }
                    .filter(isIncluded)
                    .map { ($0, target.name) }
            }
        ) { first, _ in first }
        let files = export.data.flatMap(\.files).compactMap { file -> FileCoverage? in
            guard let path = root.relativePath(of: file.filename), let target = sources[path] else { return nil }
            return FileCoverage(file, path: path, target: target)
        }
        guard !files.isEmpty else { throw CoverageError.nothingMeasured }
        self.init(
            name: package.name,
            files: files,
            unmeasuredFiles: Array(Set(sources.keys).subtracting(files.map(\.path))),
            // Without the targets whose files are all left out.
            targetNames: Array(Set(sources.values))
        )
    }
}

extension FileCoverage {
    init(_ file: LLVMExport.File, path: String, target: String? = nil) {
        self.init(
            path: path,
            target: target,
            lineCounts: file.lineCounts,
            functions: file.summary.functions.metric,
            regions: file.summary.regions.metric,
            llvmLines: file.summary.lines?.metric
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
