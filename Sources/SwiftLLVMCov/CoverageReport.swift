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

    /// Creates the coverage of a file.
    ///
    /// - Since: 0.1.0
    public init(path: String, lineCounts: [LineCount], functions: CoverageMetric, regions: CoverageMetric) {
        self.path = path
        self.lineCounts = lineCounts
        self.functions = functions
        self.regions = regions
    }

    /// The lines. Each line of the file counts once, even if it belongs to a function and to a closure in it.
    ///
    /// - Since: 0.1.0
    public var lines: CoverageMetric {
        CoverageMetric(covered: lineCounts.count { $0.hits > 0 }, total: lineCounts.count)
    }

    /// The lines that hold code and never ran.
    ///
    /// - Since: 0.1.0
    public var uncoveredLines: [Int] {
        lineCounts.filter { $0.hits == 0 }.map(\.line)
    }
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

    /// Creates a report; the files are sorted by path.
    ///
    /// - Since: 0.1.0
    public init(name: String, files: [FileCoverage], unmeasuredFiles: [String] = []) {
        self.name = name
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
