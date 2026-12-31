/// How often one line ran.
///
/// - Since: 0.1.0
public struct LineCount: Hashable, Sendable {
    /// The line number, starting at 1.
    ///
    /// - Since: 0.1.0
    public var line: Int

    /// How often the line ran.
    ///
    /// - Since: 0.1.0
    public var hits: Int

    /// Creates the count of a line.
    ///
    /// - Since: 0.1.0
    public init(line: Int, hits: Int) {
        self.line = line
        self.hits = hits
    }
}

/// The coverage of one source file.
///
/// - Since: 0.1.0
public struct FileCoverage: Hashable, Sendable {
    /// The path relative to the package, with `/`.
    ///
    /// - Since: 0.1.0
    public var path: String

    /// The target the file belongs to; `nil` if the data isn't from a Swift package and no ``TargetPath`` was given.
    ///
    /// - Since: 0.3.0
    public var target: String?

    /// The lines that hold code, in ascending order.
    ///
    /// - Since: 0.1.0
    public var lineCounts: [LineCount]

    /// The functions, closures included.
    ///
    /// - Since: 0.1.0
    public var functions: CoverageMetric

    /// The regions: stretches of code that always run together.
    ///
    /// - Since: 0.1.0
    public var regions: CoverageMetric

    /// The lines as LLVM adds them up; `nil` if the data doesn't say.
    ///
    /// - Since: 0.3.0
    public var llvmLines: CoverageMetric?

    /// How ``lines`` are added up. Set for a whole report with ``CoverageReport/counting(_:)``.
    var lineCounting = LineCounting.once

    /// Creates the coverage of a file.
    ///
    /// - Since: 0.1.0
    public init(
        path: String,
        target: String? = nil,
        lineCounts: [LineCount],
        functions: CoverageMetric,
        regions: CoverageMetric,
        llvmLines: CoverageMetric? = nil
    ) {
        self.path = path
        self.target = target
        self.lineCounts = lineCounts
        self.functions = functions
        self.regions = regions
        self.llvmLines = llvmLines
    }

    /// The lines. Each line of the file counts once, even if it belongs to a function and to a closure in it, unless
    /// the report counts like LLVM: see ``CoverageReport/counting(_:)``.
    ///
    /// - Since: 0.1.0
    public var lines: CoverageMetric {
        lineCounting == .llvm ? llvmLines ?? linesOnce : linesOnce
    }

    /// Each line once, which always fits ``lineCounts``.
    var linesOnce: CoverageMetric {
        CoverageMetric(covered: lineCounts.count { $0.hits > 0 }, total: lineCounts.count)
    }

    /// The lines that hold code and never ran.
    ///
    /// - Since: 0.1.0
    public var uncoveredLines: [Int] {
        lineCounts.filter { $0.hits == 0 }.map(\.line)
    }
}

/// The coverage of one target of a package.
///
/// - Since: 0.3.0
public struct TargetCoverage: Codable, Hashable, Sendable {
    /// The name of the target.
    ///
    /// - Since: 0.3.0
    public var name: String

    /// The lines of its files; nothing to run if none of them is in the measurement.
    ///
    /// - Since: 0.3.0
    public var lines: CoverageMetric

    /// The functions of its files.
    ///
    /// - Since: 0.3.0
    public var functions: CoverageMetric

    /// The regions of its files.
    ///
    /// - Since: 0.3.0
    public var regions: CoverageMetric
}

/// The coverage of a package: what every output format is made from.
///
/// - Since: 0.1.0
public struct CoverageReport: Hashable, Sendable {
    /// The name of the package.
    ///
    /// - Since: 0.1.0
    public var name: String

    /// The measured files, by path.
    ///
    /// - Since: 0.1.0
    public var files: [FileCoverage]

    /// Source files the measurement says nothing about: either no test links their target, or they hold
    /// nothing that runs, such as a protocol. They don't count in the percentages.
    ///
    /// - Since: 0.1.0
    public var unmeasuredFiles: [String]

    /// The names of the chosen targets, also of those without any measured file. Empty if the data isn't from a Swift
    /// package and no ``TargetPath`` was given.
    ///
    /// - Since: 0.3.0
    public var targetNames: [String]

    /// How the lines are added up; change it with ``counting(_:)``.
    ///
    /// - Since: 0.3.0
    public internal(set) var lineCounting = LineCounting.once

    /// Creates a report; the files are sorted by path.
    ///
    /// - Since: 0.1.0
    public init(
        name: String,
        files: [FileCoverage],
        unmeasuredFiles: [String] = [],
        targetNames: [String] = []
    ) {
        self.name = name
        self.targetNames = targetNames.sorted()
        self.files = files.sorted { $0.path < $1.path }
        self.unmeasuredFiles = unmeasuredFiles.sorted()
    }

    /// The lines of all files.
    ///
    /// - Since: 0.1.0
    public var lines: CoverageMetric { files.reduce(.zero) { $0 + $1.lines } }

    /// The functions of all files.
    ///
    /// - Since: 0.1.0
    public var functions: CoverageMetric { files.reduce(.zero) { $0 + $1.functions } }

    /// The regions of all files.
    ///
    /// - Since: 0.1.0
    public var regions: CoverageMetric { files.reduce(.zero) { $0 + $1.regions } }

    /// The coverage of each target in ``targetNames``. A target that no test links has nothing to run here.
    ///
    /// - Since: 0.3.0
    public var targets: [TargetCoverage] {
        targetNames.map { name in
            let part = Self(name: name, files: files.filter { $0.target == name })
            return TargetCoverage(name: name, lines: part.lines, functions: part.functions, regions: part.regions)
        }
    }
}

/// Joins consecutive numbers: `[3, 4, 5, 9]` becomes `3-5, 9`.
func lineRanges(_ lines: [Int]) -> String {
    var ranges: [ClosedRange<Int>] = []
    for line in lines {
        if let last = ranges.last, last.upperBound + 1 == line {
            ranges[ranges.count - 1] = last.lowerBound...line
        } else {
            ranges.append(line...line)
        }
    }
    return ranges.map { $0.count == 1 ? "\($0.lowerBound)" : "\($0.lowerBound)-\($0.upperBound)" }
        .joined(separator: ", ")
}
