public import Foundation

/// The numbers of a ``CoverageReport`` as JSON: for other tools, and to compare a later report with.
///
/// - Since: 0.1.0
public struct CoverageSummary: Codable, Hashable, Sendable {
    /// The numbers of one file.
    ///
    /// - Since: 0.1.0
    public struct File: Codable, Hashable, Sendable {
        /// The path relative to the package.
        ///
        /// - Since: 0.1.0
        public var path: String
        /// The target of the file; `nil` without a Swift package and in files of versions before 0.3.0.
        ///
        /// - Since: 0.3.0
        public var target: String?
        /// The lines of the file.
        ///
        /// - Since: 0.1.0
        public var lines: CoverageMetric
        /// The functions of the file.
        ///
        /// - Since: 0.1.0
        public var functions: CoverageMetric
        /// The regions of the file.
        ///
        /// - Since: 0.1.0
        public var regions: CoverageMetric
        /// The lines that never ran.
        ///
        /// - Since: 0.1.0
        public var uncoveredLines: [Int]
    }

    /// The version of this file format.
    ///
    /// - Since: 0.1.0
    public static let currentFormatVersion = 1

    /// The version the file was written in.
    ///
    /// - Since: 0.1.0
    public var formatVersion: Int
    /// The name of the package.
    ///
    /// - Since: 0.1.0
    public var name: String
    /// How the lines were added up; `nil` stands for ``LineCounting/once``.
    ///
    /// - Since: 0.3.0
    public var lineCounting: LineCounting?
    /// The lines of all files.
    ///
    /// - Since: 0.1.0
    public var lines: CoverageMetric
    /// The functions of all files.
    ///
    /// - Since: 0.1.0
    public var functions: CoverageMetric
    /// The regions of all files.
    ///
    /// - Since: 0.1.0
    public var regions: CoverageMetric
    /// The targets, by name; `nil` without a Swift package and in files of versions before 0.3.0.
    ///
    /// - Since: 0.3.0
    public var targets: [TargetCoverage]?
    /// The files, by path.
    ///
    /// - Since: 0.1.0
    public var files: [File]
    /// See ``CoverageReport/unmeasuredFiles``.
    ///
    /// - Since: 0.1.0
    public var unmeasuredFiles: [String]

    /// Takes the numbers of a report.
    ///
    /// - Since: 0.1.0
    public init(_ report: CoverageReport) {
        formatVersion = Self.currentFormatVersion
        name = report.name
        lineCounting = report.lineCounting == .once ? nil : report.lineCounting
        lines = report.lines
        functions = report.functions
        regions = report.regions
        targets = report.targetNames.isEmpty ? nil : report.targets
        files = report.files.map {
            File(
                path: $0.path,
                target: $0.target,
                lines: $0.lines,
                functions: $0.functions,
                regions: $0.regions,
                uncoveredLines: $0.uncoveredLines
            )
        }
        unmeasuredFiles = report.unmeasuredFiles
    }

    /// Reads a summary written by ``json()``.
    ///
    /// - Throws: ``CoverageError/unsupportedSummary(version:)`` for a newer format, or a `DecodingError`.
    /// - Since: 0.1.0
    public init(json: Data) throws {
        struct Header: Decodable { var formatVersion: Int }
        let version = try JSONDecoder().decode(Header.self, from: json).formatVersion
        guard version == Self.currentFormatVersion else {
            throw CoverageError.unsupportedSummary(version: version)
        }
        self = try JSONDecoder().decode(Self.self, from: json)
    }

    /// The summary as JSON, with sorted keys, so equal reports give equal files.
    ///
    /// - Since: 0.1.0
    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self) + Data("\n".utf8)
    }
}
