/// The coverage a report has to reach, in percent. `nil` sets no limit.
///
/// - Since: 0.1.0
public struct CoverageThresholds: Hashable, Sendable {
    /// The least line coverage of the whole package.
    ///
    /// - Since: 0.1.0
    public var lines: Double?
    /// The least function coverage of the whole package.
    ///
    /// - Since: 0.1.0
    public var functions: Double?
    /// The least region coverage of the whole package.
    ///
    /// - Since: 0.1.0
    public var regions: Double?
    /// The least line coverage of every single file.
    ///
    /// - Since: 0.1.0
    public var fileLines: Double?

    /// Creates the limits.
    ///
    /// - Since: 0.1.0
    public init(lines: Double? = nil, functions: Double? = nil, regions: Double? = nil, fileLines: Double? = nil) {
        self.lines = lines
        self.functions = functions
        self.regions = regions
        self.fileLines = fileLines
    }

    /// One sentence for each limit the report misses; empty if it reaches all of them.
    ///
    /// - Since: 0.1.0
    public func violations(in report: CoverageReport) -> [String] {
        let package = [
            violation("line coverage", of: report.lines, minimum: lines),
            violation("function coverage", of: report.functions, minimum: functions),
            violation("region coverage", of: report.regions, minimum: regions)
        ]
        let files = report.files.map {
            violation("line coverage of \($0.path)", of: $0.lines, minimum: fileLines)
        }
        return (package + files).compactMap(\.self)
    }

    private func violation(_ name: String, of metric: CoverageMetric, minimum: Double?) -> String? {
        // Compared unrounded: 89.96 % does not reach 90 %.
        guard let minimum, let percent = metric.percent, percent < minimum else { return nil }
        return "\(name) is \(metric.formattedPercent) %, required are \(minimum) %"
    }
}
